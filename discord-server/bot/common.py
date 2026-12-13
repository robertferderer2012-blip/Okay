"""Shared helpers: paths, saved IDs (state.json), key -> role/channel lookup, embed building."""

from __future__ import annotations

import json
import os
import re
from pathlib import Path

import discord

import layout
from layout import BRAND

BOT_DIR = Path(__file__).resolve().parent
BRANDING = BOT_DIR.parent / "branding"
FONTS = BRANDING / "src" / "fonts"
STATE_FILE = BOT_DIR / "state.json"


# ---------------------------------------------------------------------------
# .env loading (no extra dependency)
# ---------------------------------------------------------------------------
def load_env(path: Path = BOT_DIR / ".env") -> None:
    if not path.exists():
        return
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


# ---------------------------------------------------------------------------
# State: IDs of everything setup created, per guild
# ---------------------------------------------------------------------------
class State:
    def __init__(self, path: Path = STATE_FILE):
        self.path = path
        self.data: dict = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}

    def guild(self, guild_id: int) -> dict:
        g = self.data.setdefault(str(guild_id), {})
        g.setdefault("roles", {})
        g.setdefault("channels", {})
        g.setdefault("ticket_counter", 0)
        return g

    def save(self) -> None:
        self.path.write_text(json.dumps(self.data, indent=2), encoding="utf-8")


class Registry:
    """Resolves layout keys (e.g. 'rules', 'finder') to live Discord objects."""

    def __init__(self, guild: discord.Guild, state: State):
        self.guild = guild
        self.state = state
        self.g = state.guild(guild.id)

    # roles -----------------------------------------------------------------
    def role(self, key: str) -> discord.Role | None:
        rid = self.g["roles"].get(key)
        role = self.guild.get_role(rid) if rid else None
        if role is None:
            role = discord.utils.get(self.guild.roles, name=layout.role_name(key))
        return role

    def roles(self, keys) -> list[discord.Role]:
        return [r for r in (self.role(k) for k in keys) if r is not None]

    def set_role(self, key: str, role: discord.Role) -> None:
        self.g["roles"][key] = role.id

    # channels --------------------------------------------------------------
    def channel(self, key: str):
        cid = self.g["channels"].get(key)
        ch = self.guild.get_channel(cid) if cid else None
        if ch is None:
            name = _channel_name(key)
            if name:
                ch = discord.utils.get(self.guild.channels, name=_discord_name(name, key))
        return ch

    def set_channel(self, key: str, channel) -> None:
        self.g["channels"][key] = channel.id

    def next_ticket(self) -> int:
        self.g["ticket_counter"] += 1
        self.state.save()
        return self.g["ticket_counter"]

    # misc ------------------------------------------------------------------
    def emoji(self, name: str, fallback: str):
        return discord.utils.get(self.guild.emojis, name=name) or fallback

    def is_staff(self, member: discord.Member) -> bool:
        if member.guild_permissions.administrator or member.guild_permissions.manage_guild:
            return True
        return any(r in member.roles for r in self.roles(layout.STAFF))

    def is_finder(self, member: discord.Member) -> bool:
        return self.is_staff(member) or any(r in member.roles for r in self.roles(layout.FINDERS))


def _channel_name(key: str) -> str | None:
    for cat in layout.CATEGORIES:
        if cat["key"] == key:
            return cat["name"]
        for ch in cat["channels"]:
            if ch["key"] == key:
                return ch["name"]
    return None


def _discord_name(name: str, key: str) -> str:
    """Discord lower-cases text channel names and swaps spaces for dashes; categories/voice keep theirs."""
    for cat in layout.CATEGORIES:
        if cat["key"] == key:
            return name
        for ch in cat["channels"]:
            if ch["key"] == key and ch["type"] in ("text", "news", "forum"):
                return name.lower().replace(" ", "-")
    return name


# ---------------------------------------------------------------------------
# Text formatting + embeds
# ---------------------------------------------------------------------------
_TOKEN = re.compile(r"\{(ch|role):([a-z0-9_]+)\}")


def fmt(text: str, reg: Registry | None) -> str:
    def sub(m: re.Match) -> str:
        kind, key = m.groups()
        if kind == "ch":
            ch = reg.channel(key) if reg else None
            return ch.mention if ch else f"#{_channel_name(key) or key}"
        role = reg.role(key) if reg else None
        return role.mention if role else f"@{layout.role_name(key)}"

    return _TOKEN.sub(sub, text.replace("{brand}", BRAND["name"]))


def brand_embed(title: str | None = None, description: str | None = None, *, color: int | None = None) -> discord.Embed:
    return discord.Embed(title=title, description=description, color=color or BRAND["color"])


def build_embed(spec: dict, reg: Registry | None) -> discord.Embed:
    e = brand_embed(fmt(spec["title"], reg) if spec.get("title") else None,
                    fmt(spec["description"], reg) if spec.get("description") else None)
    for name, value, inline in spec.get("fields", []):
        e.add_field(name=fmt(name, reg), value=fmt(value, reg), inline=inline)
    footer = spec.get("footer")
    e.set_footer(text=f"{BRAND['name']} ✦ {footer}" if footer else f"{BRAND['name']} ✦ {BRAND['tagline']}")
    return e
