"""Personal welcome card: avatar + name drawn on branding/welcome_card_bg.png."""

from __future__ import annotations

import io

from PIL import Image, ImageDraw, ImageFont, ImageOps

from common import BRANDING, FONTS

CREAM = (242, 237, 228)
LIME = (215, 255, 58)
GREY = (138, 138, 144)

AVATAR_CENTER = (250, 250)
AVATAR_SIZE = 300
TEXT_X = 470
TEXT_MAX_W = 1400 - TEXT_X - 70


def _font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONTS / name), size)


def _fit(draw: ImageDraw.ImageDraw, text: str, font_name: str, start: int, min_size: int, max_w: int):
    size = start
    while size > min_size:
        f = _font(font_name, size)
        if draw.textlength(text, font=f) <= max_w:
            return f, text
        size -= 4
    f = _font(font_name, min_size)
    while text and draw.textlength(text + "…", font=f) > max_w:
        text = text[:-1]
    return f, text + "…"


def card_name(display_name: str, username: str) -> str:
    """The brand fonts only cover Latin letters — fall back to the (ASCII) username for emoji/CJK names."""
    if display_name and all(ord(c) < 0x250 or c in "’‘“”–—…" for c in display_name):
        return display_name
    return username


def render_welcome_card(display_name: str, member_number: int, avatar_bytes: bytes | None) -> io.BytesIO:
    card = Image.open(BRANDING / "welcome_card_bg.png").convert("RGBA")
    draw = ImageDraw.Draw(card)

    # avatar, cropped to a circle
    if avatar_bytes:
        try:
            av = Image.open(io.BytesIO(avatar_bytes)).convert("RGBA")
            av = ImageOps.fit(av, (AVATAR_SIZE, AVATAR_SIZE), Image.LANCZOS)
            mask = Image.new("L", (AVATAR_SIZE * 4, AVATAR_SIZE * 4), 0)
            ImageDraw.Draw(mask).ellipse((0, 0, AVATAR_SIZE * 4, AVATAR_SIZE * 4), fill=255)
            mask = mask.resize((AVATAR_SIZE, AVATAR_SIZE), Image.LANCZOS)
            x, y = AVATAR_CENTER[0] - AVATAR_SIZE // 2, AVATAR_CENTER[1] - AVATAR_SIZE // 2
            card.paste(av, (x, y), mask)
        except Exception:
            pass  # keep the empty circle if the avatar can't be read

    draw.text((TEXT_X, 118), "WELCOME TO THE CLUB,", font=_font("Anton-Regular.ttf", 84), fill=CREAM)
    name_font, name = _fit(draw, display_name, "InstrumentSerif-Italic.ttf", 136, 64, TEXT_MAX_W)
    draw.text((TEXT_X, 206), name, font=name_font, fill=LIME)
    draw.text((TEXT_X, 402), f"MEMBER #{member_number:,}", font=_font("SpaceGrotesk-Bold.ttf", 30), fill=GREY)

    out = io.BytesIO()
    card.convert("RGB").save(out, "PNG", optimize=True)
    out.seek(0)
    return out


if __name__ == "__main__":  # quick local preview: python welcome_card.py
    from pathlib import Path

    demo = (BRANDING / "server_icon.png").read_bytes()
    Path(BRANDING / "welcome_card_example.png").write_bytes(render_welcome_card("stylehunter", 1337, demo).read())
    print("wrote", BRANDING / "welcome_card_example.png")
