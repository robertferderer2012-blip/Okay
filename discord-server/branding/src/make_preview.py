"""Renders branding/preview.png: a Discord-style mock-up of the finished server, built from bot/layout.py.

    python make_preview.py
"""

import base64
import html
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BRANDING = HERE.parent
sys.path.insert(0, str(BRANDING.parent / "bot"))
import layout  # noqa: E402


def data_uri(path: Path) -> str:
    return "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode()


def font_face(family, file, style="normal", weight=400):
    return (f"@font-face{{font-family:'{family}';font-style:{style};font-weight:{weight};"
            f"src:url(data:font/ttf;base64,{base64.b64encode((HERE / 'fonts' / file).read_bytes()).decode()})}}")


ROLE_COLOURS = {key: f"#{c:06X}" for key, _n, c, *_ in layout.ROLES}
esc = html.escape


def sidebar() -> str:
    rows = []
    active = "top_finds"
    for cat in layout.CATEGORIES:
        if cat["key"] in ("cat_staff", "cat_tickets"):
            continue
        rows.append(f'<div class="cat">⌄ {esc(cat["name"])}</div>')
        for ch in cat["channels"]:
            if ch["key"] == "verify":
                continue
            icon = {"text": "#", "news": "📣", "forum": "🗂", "voice": "🔊"}[ch["type"]]
            if ch["type"] == "voice":
                name = esc(ch["name"].split(" ", 1)[1])
            else:
                name = esc(ch["name"])
            cls = "ch active" if ch["key"] == active else "ch"
            unread = ' <span class="dot"></span>' if ch["key"] in ("budget_finds", "sneakers", "general") else ""
            rows.append(f'<div class="{cls}"><span class="hash">{icon}</span>{name}{unread}</div>')
    return "\n".join(rows)


def members() -> str:
    groups = [
        ("owner", "👑 Owner", ["vault"]),
        ("mod", "⚔️ Moderator", ["kaito", "mira.fits"]),
        ("head_finder", "🔎 Head Finder", ["thriftqueen"]),
        ("finder", "🏷️ Finder", ["stylehunter", "noah_archive", "lena.k", "drip.doctor"]),
        ("vip", "💎 VIP", ["sami", "juno"]),
        ("member", "Member", ["alex", "fitpics", "oldmoneyollie", "y2k.yuki", "vintage.v", "marco"]),
    ]
    out = []
    palette = ["#5865F2", "#3BA55C", "#FAA61A", "#ED4245", "#EB459E", "#9B59B6", "#1ABC9C"]
    i = 0
    for key, title, names in groups:
        out.append(f'<div class="mgroup">{esc(title.split(" ", 1)[-1]).upper()} — {len(names)}</div>')
        for n in names:
            out.append(f'<div class="member"><span class="av" style="background:{palette[i % 7]}">{n[0].upper()}'
                       f'</span><span style="color:{ROLE_COLOURS[key]}">{esc(n)}</span></div>')
            i += 1
    return "\n".join(out)


def build_html() -> str:
    icon = data_uri(BRANDING / "server_icon.png")
    banner = data_uri(BRANDING / "server_banner.png")
    avatar = data_uri(BRANDING / "bot_avatar.png")
    header = data_uri(BRANDING / "headers" / "header_finds.png")
    em_w = data_uri(BRANDING / "emojis" / "fc_w.png")
    em_l = data_uri(BRANDING / "emojis" / "fc_l.png")
    fonts = "".join([font_face("Space Grotesk", "SpaceGrotesk-Regular.ttf"),
                     font_face("Space Grotesk", "SpaceGrotesk-Medium.ttf", weight=500),
                     font_face("Space Grotesk", "SpaceGrotesk-Bold.ttf", weight=700)])
    lime = "#D7FF3A"
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>{fonts}
*{{margin:0;padding:0;box-sizing:border-box}}
body{{width:1600px;height:1000px;font-family:'Space Grotesk',sans-serif;background:#313338;color:#DBDEE1;display:flex;overflow:hidden}}
.rail{{width:72px;background:#1E1F22;display:flex;flex-direction:column;align-items:center;padding-top:12px;gap:8px}}
.rail .s{{width:48px;height:48px;border-radius:50%;background:#313338}}
.rail .sel{{border-radius:16px;overflow:hidden;position:relative}}
.rail .pill{{position:absolute;left:0;width:4px;height:40px;background:#fff;border-radius:0 4px 4px 0}}
.rail .sep{{width:32px;height:2px;background:#35363C;border-radius:1px}}
.side{{width:264px;background:#2B2D31;display:flex;flex-direction:column;overflow:hidden}}
.banner{{flex:none;height:148px;background:url({banner}) center/cover;position:relative}}
.banner::before{{content:'';position:absolute;inset:0 0 auto 0;height:44px;background:linear-gradient(rgba(0,0,0,.55),rgba(0,0,0,0))}}
.banner .nm{{position:absolute;z-index:1;left:16px;top:12px;font-weight:700;font-size:15px;color:#fff;text-shadow:0 1px 4px #000}}
.list{{padding:8px 8px 0 8px;overflow:hidden}}
.cat{{font-size:11.5px;font-weight:700;color:#949BA4;letter-spacing:.02em;margin:16px 0 4px 2px;text-transform:uppercase}}
.ch{{font-size:15px;color:#949BA4;padding:5px 8px;border-radius:4px;display:flex;align-items:center;gap:6px;white-space:nowrap}}
.ch .hash{{color:#80848E;width:18px;text-align:center;font-size:15px}}
.ch.active{{background:#404249;color:#fff}}
.dot{{width:8px;height:8px;border-radius:50%;background:#fff;margin-left:auto}}
.main{{flex:1;display:flex;flex-direction:column}}
.top{{height:48px;border-bottom:1px solid #26272B;display:flex;align-items:center;padding:0 16px;gap:10px;font-weight:700;color:#fff}}
.top .t{{font-weight:400;color:#949BA4;font-size:14px;border-left:1px solid #3F4147;padding-left:12px}}
.msgs{{flex:1;padding:16px 16px 0 16px;overflow:hidden;display:flex;flex-direction:column;justify-content:flex-end;gap:18px}}
.msg{{display:flex;gap:16px}}
.msg .av{{width:40px;height:40px;border-radius:50%;flex:none;background:url({avatar}) center/cover}}
.who{{font-weight:500;color:#fff;font-size:15px;display:flex;align-items:center;gap:6px}}
.app{{background:#5865F2;color:#fff;font-size:10px;font-weight:700;padding:1px 5px;border-radius:3px}}
.time{{color:#949BA4;font-size:12px;font-weight:400}}
.embed{{margin-top:6px;background:#2B2D31;border-left:4px solid {lime};border-radius:4px;padding:12px 16px 14px 12px;width:560px}}
.embed h3{{color:#00A8FC;font-size:16px;margin-bottom:6px}}
.embed h3.plain{{color:#fff}}
.embed p{{font-size:14px;line-height:1.4;color:#DBDEE1}}
.fields{{display:flex;gap:28px;margin-top:10px}}
.fields b{{display:block;font-size:13px;color:#fff;margin-bottom:2px}}
.fields span{{font-size:14px}}
.foot{{margin-top:10px;font-size:12px;color:#949BA4;display:flex;align-items:center;gap:6px}}
.foot i{{width:18px;height:18px;border-radius:50%;background:#EB459E;display:inline-block}}
.btn{{display:inline-flex;align-items:center;gap:6px;background:#4E5058;color:#fff;font-size:14px;font-weight:500;padding:6px 14px;border-radius:4px;margin-top:8px}}
.reacts{{display:flex;gap:6px;margin-top:8px}}
.react{{display:flex;align-items:center;gap:6px;background:#2B2D31;border:1px solid #3F4147;border-radius:8px;padding:3px 8px;font-size:14px;font-weight:700;color:#DBDEE1}}
.react.on{{background:rgba(88,101,242,.15);border-color:#5865F2}}
.react img{{width:18px;height:18px}}
.thread{{margin-top:8px;background:#2B2D31;border-radius:4px;padding:8px 12px;font-size:13px;width:560px;color:#949BA4}}
.thread b{{color:#fff}}
.input{{margin:16px;height:44px;border-radius:8px;background:#383A40;color:#6D6F78;display:flex;align-items:center;padding:0 16px;font-size:15px}}
.mem{{width:240px;background:#2B2D31;padding:8px 8px;overflow:hidden}}
.mgroup{{font-size:11.5px;font-weight:700;color:#949BA4;margin:18px 0 6px 8px}}
.member{{display:flex;align-items:center;gap:10px;padding:5px 8px;font-size:15px;font-weight:500}}
.member .av{{width:32px;height:32px;border-radius:50%;display:flex;align-items:center;justify-content:center;color:#fff;font-size:13px;font-weight:700}}
</style></head><body>
<div class="rail">
  <div class="s" style="background:#5865F2"></div><div class="sep"></div>
  <div class="s sel" style="background:url({icon}) center/cover"></div>
  <div class="s"></div><div class="s"></div><div class="s"></div>
</div>
<div class="side"><div class="banner"><div class="nm">{esc(layout.BRAND['name'])} ⌄</div></div>
<div class="list">{sidebar()}</div></div>
<div class="main">
  <div class="top"><span style="color:#80848E">#</span> 🔥・top-finds <span class="t">The best finds of the day, hand-picked by our Finders. Vote W or L.</span></div>
  <div class="msgs">
    <div class="msg"><div class="av"></div><div>
      <div class="who">SCOUT <span class="app">APP</span> <span class="time">Today at 09:00</span></div>
      <img src="{header}" style="width:560px;border-radius:6px;margin-top:6px;display:block">
      <div class="embed"><h3 class="plain">🔥 How finds work</h3>
        <p>Every post here is hand-picked by a <span style="color:{ROLE_COLOURS['finder']}">@🏷️ Finder</span>. Each find shows the <b>price</b>, <b>store</b>, <b>sizing notes</b> and a <b>link</b>.</p></div>
    </div></div>
    <div class="msg"><div class="av"></div><div>
      <div class="who">SCOUT <span class="app">APP</span> <span class="time">Today at 14:32</span></div>
      <div style="font-size:15px;margin-top:2px"><span style="background:rgba(88,101,242,.3);color:#C9CDFB;padding:0 2px;border-radius:3px">@🔥 New Finds Ping</span></div>
      <div class="embed"><h3>Heavyweight Boxy Tee — Washed Black</h3>
        <p>300gsm cotton, boxy cut, the wash looks way more expensive than it is. Restocked in every size.</p>
        <div class="fields"><div><b>💰 Price</b><span>$24 (was $48)</span></div><div><b>🏬 Store</b><span>example-store.com</span></div><div><b>📏 Sizing</b><span>Fits big — size down</span></div></div>
        <div class="foot"><i></i>Found by stylehunter · FINDERS CLUB · vote W / L below · Today at 14:32</div>
      </div>
      <div class="btn">🔗 Open link ↗</div>
      <div class="reacts"><div class="react on"><img src="{em_w}">128</div><div class="react"><img src="{em_l}">9</div></div>
      <div class="thread"><b>💬 Heavyweight Boxy Tee — Washed Black</b> · 14 messages › <span style="color:#DBDEE1">lena.k: copped the grey one too, quality is insane</span></div>
    </div></div>
  </div>
  <div class="input">You do not have permission to send messages in this channel.</div>
</div>
<div class="mem">{members()}</div>
</body></html>"""


def main():
    out_html = HERE / ".preview.html"
    out_html.write_text(build_html(), encoding="utf-8")
    js = (
        "const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();"
        "const p=await b.newPage({viewport:{width:1600,height:1000},deviceScaleFactor:1});"
        f"await p.goto('file://{out_html}');await p.evaluate(()=>document.fonts.ready);"
        f"await p.screenshot({{path:'{BRANDING / 'preview.png'}'}});await b.close();}})();"
    )
    subprocess.run(["node", "-e", js], check=True)
    out_html.unlink()
    print("wrote", BRANDING / "preview.png")


if __name__ == "__main__":
    main()
