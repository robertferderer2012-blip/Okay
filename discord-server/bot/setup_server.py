"""Builds the whole server from layout.py: roles, categories, channels, permissions, server look,
emojis, welcome screen and all info panels. Safe to run again: existing items are updated, not duplicated."""

from __future__ import annotations

import asyncio
import datetime as dt

import discord

import layout
from common import BRANDING, Registry, build_embed
from content import PANELS
from layout import BRAND
from views import VIEWS

DEFAULT_CHANNELS = {"general", "General", "Text Channels", "Voice Channels"}

MEMBER_PERMS = discord.Permissions(
    view_channel=True, send_messages=True, send_messages_in_threads=True, create_public_threads=True,
    read_message_history=True, add_reactions=True, attach_files=True, embed_links=True, use_external_emojis=True,
    use_external_stickers=True, use_application_commands=True, connect=True, speak=True, stream=True,
    use_voice_activation=True, change_nickname=True, use_embedded_activities=True, send_voice_messages=True,
    send_polls=True, use_soundboard=True,
)
SUPPORT_PERMS = discord.Permissions(MEMBER_PERMS.value)
SUPPORT_PERMS.update(manage_messages=True, manage_threads=True, moderate_members=True, move_members=True)
MOD_PERMS = discord.Permissions(SUPPORT_PERMS.value)
MOD_PERMS.update(kick_members=True, ban_members=True, manage_nicknames=True, view_audit_log=True, mute_members=True,
                 deafen_members=True)
EVERYONE_PERMS = discord.Permissions(view_channel=True, read_message_history=True, use_application_commands=True)

PERM_PRESETS = {
    "admin": discord.Permissions(administrator=True),
    "mod": MOD_PERMS,
    "support": SUPPORT_PERMS,
    "member": MEMBER_PERMS,
    "none": discord.Permissions.none(),
}


def overwrites_for(access: str, reg: Registry) -> dict:
    """Permission overwrites for one access preset (see layout.py)."""
    g = reg.guild
    O = discord.PermissionOverwrite
    everyone, member = g.default_role, reg.role("member")
    staff, finders = reg.roles(layout.STAFF), reg.roles(layout.FINDERS)
    vip, partner, booster = reg.role("vip"), reg.role("partner"), g.premium_subscriber_role

    hidden = O(view_channel=False)
    read_only = O(view_channel=True, send_messages=False, add_reactions=True, create_public_threads=False,
                  create_private_threads=False, send_messages_in_threads=False)
    write = O(view_channel=True, send_messages=True, read_message_history=True)
    ow: dict = {g.me: O(view_channel=True, send_messages=True, manage_channels=True, manage_messages=True,
                        manage_threads=True, create_public_threads=True, embed_links=True, attach_files=True,
                        read_message_history=True, add_reactions=True, connect=True)}

    def put(roles, value):
        for r in roles if isinstance(roles, list) else [roles]:
            if r is not None:
                ow[r] = value

    if access == "public_ro":
        put(everyone, O(view_channel=True, send_messages=False, add_reactions=False, create_public_threads=False,
                        send_messages_in_threads=False))
        put(member, read_only)
        put(staff, write)
    elif access == "verify":
        put(everyone, O(view_channel=True, send_messages=False, add_reactions=False))
        put(member, hidden)
        put(staff, O(view_channel=True, send_messages=True))
    elif access == "members_ro":
        put(everyone, hidden)
        put(member, read_only)
        put(staff, write)
    elif access == "members":
        put(everyone, hidden)
        put(member, write)
        put(staff, write)
    elif access == "finds":
        put(everyone, hidden)
        put(member, O(view_channel=True, send_messages=False, add_reactions=True, create_public_threads=False,
                      send_messages_in_threads=True))
        put(finders + staff, O(view_channel=True, send_messages=True, attach_files=True, embed_links=True,
                               create_public_threads=True))
    elif access == "vip":
        put(everyone, hidden)
        put([vip, partner, booster] + staff, write)
    elif access == "vip_finds":
        put(everyone, hidden)
        put([vip, booster], O(view_channel=True, send_messages=False, add_reactions=True,
                              send_messages_in_threads=True))
        put(finders + staff, O(view_channel=True, send_messages=True, attach_files=True, embed_links=True))
    elif access == "finder_hub":
        put(everyone, hidden)
        put(finders + staff, write)
    elif access == "staff":
        put(everyone, hidden)
        put(staff, O(view_channel=True, send_messages=True, read_message_history=True, connect=True, speak=True))
    elif access == "staff_ro":
        put(everyone, hidden)
        put(staff, O(view_channel=True, send_messages=False, add_reactions=True))
    elif access == "voice":
        put(everyone, hidden)
        put(member, O(view_channel=True, connect=True, speak=True, stream=True))
        put(staff, O(view_channel=True, connect=True, speak=True, move_members=True))
    else:
        raise ValueError(f"unknown access preset {access!r}")
    return ow


class Builder:
    def __init__(self, bot, guild: discord.Guild, *, remove_defaults=False, repost=False, log=print):
        self.bot = bot
        self.guild = guild
        self.reg: Registry = bot.reg(guild)
        self.remove_defaults = remove_defaults
        self.repost = repost
        self.log = log
        self.deferred: list[tuple[dict, dict, discord.CategoryChannel]] = []
        self.community = "COMMUNITY" in guild.features
        self.warnings: list[str] = []

    def warn(self, msg: str):
        self.warnings.append(msg)
        self.log(f"  ⚠ {msg}")

    def save(self):
        self.reg.state.save()

    # ------------------------------------------------------------------ run
    async def run(self):
        g = self.guild
        self.log(f"Building {BRAND['name']} in “{g.name}” ({g.id})")
        if self.remove_defaults:
            await self.delete_default_channels()
        await self.build_roles()
        await self.build_channels()
        await self.enable_community()
        await self.build_deferred()
        await self.order_categories()
        await self.apply_server_look()
        await self.upload_emojis()
        await self.automod()
        await self.welcome_screen()
        await self.assign_owner_roles()
        await self.post_panels()
        await self.bot_profile()
        self.save()
        self.log("\nDone ✦")
        if self.warnings:
            self.log("Warnings:")
            for w in self.warnings:
                self.log(f"  • {w}")

    # ------------------------------------------------------------ defaults
    async def delete_default_channels(self):
        self.log("• Removing Discord's default channels")
        for ch in list(self.guild.channels):
            if ch.name in DEFAULT_CHANNELS and ch.id not in self.reg.g["channels"].values():
                try:
                    await ch.delete(reason="Replaced by server setup")
                    self.log(f"  deleted {ch.name}")
                except discord.HTTPException as e:
                    self.warn(f"could not delete {ch.name}: {e}")

    # --------------------------------------------------------------- roles
    async def build_roles(self):
        self.log("• Roles")
        await self.guild.default_role.edit(permissions=EVERYONE_PERMS, reason="Server setup")
        # Create bottom-up: Discord puts every new role right above @everyone,
        # so creating in reverse order gives the final top-to-bottom order.
        for key, name, colour, hoist, mentionable, perms in reversed(layout.ROLES):
            role = self.reg.role(key)
            kwargs = dict(name=name, colour=discord.Colour(colour), hoist=hoist, mentionable=mentionable,
                          permissions=PERM_PRESETS[perms], reason="Server setup")
            if role is None:
                role = await self.guild.create_role(**kwargs)
                self.log(f"  + {name}")
            elif role < self.guild.me.top_role and not role.managed:
                await role.edit(**kwargs)
            self.reg.set_role(key, role)
        self.save()

        # enforce order (only roles below the bot's own role can be moved)
        wanted = [self.reg.role(k) for k, *_ in layout.ROLES]
        wanted = [r for r in wanted if r and r < self.guild.me.top_role]
        current = sorted(wanted, key=lambda r: r.position, reverse=True)
        if current != wanted:
            top = self.guild.me.top_role.position - 1
            try:
                await self.guild.edit_role_positions({r: top - i for i, r in enumerate(wanted)})
            except discord.HTTPException as e:
                self.warn(f"could not reorder roles ({e}); drag them into place in Server Settings → Roles")

        bots = self.reg.role("bots")
        if bots and bots not in self.guild.me.roles:
            try:
                await self.guild.me.add_roles(bots)
            except discord.HTTPException:
                pass

    # ------------------------------------------------------------ channels
    async def build_channels(self):
        self.log("• Categories & channels")
        community = self.community
        for pos, cat_spec in enumerate(layout.CATEGORIES):
            cat = self.reg.channel(cat_spec["key"])
            ow = overwrites_for(cat_spec["access"], self.reg)
            if not isinstance(cat, discord.CategoryChannel):
                cat = await self.guild.create_category(cat_spec["name"], overwrites=ow, position=pos)
                self.log(f"  + {cat_spec['name']}")
            else:
                await cat.edit(name=cat_spec["name"], overwrites=ow)
            self.reg.set_channel(cat_spec["key"], cat)

            for spec in cat_spec["channels"]:
                if spec["type"] == "forum" and not community:
                    self.deferred.append((cat_spec, spec, cat))  # needs Community — created after it's on
                    continue
                await self.ensure_channel(spec, cat, community)
            self.save()

    async def ensure_channel(self, spec: dict, cat: discord.CategoryChannel, community: bool):
        ow = overwrites_for(spec["access"], self.reg)
        ch = self.reg.channel(spec["key"])
        kind = spec["type"]
        topic = spec.get("topic", "")
        try:
            if ch is None:
                if kind == "voice":
                    ch = await cat.create_voice_channel(spec["name"], overwrites=ow, user_limit=spec.get("limit", 0))
                elif kind == "forum":
                    ch = await cat.create_forum(
                        spec["name"], topic=topic, overwrites=ow,
                        available_tags=[discord.ForumTag(name=n, emoji=e) for n, e in spec.get("tags", [])],
                        default_layout=discord.ForumLayoutType.gallery_view,
                        default_reaction_emoji="🔥",
                    )
                else:
                    ch = await cat.create_text_channel(spec["name"], overwrites=ow, topic=topic,
                                                       slowmode_delay=spec.get("slowmode", 0),
                                                       news=(kind == "news" and community))
                self.log(f"    + {spec['name']}")
            else:
                kwargs = dict(name=spec["name"], overwrites=ow, category=cat)
                if kind in ("text", "news", "forum"):
                    kwargs["topic"] = topic
                if kind in ("text", "news"):
                    kwargs["slowmode_delay"] = spec.get("slowmode", 0)
                await ch.edit(**kwargs)
        except discord.HTTPException as e:
            if kind == "forum":  # fall back to a normal text channel
                self.warn(f"forum {spec['name']} not possible ({e.text}); created a text channel instead")
                ch = await cat.create_text_channel(spec["name"], overwrites=ow, topic=topic)
            else:
                raise
        self.reg.set_channel(spec["key"], ch)
        return ch

    async def enable_community(self):
        if self.community:
            return
        self.log("• Enabling Community (needed for announcements, forums and the welcome screen)")
        try:
            edited = await self.guild.edit(
                community=True,
                rules_channel=self.reg.channel("rules"),
                public_updates_channel=self.reg.channel("discord_updates"),
                verification_level=discord.VerificationLevel.medium,
                explicit_content_filter=discord.ContentFilter.all_members,
                reason="Server setup",
            )
            self.community = "COMMUNITY" in edited.features
            await asyncio.sleep(2)  # give the gateway a moment to update the cached guild
        except discord.HTTPException as e:
            self.warn(f"could not enable Community ({e.text}). Enable it in Server Settings → Enable Community, "
                      "then run setup again.")

    async def build_deferred(self):
        community = self.community
        for cat_spec, spec, cat in self.deferred:
            await self.ensure_channel(spec, cat, community)
        # turn the announcements channel into a real announcement channel
        ann = self.reg.channel("announcements")
        if community and isinstance(ann, discord.TextChannel) and not ann.is_news():
            try:
                await ann.edit(type=discord.ChannelType.news)
            except discord.HTTPException as e:
                self.warn(f"could not make #announcements an announcement channel ({e.text})")
        self.save()

    async def order_categories(self):
        cats = [self.reg.channel(c["key"]) for c in layout.CATEGORIES]
        cats = [c for c in cats if c]
        if [c.id for c in cats] != [c.id for c in sorted(cats, key=lambda c: c.position)]:
            for i, c in enumerate(cats):
                try:
                    await c.edit(position=i)
                except discord.HTTPException:
                    pass

    # ---------------------------------------------------------- server look
    async def apply_server_look(self):
        self.log("• Server icon, banner, invite background & settings")
        g = self.bot.get_guild(self.guild.id) or self.guild
        self.guild = g
        boosts = self.reg.channel("boosts")
        flags = discord.SystemChannelFlags(join_notifications=False, premium_subscriptions=True,
                                           guild_reminder_notifications=False, join_notification_replies=False)
        kwargs = dict(
            icon=(BRANDING / "server_icon.png").read_bytes(),
            preferred_locale=discord.Locale.american_english,
            default_notifications=discord.NotificationLevel.only_mentions,
            premium_progress_bar_enabled=True,
            system_channel=boosts,
            system_channel_flags=flags,
            afk_channel=self.reg.channel("vc_afk"),
            afk_timeout=300,
            reason="Server setup",
        )
        if self.community:
            kwargs["description"] = BRAND["description"][:120]
        await g.edit(**kwargs)

        for feature, field, file, need in (("BANNER", "banner", "server_banner.png", "Boost level 2"),
                                           ("INVITE_SPLASH", "splash", "invite_splash.png", "Boost level 1")):
            if feature in g.features:
                await g.edit(**{field: (BRANDING / file).read_bytes()})
                self.log(f"  {field} set")
            else:
                self.warn(f"{field} not set: needs {need}. Upload branding/{file} later, or run setup again "
                          "after boosting.")

    async def upload_emojis(self):
        self.log("• Emojis")
        for name in layout.EMOJIS:
            if discord.utils.get(self.guild.emojis, name=name):
                continue
            try:
                await self.guild.create_custom_emoji(name=name, image=(BRANDING / "emojis" / f"{name}.png").read_bytes())
                self.log(f"  + :{name}:")
            except discord.HTTPException as e:
                self.warn(f"emoji {name} not uploaded ({e.text})")

    async def automod(self):
        """Discord's built-in AutoMod: blocks invite links, scam phrases, mention spam and slurs."""
        self.log("• AutoMod rules")
        try:
            existing = {r.name for r in await self.guild.fetch_automod_rules()}
        except discord.HTTPException as e:
            return self.warn(f"AutoMod not configured ({e.text})")
        A, T, TT = discord.AutoModRuleAction, discord.AutoModTrigger, discord.AutoModRuleTriggerType
        log_ch = self.reg.channel("mod_log")
        alert = [A(channel_id=log_ch.id)] if log_ch else []
        rules = [
            ("FC · Invite links", T(type=TT.keyword, regex_patterns=[
                r"(discord\.gg|discord(app)?\.com/invite|dsc\.gg)/[a-zA-Z0-9-]+"]),
             [A(custom_message="Invite links aren't allowed. Partnerships go through a ticket ✦")] + alert),
            ("FC · Scam phrases", T(type=TT.keyword, keyword_filter=[
                "free nitro", "nitro for free", "steam gift*", "*airdrop*", "claim your reward*",
                "crypto giveaway*", "double your money", "*onlyfans*"]),
             [A(custom_message="This message looks like a scam and was blocked.")] + alert),
            ("FC · Mention spam", T(type=TT.mention_spam, mention_limit=6, mention_raid_protection=True),
             [A(), A(duration=dt.timedelta(minutes=10))] + alert),
            ("FC · Spam", T(type=TT.spam), [A()] + alert),
            ("FC · Slurs & sexual content", T(type=TT.keyword_preset, presets=discord.AutoModPresets(
                profanity=False, sexual_content=True, slurs=True)), [A()] + alert),
        ]
        exempt = self.reg.roles(layout.STAFF)
        for name, trigger, actions in rules:
            if name in existing:
                continue
            try:
                await self.guild.create_automod_rule(
                    name=name, event_type=discord.AutoModRuleEventType.message_send, trigger=trigger,
                    actions=actions, enabled=True, exempt_roles=exempt, reason="Server setup")
                self.log(f"  + {name}")
            except discord.HTTPException as e:
                self.warn(f"AutoMod rule '{name}' not created ({e.text})")

    async def welcome_screen(self):
        if not self.community:
            return
        channels = []
        for key, desc, emoji in layout.WELCOME_SCREEN:
            ch = self.reg.channel(key)
            if ch:
                channels.append(discord.WelcomeChannel(channel=ch, description=desc, emoji=emoji))
        try:
            await self.guild.edit_welcome_screen(enabled=True, description=BRAND["description"][:140],
                                                 welcome_channels=channels)
            self.log("• Welcome screen set")
        except discord.HTTPException as e:
            self.warn(f"welcome screen not set ({e.text})")

    async def assign_owner_roles(self):
        try:
            owner = self.guild.get_member(self.guild.owner_id) or await self.guild.fetch_member(self.guild.owner_id)
        except discord.HTTPException:
            return
        roles = [r for r in self.reg.roles(["owner", "member"]) if r not in owner.roles]
        if roles:
            await owner.add_roles(*roles, reason="Server owner")
            self.log(f"• Gave {owner} the Owner role")

    # --------------------------------------------------------------- panels
    async def post_panels(self):
        self.log("• Info panels")
        for _cat, spec in layout.all_channels():
            key = spec.get("panel")
            if not key:
                continue
            ch = self.reg.channel(spec["key"])
            if not isinstance(ch, discord.TextChannel):
                continue
            existing = [m async for m in ch.history(limit=50) if m.author == self.guild.me]
            if existing and not self.repost:
                continue
            for m in existing:
                await m.delete()
            panel = PANELS[key]
            header = BRANDING / "headers" / f"header_{panel['image']}.png"
            await ch.send(file=discord.File(header, filename=header.name))
            view_cls = VIEWS.get(panel.get("view"))
            embeds = [build_embed(e, self.reg) for e in panel["embeds"]]
            if view_cls:
                await ch.send(embeds=embeds, view=view_cls())
            else:
                await ch.send(embeds=embeds)
            self.log(f"  posted {key} → {spec['name']}")

    async def bot_profile(self):
        me = self.bot.user
        if me.avatar is not None:
            return
        try:
            await me.edit(avatar=(BRANDING / "bot_avatar.png").read_bytes(),
                          banner=(BRANDING / "bot_banner.png").read_bytes())
            self.log("• Bot avatar & banner set")
        except (discord.HTTPException, TypeError) as e:
            self.warn(f"bot profile not updated ({e}). Upload branding/bot_avatar.png in the Developer Portal.")


async def run_setup(bot, guild: discord.Guild, **kwargs):
    await Builder(bot, guild, **kwargs).run()
