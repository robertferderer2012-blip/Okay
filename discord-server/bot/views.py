"""Persistent buttons and menus (they keep working after a bot restart because of fixed custom_ids)."""

from __future__ import annotations

import asyncio
import io
import re

import discord

import layout
from common import brand_embed, fmt
from content import TICKET_INTRO


def _reg(interaction: discord.Interaction):
    return interaction.client.reg(interaction.guild)


async def _log(interaction: discord.Interaction, embed: discord.Embed, file: discord.File | None = None):
    ch = _reg(interaction).channel("mod_log")
    if ch:
        try:
            await ch.send(embed=embed, file=file) if file else await ch.send(embed=embed)
        except discord.HTTPException:
            pass


# ---------------------------------------------------------------------------
# Verify
# ---------------------------------------------------------------------------
class VerifyView(discord.ui.View):
    def __init__(self):
        super().__init__(timeout=None)

    @discord.ui.button(label="Verify", emoji="✅", style=discord.ButtonStyle.success, custom_id="fc:verify")
    async def verify(self, interaction: discord.Interaction, _button: discord.ui.Button):
        reg = _reg(interaction)
        member_role = reg.role("member")
        if member_role is None:
            return await interaction.response.send_message("Setup isn't finished yet — please ping a staff member.",
                                                           ephemeral=True)
        if member_role in interaction.user.roles:
            return await interaction.response.send_message("You're already verified ✦", ephemeral=True)
        await interaction.user.add_roles(member_role, reason="Verified via button")
        await interaction.response.send_message(
            fmt("You're in ✦ Welcome to the club!\nNext: pick your pings and style in {ch:roles}, "
                "then check out {ch:top_finds}.", reg),
            ephemeral=True,
        )


# ---------------------------------------------------------------------------
# Self roles (one select menu per group in layout.SELF_ROLE_MENUS)
# ---------------------------------------------------------------------------
class RoleSelect(discord.ui.Select):
    def __init__(self, custom_id: str, placeholder: str, min_v: int, max_v: int, options: list[tuple[str, str]]):
        self.keys = [k for k, _ in options]
        opts = []
        for key, desc in options:
            name = layout.role_name(key)
            emoji, _, label = name.partition(" ")
            opts.append(discord.SelectOption(label=label or name, value=key, description=desc, emoji=emoji or None))
        super().__init__(custom_id=custom_id, placeholder=placeholder, min_values=min_v,
                         max_values=min(max_v, len(opts)), options=opts)

    async def callback(self, interaction: discord.Interaction):
        reg = _reg(interaction)
        member: discord.Member = interaction.user
        chosen = set(self.values)
        add, remove = [], []
        for key in self.keys:
            role = reg.role(key)
            if role is None:
                continue
            if key in chosen and role not in member.roles:
                add.append(role)
            elif key not in chosen and role in member.roles:
                remove.append(role)
        if add:
            await member.add_roles(*add, reason="Self roles")
        if remove:
            await member.remove_roles(*remove, reason="Self roles")
        lines = [f"➕ {r.mention}" for r in add] + [f"➖ {r.mention}" for r in remove]
        await interaction.response.send_message("\n".join(lines) or "No changes — you already had exactly these.",
                                                ephemeral=True)


class RolesView(discord.ui.View):
    def __init__(self):
        super().__init__(timeout=None)
        for custom_id, placeholder, min_v, max_v, options in layout.SELF_ROLE_MENUS:
            self.add_item(RoleSelect(custom_id, placeholder, min_v, max_v, options))


# ---------------------------------------------------------------------------
# Tickets
# ---------------------------------------------------------------------------
REASONS = {value: (label, emoji) for value, label, emoji, _ in layout.TICKET_REASONS}
UID = re.compile(r"uid:(\d+)")


def _slug(text: str) -> str:
    s = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
    return (s or "member")[:20]


class TicketOpenView(discord.ui.View):
    def __init__(self):
        super().__init__(timeout=None)

    @discord.ui.select(
        custom_id="fc:ticket:open",
        placeholder="🎫 Choose a topic to open a ticket…",
        options=[discord.SelectOption(label=label, value=value, emoji=emoji, description=desc)
                 for value, label, emoji, desc in layout.TICKET_REASONS],
    )
    async def open_ticket(self, interaction: discord.Interaction, select: discord.ui.Select):
        reg = _reg(interaction)
        guild, user = interaction.guild, interaction.user
        category = reg.channel("cat_tickets")
        if category is None:
            return await interaction.response.send_message("Tickets aren't set up yet — please ping staff.",
                                                           ephemeral=True)
        for ch in category.text_channels:
            m = UID.search(ch.topic or "")
            if m and int(m.group(1)) == user.id:
                return await interaction.response.send_message(f"You already have an open ticket: {ch.mention}",
                                                               ephemeral=True)

        await interaction.response.defer(ephemeral=True, thinking=True)
        reason = select.values[0]
        label, emoji = REASONS.get(reason, ("Ticket", "🎫"))
        number = reg.next_ticket()

        staff_ow = discord.PermissionOverwrite(view_channel=True, send_messages=True, read_message_history=True,
                                               attach_files=True, embed_links=True, manage_messages=True)
        overwrites = {
            guild.default_role: discord.PermissionOverwrite(view_channel=False),
            user: discord.PermissionOverwrite(view_channel=True, send_messages=True, read_message_history=True,
                                              attach_files=True, embed_links=True),
            guild.me: discord.PermissionOverwrite(view_channel=True, send_messages=True, manage_channels=True,
                                                  manage_messages=True, read_message_history=True),
        }
        for role in reg.roles(layout.STAFF):
            overwrites[role] = staff_ow
        if reason == "finder":  # Head Finders review Finder applications too
            for role in reg.roles(["head_finder"]):
                overwrites[role] = staff_ow

        channel = await guild.create_text_channel(
            f"{emoji}・ticket-{number:04d}-{_slug(user.name)}",
            category=category,
            overwrites=overwrites,
            topic=f"{label} · opened by {user} · uid:{user.id}",
            reason=f"Ticket opened by {user}",
        )
        embed = brand_embed(f"{emoji} {label} — ticket #{number:04d}", TICKET_INTRO.get(reason, ""))
        embed.set_footer(text="A staff member will answer soon. Press Close when your issue is solved.")
        support = reg.role("support")
        await channel.send(
            content=f"{user.mention}" + (f" {support.mention}" if support else ""),
            embed=embed,
            view=TicketControlsView(),
            allowed_mentions=discord.AllowedMentions(users=True, roles=True),
        )
        await interaction.followup.send(f"Your ticket is open: {channel.mention}", ephemeral=True)
        await _log(interaction, brand_embed("🎫 Ticket opened",
                                            f"{channel.mention} · **{label}** · by {user.mention} (`{user.id}`)"))


class TicketControlsView(discord.ui.View):
    def __init__(self):
        super().__init__(timeout=None)

    @discord.ui.button(label="Claim", emoji="🙋", style=discord.ButtonStyle.secondary, custom_id="fc:ticket:claim")
    async def claim(self, interaction: discord.Interaction, _button: discord.ui.Button):
        if not _reg(interaction).is_staff(interaction.user):
            return await interaction.response.send_message("Only staff can claim tickets.", ephemeral=True)
        await interaction.response.send_message(f"🙋 {interaction.user.mention} is handling this ticket.")

    @discord.ui.button(label="Close", emoji="🔒", style=discord.ButtonStyle.danger, custom_id="fc:ticket:close")
    async def close(self, interaction: discord.Interaction, _button: discord.ui.Button):
        m = UID.search(interaction.channel.topic or "")
        is_owner = bool(m and int(m.group(1)) == interaction.user.id)
        if not (is_owner or _reg(interaction).is_staff(interaction.user)):
            return await interaction.response.send_message("You can't close this ticket.", ephemeral=True)
        await interaction.response.send_message("Close this ticket? A transcript is saved for staff.",
                                                view=ConfirmCloseView(), ephemeral=True)


class ConfirmCloseView(discord.ui.View):
    def __init__(self):
        super().__init__(timeout=60)

    @discord.ui.button(label="Yes, close it", style=discord.ButtonStyle.danger)
    async def confirm(self, interaction: discord.Interaction, _button: discord.ui.Button):
        channel = interaction.channel
        await interaction.response.edit_message(content="Closing in 5 seconds…", view=None)

        lines = []
        async for msg in channel.history(limit=1000, oldest_first=True):
            text = msg.content or ""
            if msg.embeds:
                text += " " + " | ".join(filter(None, (e.title or e.description for e in msg.embeds)))
            if msg.attachments:
                text += " " + " ".join(a.url for a in msg.attachments)
            lines.append(f"[{msg.created_at:%Y-%m-%d %H:%M}] {msg.author}: {text.strip()}")
        transcript = discord.File(io.BytesIO("\n".join(lines).encode()), filename=f"{channel.name}.txt")
        await _log(interaction, brand_embed("🔒 Ticket closed",
                                            f"`{channel.name}` · closed by {interaction.user.mention}\n"
                                            f"{channel.topic or ''}"), transcript)
        await asyncio.sleep(5)
        await channel.delete(reason=f"Ticket closed by {interaction.user}")

    @discord.ui.button(label="Cancel", style=discord.ButtonStyle.secondary)
    async def cancel(self, interaction: discord.Interaction, _button: discord.ui.Button):
        await interaction.response.edit_message(content="Cancelled — the ticket stays open.", view=None)


def persistent_views() -> list[discord.ui.View]:
    return [VerifyView(), RolesView(), TicketOpenView(), TicketControlsView()]


VIEWS = {"verify": VerifyView, "roles": RolesView, "tickets": TicketOpenView}
