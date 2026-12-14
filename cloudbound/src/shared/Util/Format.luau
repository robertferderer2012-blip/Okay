--[[
	Format
	Number / time formatting helpers shared by server messages and client UI.
]]

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

-- 1234 -> "1.23K", 15300000 -> "15.3M"
function Format.Abbreviate(value: number): string
	if value ~= value then
		return "0"
	end
	local negative = value < 0
	value = math.abs(value)
	if value < 1000 then
		local text = if value % 1 == 0 then tostring(math.floor(value)) else string.format("%.1f", value)
		return (if negative then "-" else "") .. text
	end
	local index = 1
	while value >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	local text
	if value >= 100 then
		text = string.format("%d", math.floor(value))
	elseif value >= 10 then
		text = string.format("%.1f", math.floor(value * 10) / 10)
	else
		text = string.format("%.2f", math.floor(value * 100) / 100)
	end
	if text:find("%.") then
		text = text:gsub("0+$", "")
		text = text:gsub("%.$", "")
	end
	return (if negative then "-" else "") .. text .. SUFFIXES[index]
end

-- 1234567 -> "1,234,567"
function Format.Commas(value: number): string
	local text = tostring(math.floor(value))
	local result = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if result:sub(1, 1) == "," then
		result = result:sub(2)
	end
	return result
end

-- seconds -> "1h 05m", "4m 12s", "9s"
function Format.Duration(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local days = seconds // 86400
	local hours = (seconds % 86400) // 3600
	local minutes = (seconds % 3600) // 60
	local secs = seconds % 60
	if days > 0 then
		return string.format("%dd %02dh", days, hours)
	elseif hours > 0 then
		return string.format("%dh %02dm", hours, minutes)
	elseif minutes > 0 then
		return string.format("%dm %02ds", minutes, secs)
	end
	return string.format("%ds", secs)
end

function Format.Percent(fraction: number, decimals: number?): string
	local d = decimals or 0
	return string.format("%." .. d .. "f%%", fraction * 100)
end

-- "+12% Cloud Cotton yield"
function Format.Bonus(value: number): string
	local pct = math.floor(value * 1000 + 0.5) / 10
	if pct % 1 == 0 then
		return string.format("+%d%%", pct)
	end
	return string.format("+%.1f%%", pct)
end

return Format
