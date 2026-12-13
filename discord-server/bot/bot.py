"""SCOUT — the FINDERS CLUB bot.

    python bot.py plan                    print the full server layout (no token needed)
    python bot.py setup --remove-defaults build the server once (roles, channels, panels, look)
    python bot.py run                     run the bot: verify, roles, tickets, welcome cards, /find ...

Settings come from bot/.env (see .env.example): DISCORD_TOKEN and GUILD_ID.
"""

from __future__ import annotations

import argparse
import asyncio
import datetime as dt
import logging
import os
import sys
from urllib.parse import urlparse

import discord
from discord import app_commands

import layout
from common import State, Registry, brand_embed, fmt, load_env
from layout import BRAND

log = logging.getLogger("scout")


class Scout(discord.Client):
    def __init__(self, mode: str, guild_id: int | None, setup_kwargs: dict | None = None):
        intents = discord.Intents.default()
        intents.members = True  # welcome cards + member counts (enable "Server Members Intent" in the portal)
        super().__init__(intents=intents, allowed_mentions=discord.AllowedMentions(everyone=False, roles=False))
        self.mode = mode
        self.guild_id = guild_id
        self.setup_kwargs = setup_kwargs or {}
        self.state = State()
        self.tree = app_commands.CommandTree(self)

    def reg(self, guild: discord.Guild) -> Registry:
        return Registry(guild, self.state)

    def target_guild(self) -> discord.Guild | None:
        if self.guild_id:
            return self.get_guild(self.guild_id)
        return self.guilds[0] if len(self.guilds) == 1 else None

    async def setup_hook(self):
        if self.mode != "run":
            return
        from views import persistent_views
        for view in persistent_views():
            self.add_view(view)
        register_commands(self)
        if self.guild_id:
            guild = discord.Object(self.guild_id)
            self.tree.copy_global_to(guild=guild)
            await self.tree.sync(guild=guild)  # guild sync = commands show up instantly
        else:
            await self.tree.sync()

    async def on_ready(self):
        log.info("Logged in as %s (%s)", self.user, self.user.id)
        guild = self.target_guild()
        if guild is None:
            log.error("Bot is not in the server. Set GUILD_ID in .env and invite the bot first (see README).")
            if self.mode == "setup":
                await self.close()
            return
        if self.mode == "setup":
            from setup_server import run_setup
            try:
                await run_setup(self, guild, **self.setup_kwargs)
            except discord.Forbidden as e:
                log.error("Missing permissions: %s — invite the bot with the Administrator permission.", e.text)
            finally:
                await self.close()
            return
        await self.change_presence(activity=discord.Activity(type=discord.ActivityType.watching, name="for new finds 🔎"))
        await ensure_booster_access(self, guild)

    # ----------------------------------------------------------- events
    async def on_member_join(self, member: discord.Member):
        if self.mode != "run":
            return
        reg = self.reg(member.guild)
        welcome = reg.channel("welcome")
        if welcome:
            from welcome_card import card_name, render_welcome_card
            try:
                avatar = await member.display_avatar.replace(size=512, format="png").read()
            except discord.HTTPException:
                avatar = None
            card = await asyncio.to_thread(render_welcome_card, card_name(member.display_name, member.name),
                                           member.guild.member_count or 0, avatar)
            await welcome.send(
                content=fmt(f"Welcome {member.mention} ✦ read {{ch:rules}} and unlock the server in {{ch:verify}}.",
                            reg),
                file=discord.File(card, filename="welcome.png"),
                allowed_mentions=discord.AllowedMentions(users=True),
            )
        await mod_log(reg, brand_embed("📥 Member joined",
                                       f"{member.mention} `{member.id}`\nAccount created "
                                       f"{discord.utils.format_dt(member.created_at, 'R')}"))

    async def on_member_remove(self, member: discord.Member):
        if self.mode == "run":
            await mod_log(self.reg(member.guild), brand_embed("📤 Member left", f"{member} `{member.id}`",
                                                              color=0xFF4D5E))

    async def on_member_update(self, before: discord.Member, after: discord.Member):
        booster = after.guild.premium_subscriber_role
        if self.mode == "run" and booster and booster in after.roles and booster not in before.roles:
            await ensure_booster_access(self, after.guild)
            vip_chat = self.reg(after.guild).channel("vip_chat")
            if vip_chat:
                await vip_chat.send(f"💎 {after.mention} just boosted the club — welcome to the VIP lounge!",
                                    allowed_mentions=discord.AllowedMentions(users=True))


async def mod_log(reg: Registry, embed: discord.Embed):
    ch = reg.channel("mod_log")
    if ch:
        try:
            await ch.send(embed=embed)
        except discord.HTTPException:
            pass


async def ensure_booster_access(bot: Scout, guild: discord.Guild):
    """The 'Server Booster' role only exists after the first boost, so give it VIP access when it appears."""
    booster = guild.premium_subscriber_role
    if booster is None:
        return
    reg = bot.reg(guild)
    for key, send in (("cat_vip", True), ("vip_chat", True), ("early_finds", False)):
        ch = reg.channel(key)
        if ch and booster not in ch.overwrites:
            try:
                await ch.set_permissions(booster, view_channel=True, send_messages=send, add_reactions=True,
                                         reason="Booster perks")
            except discord.HTTPException:
                pass


# ---------------------------------------------------------------------------
# Slash commands
# ---------------------------------------------------------------------------
FIND_CHOICES = [app_commands.Choice(name=label, value=key) for key, label in layout.FIND_CHANNELS]


def _valid_url(url: str) -> bool:
    p = urlparse(url)
    return p.scheme in ("http", "https") and bool(p.netloc)


def register_commands(bot: Scout):
    tree = bot.tree

    @tree.command(name="find", description="Post a new find (Finders & staff)")
    @app_commands.describe(
        channel="Where should the find go?", item="Item name, e.g. 'Carhartt Detroit Jacket — Black'",
        price="Price incl. currency, e.g. '$89' or '€74 (was €140)'", link="Link to the item (https://…)",
        image="Photo of the item", store="Store name (optional)", sizing="Sizing notes, e.g. 'fits big, size down'",
        notes="Why it's a good find", ping="Ping members who picked the notification role",
    )
    @app_commands.choices(channel=FIND_CHOICES)
    async def find(interaction: discord.Interaction, channel: app_commands.Choice[str], item: str, price: str,
                   link: str, image: discord.Attachment | None = None, store: str | None = None,
                   sizing: str | None = None, notes: str | None = None, ping: bool = False):
        reg = bot.reg(interaction.guild)
        if not reg.is_finder(interaction.user):
            return await interaction.response.send_message("Only Finders and staff can post finds. Want to become "
                                                           "a Finder? Open a ticket ✦", ephemeral=True)
        if not _valid_url(link):
            return await interaction.response.send_message("That link doesn't look right — it must start with "
                                                           "https://", ephemeral=True)
        target = reg.channel(channel.value)
        if not isinstance(target, discord.TextChannel):
            return await interaction.response.send_message("That channel doesn't exist anymore.", ephemeral=True)
        await interaction.response.defer(ephemeral=True, thinking=True)

        e = brand_embed(item[:256], notes[:2000] if notes else None)
        e.url = link
        e.add_field(name="💰 Price", value=price[:1024], inline=True)
        e.add_field(name="🏬 Store", value=(store or urlparse(link).netloc.removeprefix("www."))[:1024], inline=True)
        if sizing:
            e.add_field(name="📏 Sizing", value=sizing[:1024], inline=True)
        e.set_footer(text=f"Found by {interaction.user.display_name} · {BRAND['name']} · vote W / L below",
                     icon_url=interaction.user.display_avatar.url)
        e.timestamp = discord.utils.utcnow()

        files = []
        if image is not None:
            if not (image.content_type or "").startswith("image/"):
                return await interaction.followup.send("The attachment must be an image.", ephemeral=True)
            f = await image.to_file()  # re-upload so the picture never expires
            files.append(f)
            e.set_image(url=f"attachment://{f.filename}")

        view = discord.ui.View()
        view.add_item(discord.ui.Button(label="Open link", emoji="🔗", url=link))
        content = None
        if ping:
            role = reg.role(layout.FIND_PING.get(channel.value, "ping_finds"))
            content = role.mention if role else None

        msg = await target.send(content=content, embed=e, files=files, view=view,
                                allowed_mentions=discord.AllowedMentions(roles=True))
        for emoji in (reg.emoji("fc_w", "🇼"), reg.emoji("fc_l", "🇱")):
            try:
                await msg.add_reaction(emoji)
            except discord.HTTPException:
                pass
        try:
            await msg.create_thread(name=f"💬 {item}"[:100], auto_archive_duration=1440)
        except discord.HTTPException:
            pass
        await interaction.followup.send(f"Posted ✦ {msg.jump_url}", ephemeral=True)

    @tree.command(name="announce", description="Post an announcement (staff)")
    @app_commands.describe(title="Headline", message="Text — write \\n for a new line", image="Optional image",
                           ping="Ping the Announcements role")
    async def announce(interaction: discord.Interaction, title: str, message: str,
                       image: discord.Attachment | None = None, ping: bool = False):
        reg = bot.reg(interaction.guild)
        if not reg.is_staff(interaction.user):
            return await interaction.response.send_message("Staff only.", ephemeral=True)
        target = reg.channel("announcements")
        if target is None:
            return await interaction.response.send_message("No announcements channel found.", ephemeral=True)
        await interaction.response.defer(ephemeral=True, thinking=True)
        e = brand_embed(title[:256], message.replace("\\n", "\n")[:4000])
        e.set_footer(text=f"{BRAND['name']} ✦ posted by {interaction.user.display_name}")
        files = []
        if image is not None:
            f = await image.to_file()
            files.append(f)
            e.set_image(url=f"attachment://{f.filename}")
        role = reg.role("ping_news") if ping else None
        msg = await target.send(content=role.mention if role else None, embed=e, files=files,
                                allowed_mentions=discord.AllowedMentions(roles=True))
        if target.is_news():
            try:
                await msg.publish()  # pushes it to servers that follow the channel
            except discord.HTTPException:
                pass
        await interaction.followup.send(f"Announced ✦ {msg.jump_url}", ephemeral=True)

    @tree.command(name="drop", description="Add a release to the drop calendar (staff & Finders)")
    @app_commands.describe(item="Item / collection name", date="Release date as YYYY-MM-DD",
                           time_utc="Release time in UTC as HH:MM (e.g. 15:00)", price="Retail price",
                           link="Official store link", image="Optional image", ping="Ping the Drop Calendar role")
    async def drop(interaction: discord.Interaction, item: str, date: str, time_utc: str, price: str,
                   link: str | None = None, image: discord.Attachment | None = None, ping: bool = False):
        reg = bot.reg(interaction.guild)
        if not reg.is_finder(interaction.user):
            return await interaction.response.send_message("Only Finders and staff can add drops.", ephemeral=True)
        try:
            when = dt.datetime.strptime(f"{date} {time_utc}", "%Y-%m-%d %H:%M").replace(tzinfo=dt.timezone.utc)
        except ValueError:
            return await interaction.response.send_message("Use date `YYYY-MM-DD` and time `HH:MM`, e.g. "
                                                           "`2027-03-01` and `15:00`.", ephemeral=True)
        if link and not _valid_url(link):
            return await interaction.response.send_message("The link must start with https://", ephemeral=True)
        target = reg.channel("drop_calendar")
        if target is None:
            return await interaction.response.send_message("No drop calendar channel found.", ephemeral=True)
        await interaction.response.defer(ephemeral=True, thinking=True)
        e = brand_embed(f"🗓️ {item}"[:256])
        e.add_field(name="📅 Drops", value=f"{discord.utils.format_dt(when, 'F')}\n"
                                           f"({discord.utils.format_dt(when, 'R')})", inline=True)
        e.add_field(name="💰 Retail", value=price[:1024], inline=True)
        if link:
            e.add_field(name="🔗 Where", value=f"[Official store]({link})", inline=True)
        e.set_footer(text=f"{BRAND['name']} ✦ times show in your own time zone")
        files = []
        if image is not None:
            f = await image.to_file()
            files.append(f)
            e.set_image(url=f"attachment://{f.filename}")
        role = reg.role("ping_drops") if ping else None
        msg = await target.send(content=role.mention if role else None, embed=e, files=files,
                                allowed_mentions=discord.AllowedMentions(roles=True))
        await msg.add_reaction("⏰")
        await interaction.followup.send(f"Added to the calendar ✦ {msg.jump_url}", ephemeral=True)

    @tree.command(name="welcome-preview", description="Show the welcome card for yourself (staff)")
    async def welcome_preview(interaction: discord.Interaction):
        if not bot.reg(interaction.guild).is_staff(interaction.user):
            return await interaction.response.send_message("Staff only.", ephemeral=True)
        from welcome_card import card_name, render_welcome_card
        await interaction.response.defer(ephemeral=True, thinking=True)
        avatar = await interaction.user.display_avatar.replace(size=512, format="png").read()
        card = await asyncio.to_thread(render_welcome_card,
                                       card_name(interaction.user.display_name, interaction.user.name),
                                       interaction.guild.member_count or 0, avatar)
        await interaction.followup.send(file=discord.File(card, filename="welcome.png"), ephemeral=True)


# ---------------------------------------------------------------------------
# plan: print the layout as Markdown
# ---------------------------------------------------------------------------
ACCESS_LABEL = {
    "public_ro": "everyone can read · staff write", "verify": "only unverified members see it",
    "members_ro": "members read & react · staff write", "members": "members read & write",
    "finds": "members read, react & discuss in threads · Finders post",
    "vip": "VIP, Boosters, Partners & staff", "vip_finds": "VIP & Boosters read · Finders post",
    "finder_hub": "Finders & staff", "staff": "staff only", "staff_ro": "staff read · bot writes",
    "voice": "members can join",
}


def print_plan():
    out = [f"# {BRAND['name']} — server layout", "", f"> {BRAND['description']}", "", "## Roles", "",
           "| Role | Colour | Shown separately | Permissions |", "|---|---|---|---|"]
    for _key, name, colour, hoist, _m, perms in layout.ROLES:
        out.append(f"| {name} | {f'`#{colour:06X}`' if colour else '—'} | {'yes' if hoist else '—'} | {perms} |")
    out += ["", "## Channels", ""]
    for cat in layout.CATEGORIES:
        out.append(f"### {cat['name']}  _( {ACCESS_LABEL[cat['access']]} )_")
        if not cat["channels"]:
            out.append("- _private ticket channels are created here automatically_")
        for ch in cat["channels"]:
            kind = {"text": "#", "news": "📣", "forum": "🗂️ forum", "voice": "🔊"}[ch["type"]]
            extra = f" · slowmode {ch['slowmode']}s" if ch.get("slowmode") else ""
            panel = f" · bot panel: **{ch['panel']}**" if ch.get("panel") else ""
            out.append(f"- `{kind}` **{ch['name']}** — {ACCESS_LABEL[ch['access']]}{extra}{panel}")
        out.append("")
    out += ["## Self-role menus (#roles)", ""]
    for _cid, placeholder, _mn, mx, opts in layout.SELF_ROLE_MENUS:
        out.append(f"- **{placeholder}** (up to {mx}): " + ", ".join(layout.role_name(k) for k, _ in opts))
    out += ["", "## Custom emojis", "", " ".join(f"`:{e}:`" for e in layout.EMOJIS), ""]
    print("\n".join(out))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="mode", required=True)
    sub.add_parser("plan", help="print the server layout")
    s = sub.add_parser("setup", help="build the server once")
    s.add_argument("--remove-defaults", action="store_true",
                   help="delete Discord's default #general / General voice channels")
    s.add_argument("--repost", action="store_true", help="delete and re-post the bot's info panels")
    sub.add_parser("run", help="run the bot")
    args = parser.parse_args()

    if args.mode == "plan":
        return print_plan()

    load_env()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s", datefmt="%H:%M:%S")
    token = os.environ.get("DISCORD_TOKEN", "").strip()
    if not token or token.startswith("paste"):
        sys.exit("DISCORD_TOKEN missing — copy .env.example to .env and paste your bot token (see README).")
    guild_id = int(os.environ["GUILD_ID"]) if os.environ.get("GUILD_ID", "").strip().isdigit() else None

    kwargs = {"remove_defaults": args.remove_defaults, "repost": args.repost} if args.mode == "setup" else {}
    bot = Scout(args.mode, guild_id, kwargs)
    try:
        bot.run(token, log_handler=None)
    except discord.PrivilegedIntentsRequired:
        sys.exit("Turn on 'SERVER MEMBERS INTENT' in the Developer Portal → your app → Bot, then try again.")
    except discord.LoginFailure:
        sys.exit("The bot token is wrong. Reset it in the Developer Portal → Bot and paste the new one into .env.")


if __name__ == "__main__":
    main()
