--[[
	TradeService
	Player-to-player trading with layered protection:

	1. both players must accept the request (no surprise trade windows)
	2. offers are sanitized and validated on the server on every change
	3. any change to either offer clears both "Ready" flags
	4. once both are ready a review screen opens; Confirm unlocks after 3
	   seconds and only works for the exact offer version that was reviewed
	5. at the swap both offers are validated again against the live saves and
	   the swap happens in one uninterrupted step, then both saves are written
	6. favorite creatures are locked; leaving, travelling or a timeout cancels
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local TradeLogic = require(Shared:WaitForChild("Logic"):WaitForChild("TradeLogic"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))

local TradeService = {}
local Services

local CONFIRM_DELAY = 3
local INVITE_TIME = 30
local IDLE_TIMEOUT = 300

type Session = {
	A: Player,
	B: Player,
	Offers: { [Player]: any },
	Ready: { [Player]: boolean },
	Confirmed: { [Player]: boolean },
	State: string, -- "Editing" | "Review"
	ConfirmAt: number,
	Version: number,
	LastActivity: number,
}

local sessions: { [Player]: Session } = {}
local invites: { [Player]: { [number]: number } } = {} -- [target][fromUserId] = expiry
local lastRequest: { [Player]: number } = {}

function TradeService:Init(services)
	Services = services
end

function TradeService:IsTrading(player: Player): boolean
	return sessions[player] ~= nil
end

local function other(session: Session, player: Player): Player
	return if session.A == player then session.B else session.A
end

local function describeOffer(offer, data): { any }
	local creatures = {}
	for _, creatureId in offer.Creatures do
		local entry = data and data.Creatures[creatureId]
		table.insert(creatures, { Id = creatureId, Starlit = entry ~= nil and entry.Starlit == true, Bond = entry and entry.Bond or 0 })
	end
	return { Creatures = creatures, Resources = offer.Resources, Coins = offer.Coins, Value = TradeLogic.EstimateValue(offer) }
end

local function sendState(session: Session)
	for _, player in { session.A, session.B } do
		local partner = other(session, player)
		Net.Fire(player, "TradeState", {
			Active = true,
			Partner = { UserId = partner.UserId, Name = partner.DisplayName },
			Mine = describeOffer(session.Offers[player], Services.DataService:Get(player)),
			Theirs = describeOffer(session.Offers[partner], Services.DataService:Get(partner)),
			MyReady = session.Ready[player] == true,
			TheirReady = session.Ready[partner] == true,
			MyConfirmed = session.Confirmed[player] == true,
			TheirConfirmed = session.Confirmed[partner] == true,
			State = session.State,
			ConfirmAt = session.ConfirmAt,
			Version = session.Version,
		})
	end
end

local function endSession(session: Session, reason: string)
	for _, player in { session.A, session.B } do
		if sessions[player] == session then
			sessions[player] = nil
		end
		if player.Parent == Players then
			Net.Fire(player, "TradeState", { Active = false, Reason = reason })
		end
	end
end

function TradeService:Cancel(player: Player, reason: string?)
	local session = sessions[player]
	if session then
		endSession(session, reason or (player.DisplayName .. " cancelled the trade"))
	end
end

local function summarize(offer): string
	local parts = {}
	for _, creatureId in offer.Creatures do
		local creature = Content.Creature[creatureId]
		table.insert(parts, creature and creature.Name or creatureId)
	end
	for resourceId, amount in offer.Resources do
		local resource = Content.Resource[resourceId]
		table.insert(parts, Format.Abbreviate(amount) .. " " .. (resource and resource.Name or resourceId))
	end
	if offer.Coins > 0 then
		table.insert(parts, Format.Abbreviate(offer.Coins) .. " coins")
	end
	return if #parts > 0 then table.concat(parts, ", ") else "nothing"
end

local function transfer(from: Player, to: Player, offer)
	local fromData = Services.DataService:Get(from)
	local toData = Services.DataService:Get(to)
	if offer.Coins > 0 then
		fromData.Coins -= offer.Coins
		toData.Coins += offer.Coins
	end
	for resourceId, amount in offer.Resources do
		fromData.Resources[resourceId] = (fromData.Resources[resourceId] or 0) - amount
		if fromData.Resources[resourceId] <= 0 then
			fromData.Resources[resourceId] = nil
		end
		toData.Resources[resourceId] = (toData.Resources[resourceId] or 0) + amount
	end
	for _, creatureId in offer.Creatures do
		local entry = Services.CreatureService:Take(from, creatureId)
		Services.CreatureService:Give(to, creatureId, entry and entry.Starlit)
	end
	for _, key in { "Coins", "Resources" } do
		Services.DataService:Changed(from, key)
		Services.DataService:Changed(to, key)
	end
end

local function execute(session: Session)
	local a, b = session.A, session.B
	local dataA, dataB = Services.DataService:Get(a), Services.DataService:Get(b)
	if not dataA or not dataB then
		endSession(session, "Trade failed - a player left")
		return
	end
	local offerA, offerB = session.Offers[a], session.Offers[b]
	local ok, reason = TradeLogic.Validate(offerA, dataA, dataB)
	if ok then
		ok, reason = TradeLogic.Validate(offerB, dataB, dataA)
	end
	if not ok then
		session.Ready = {}
		session.Confirmed = {}
		session.State = "Editing"
		session.Version += 1
		sendState(session)
		Notify.Send(a, "Trade check failed: " .. tostring(reason), "Error")
		Notify.Send(b, "Trade check failed: " .. tostring(reason), "Error")
		return
	end
	-- the swap: no yields between validation and here
	transfer(a, b, offerA)
	transfer(b, a, offerB)
	local now = os.time()
	for _, pair in { { a, b, offerA, offerB }, { b, a, offerB, offerA } } do
		local player, partner, gave, got = pair[1], pair[2], pair[3], pair[4]
		local data = Services.DataService:Get(player)
		data.Stats.Trades += 1
		table.insert(data.Social.TradeLog, 1, { T = now, With = partner.DisplayName, Gave = summarize(gave), Got = summarize(got) })
		while #data.Social.TradeLog > 20 do
			table.remove(data.Social.TradeLog)
		end
		Services.DataService:Changed(player, "Stats")
		Services.DataService:Changed(player, "Social")
		GameEvents.Fire(player, "Trade", { Target = tostring(partner.UserId) })
		Notify.Send(player, "🤝 Trade complete! You received " .. summarize(got), "Success")
	end
	endSession(session, "Trade complete")
	-- write both saves right away so the trade is persisted together
	task.spawn(Services.DataService.SaveNow, Services.DataService, a)
	task.spawn(Services.DataService.SaveNow, Services.DataService, b)
end

local function canTrade(player: Player): (boolean, string?)
	local data = Services.DataService:Get(player)
	if not data then
		return false, "Still loading"
	end
	if data.Level < TradeLogic.MinLevel then
		return false, "Trading unlocks at level " .. TradeLogic.MinLevel
	end
	if sessions[player] then
		return false, "Already trading"
	end
	if Services.AscensionService:IsInTrial(player) then
		return false, "Finish your Sky Trial first"
	end
	return true
end

function TradeService:Start()
	Players.PlayerRemoving:Connect(function(player)
		self:Cancel(player, player.DisplayName .. " left the game")
		invites[player] = nil
		lastRequest[player] = nil
		for _, map in invites do
			map[player.UserId] = nil
		end
	end)

	-- idle timeout
	task.spawn(function()
		while true do
			task.wait(10)
			local now = os.clock()
			local seen = {}
			for _, session in sessions do
				if not seen[session] then
					seen[session] = true
					if now - session.LastActivity > IDLE_TIMEOUT then
						endSession(session, "Trade timed out")
					end
				end
			end
		end
	end)

	Net.Handle("TradeRequest", function(player, userId: number)
		local target = Players:GetPlayerByUserId(userId)
		if not target or target == player then
			return false, "That player is not here"
		end
		local ok, reason = canTrade(player)
		if not ok then
			return false, reason
		end
		ok, reason = canTrade(target)
		if not ok then
			return false, target.DisplayName .. " can't trade right now (" .. tostring(reason) .. ")"
		end
		local now = os.clock()
		if (lastRequest[player] or 0) > now then
			return false, "Please wait a moment before sending another request"
		end
		lastRequest[player] = now + 8
		invites[target] = invites[target] or {}
		invites[target][player.UserId] = now + INVITE_TIME
		Net.Fire(target, "TradeInvite", { FromUserId = player.UserId, FromName = player.DisplayName, Expires = Workspace:GetServerTimeNow() + INVITE_TIME })
		return true, "Trade request sent to " .. target.DisplayName
	end, { Args = { "integer" }, Rate = 1, Burst = 2 })

	Net.Handle("TradeRespond", function(player, fromUserId: number, accept: boolean)
		local map = invites[player]
		local expiry = map and map[fromUserId]
		if map then
			map[fromUserId] = nil
		end
		local from = Players:GetPlayerByUserId(fromUserId)
		if not expiry or expiry < os.clock() or not from then
			return false, "That trade request expired"
		end
		if not accept then
			Notify.Send(from, player.DisplayName .. " declined your trade request", "Info")
			return true
		end
		local ok, reason = canTrade(player)
		if not ok then
			return false, reason
		end
		ok, reason = canTrade(from)
		if not ok then
			return false, from.DisplayName .. " can't trade right now"
		end
		local session: Session = {
			A = from,
			B = player,
			Offers = { [from] = TradeLogic.EmptyOffer(), [player] = TradeLogic.EmptyOffer() },
			Ready = {},
			Confirmed = {},
			State = "Editing",
			ConfirmAt = 0,
			Version = 1,
			LastActivity = os.clock(),
		}
		sessions[from] = session
		sessions[player] = session
		sendState(session)
		return true
	end, { Args = { "integer", "boolean" }, Rate = 2, Burst = 4 })

	Net.Handle("TradeSetOffer", function(player, raw)
		local session = sessions[player]
		if not session then
			return false, "You are not trading"
		end
		local offer = TradeLogic.Sanitize(raw)
		if not offer then
			return false, "Invalid offer"
		end
		local partner = other(session, player)
		local ok, reason = TradeLogic.Validate(offer, Services.DataService:Get(player), Services.DataService:Get(partner))
		if not ok then
			return false, reason
		end
		session.Offers[player] = offer
		session.Ready = {}
		session.Confirmed = {}
		session.State = "Editing"
		session.Version += 1
		session.LastActivity = os.clock()
		sendState(session)
		return true
	end, { Args = { "table" }, Rate = 4, Burst = 8 })

	Net.Handle("TradeReady", function(player, ready: boolean)
		local session = sessions[player]
		if not session then
			return false, "You are not trading"
		end
		if session.State ~= "Editing" then
			return false
		end
		if ready and TradeLogic.IsEmpty(session.Offers[session.A]) and TradeLogic.IsEmpty(session.Offers[session.B]) then
			return false, "Add something to the trade first"
		end
		session.Ready[player] = ready
		session.LastActivity = os.clock()
		if session.Ready[session.A] and session.Ready[session.B] then
			session.State = "Review"
			session.ConfirmAt = Workspace:GetServerTimeNow() + CONFIRM_DELAY
			session.Confirmed = {}
		end
		sendState(session)
		return true
	end, { Args = { "boolean" }, Rate = 4, Burst = 8 })

	Net.Handle("TradeConfirm", function(player, version: number)
		local session = sessions[player]
		if not session or session.State ~= "Review" then
			return false, "Nothing to confirm"
		end
		if version ~= session.Version then
			return false, "The trade changed - please review it again"
		end
		if Workspace:GetServerTimeNow() < session.ConfirmAt - 0.1 then
			return false, "Take a moment to review the trade"
		end
		session.Confirmed[player] = true
		session.LastActivity = os.clock()
		if session.Confirmed[session.A] and session.Confirmed[session.B] then
			execute(session)
		else
			sendState(session)
		end
		return true
	end, { Args = { "integer" }, Rate = 2, Burst = 4 })

	Net.Handle("TradeCancel", function(player)
		self:Cancel(player)
		return true
	end, { Rate = 2, Burst = 4 })
end

return TradeService
