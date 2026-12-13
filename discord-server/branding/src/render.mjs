// FINDERS CLUB — brand asset renderer
// Renders every server graphic (icon, banner, splash, headers, emojis, ...) from HTML/SVG
// with headless Chromium, so the whole kit can be re-generated after a rename or colour change.
//
//   node render.mjs            -> renders everything into ../
//   node render.mjs icon       -> renders only assets whose name contains "icon"

import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

// Playwright is loaded via require() so a globally installed copy (NODE_PATH) is found too
const { chromium } = createRequire(import.meta.url)('playwright');

const HERE = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.resolve(HERE, '..');

// ---------------------------------------------------------------------------
// Brand settings — change these to re-brand the whole kit
// ---------------------------------------------------------------------------
const BRAND = {
  word1: 'FINDERS',          // big condensed word
  word2: 'club',             // italic serif word
  mono: 'FC',                // monogram used on the icon tag
  botName: 'SCOUT',
  est: 'EST. 2026',
  tagline: 'Fashion finds · steals · fits',
};
const C = {
  ink: '#0A0A0B',
  coal: '#151517',
  line: '#26262A',
  cream: '#F2EDE4',
  lime: '#D7FF3A',
  grey: '#8A8A90',
  red: '#FF4D5E',
};

// ---------------------------------------------------------------------------
// Shared CSS / SVG helpers
// ---------------------------------------------------------------------------
const font = (file) => fs.readFileSync(path.join(HERE, 'fonts', file)).toString('base64');
const FONT_CSS = `
@font-face{font-family:Anton;src:url(data:font/ttf;base64,${font('Anton-Regular.ttf')})}
@font-face{font-family:'Instrument Serif';font-style:italic;src:url(data:font/ttf;base64,${font('InstrumentSerif-Italic.ttf')})}
@font-face{font-family:'Instrument Serif';font-style:normal;src:url(data:font/ttf;base64,${font('InstrumentSerif-Regular.ttf')})}
@font-face{font-family:'Space Grotesk';font-weight:400;src:url(data:font/ttf;base64,${font('SpaceGrotesk-Regular.ttf')})}
@font-face{font-family:'Space Grotesk';font-weight:500;src:url(data:font/ttf;base64,${font('SpaceGrotesk-Medium.ttf')})}
@font-face{font-family:'Space Grotesk';font-weight:700;src:url(data:font/ttf;base64,${font('SpaceGrotesk-Bold.ttf')})}
`;

const NOISE = `url("data:image/svg+xml;utf8,${encodeURIComponent(
  `<svg xmlns='http://www.w3.org/2000/svg' width='260' height='260'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='.9' numOctaves='3' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 1 0 0 0 0 1 0 0 0 0 1 0 0 0 .55 0'/></filter><rect width='100%' height='100%' filter='url(#n)'/></svg>`
)}")`;

const BASE_CSS = `
${FONT_CSS}
*{margin:0;padding:0;box-sizing:border-box}
html,body{background:transparent}
.stage{position:relative;overflow:hidden;color:${C.cream};font-family:'Space Grotesk',sans-serif}
.grain::after{content:'';position:absolute;inset:0;background-image:${NOISE};opacity:.09;mix-blend-mode:screen;pointer-events:none;z-index:50}
.anton{font-family:Anton,sans-serif;text-transform:uppercase;line-height:.86;letter-spacing:.005em}
.serif{font-family:'Instrument Serif',serif;font-style:italic;line-height:.9;paint-order:stroke fill;-webkit-text-stroke:10px var(--cut,${C.ink})}
.label{font-family:'Space Grotesk';font-weight:500;text-transform:uppercase;letter-spacing:.22em}
.abs{position:absolute}
`;

// Price-tag shape (point on the left, hole, dashed stitch inside)
function tagSVG({ w, h, fill = C.lime, ink = C.ink, hole = C.ink, text = '', textSize = h * 0.5,
  textFont = 'Anton', textStyle = 'normal', stitch = true, textDx = 0, textColor = null, letter = '0' }) {
  const p = h * 0.42, r = h * 0.12;
  const pathFor = (x, y, W, H, P, R) =>
    `M ${x + P},${y} L ${x + W - R},${y} Q ${x + W},${y} ${x + W},${y + R} L ${x + W},${y + H - R} Q ${x + W},${y + H} ${x + W - R},${y + H} L ${x + P},${y + H} L ${x},${y + H / 2} Z`;
  const ins = h * 0.075;
  const hx = p * 0.78, hr = h * 0.075;
  const cut = hole === 'transparent';
  const mid = 'm' + Math.random().toString(36).slice(2, 8);
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" style="overflow:visible">
    ${cut ? `<mask id="${mid}"><rect width="${w}" height="${h}" fill="#fff"/><circle cx="${hx}" cy="${h / 2}" r="${hr}" fill="#000"/></mask>` : ''}
    <path d="${pathFor(0, 0, w, h, p, r)}" fill="${fill}" ${cut ? `mask="url(#${mid})"` : ''}/>
    ${stitch ? `<path d="${pathFor(ins * 1.6, ins, w - ins * 2.6, h - ins * 2, p - ins * 0.8, r * 0.6)}" fill="none" stroke="${ink}" stroke-width="${Math.max(2, h * 0.018)}" stroke-dasharray="${h * 0.05} ${h * 0.035}" opacity=".85"/>` : ''}
    ${cut ? '' : `<circle cx="${hx}" cy="${h / 2}" r="${hr}" fill="${hole}"/>`}
    ${text ? `<text x="${(p + w) / 2 + textDx}" y="${h / 2}" text-anchor="middle" dominant-baseline="central" font-family="${textFont}" font-style="${textStyle}" font-size="${textSize}" fill="${textColor || ink}" letter-spacing="${letter}">${text}</text>` : ''}
  </svg>`;
}

// Deterministic barcode
function barcode(w, h, color = C.cream, seed = 7) {
  let x = 0, s = seed, bars = '';
  const rnd = () => ((s = (s * 9301 + 49297) % 233280) / 233280);
  while (x < w) {
    const bw = 1 + Math.floor(rnd() * 4) * (w / 160);
    if (rnd() > 0.35) bars += `<rect x="${x}" y="0" width="${bw}" height="${h}" fill="${color}"/>`;
    x += bw + (w / 160) * (1 + Math.floor(rnd() * 2));
  }
  return `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${bars}</svg>`;
}

// Hanger icon
function hangerSVG(size, color = C.ink, stroke = 0.075) {
  const sw = size * stroke;
  return `<svg width="${size}" height="${size}" viewBox="0 0 100 100" fill="none" stroke="${color}" stroke-linecap="round" stroke-linejoin="round" stroke-width="${(sw / size) * 100}">
    <path d="M42 24 a8 8 0 1 1 11 7.4 c-2.6 1.1 -3 2.6 -3 5.1 v3.5"/>
    <path d="M50 40 L13 66 a4.5 4.5 0 0 0 2.6 8.2 h68.8 a4.5 4.5 0 0 0 2.6 -8.2 Z"/>
  </svg>`;
}

const stitchLine = (color = C.lime, w = 3, dash = '14 10') =>
  `<svg width="100%" height="${w * 2}" preserveAspectRatio="none"><line x1="0" y1="${w}" x2="100%" y2="${w}" stroke="${color}" stroke-width="${w}" stroke-dasharray="${dash}"/></svg>`;

const sparkle = (size, color = C.lime) =>
  `<svg width="${size}" height="${size}" viewBox="0 0 100 100"><path d="M50 0 C54 38 62 46 100 50 C62 54 54 62 50 100 C46 62 38 54 0 50 C38 46 46 38 50 0Z" fill="${color}"/></svg>`;

function page(w, h, body, extraCSS = '', bg = C.ink, grain = true) {
  return `<!doctype html><html><head><meta charset="utf-8"><style>${BASE_CSS}${extraCSS}
  .stage{width:${w}px;height:${h}px;background:${bg}}</style></head>
  <body><div class="stage ${grain ? 'grain' : ''}" id="stage">${body}</div></body></html>`;
}

// ---------------------------------------------------------------------------
// Assets
// ---------------------------------------------------------------------------
const assets = [];
const add = (file, w, h, html, opts = {}) => assets.push({ file, w, h, html, ...opts });

// 1) SERVER ICON — lime price tag with monogram on ink (centre-safe for Discord's circle crop)
add('server_icon.png', 1024, 1024, page(1024, 1024, `
  <div class="abs" style="inset:0;background:radial-gradient(circle at 50% 42%, #232327 0%, ${C.ink} 62%)"></div>
  <div class="abs" style="inset:70px;border-radius:50%;border:3px dashed rgba(242,237,228,.16)"></div>
  <div class="abs" style="left:182px;top:330px;transform:rotate(-14deg);transform-origin:50% 50%;filter:drop-shadow(0 30px 40px rgba(0,0,0,.55))">
    ${tagSVG({ w: 680, h: 380, text: BRAND.mono, textSize: 290, textDx: 18, letter: '6' })}
  </div>
  <svg class="abs" style="left:0;top:0" width="1024" height="1024" viewBox="0 0 1024 1024">
    <path d="M313 572 C 262 560, 200 520, 196 440 S 240 300, 318 262" stroke="${C.cream}" stroke-width="11" fill="none" stroke-linecap="round"/>
    <circle cx="313" cy="572" r="9" fill="${C.cream}"/>
  </svg>
  <div class="abs" style="right:205px;top:225px">${sparkle(92, C.lime)}</div>
  <div class="abs" style="left:240px;bottom:210px">${sparkle(46, C.cream)}</div>
`));

// 2) BOT AVATAR — inverted: hanger on lime
add('bot_avatar.png', 1024, 1024, page(1024, 1024, `
  <div class="abs" style="inset:0;background:radial-gradient(circle at 50% 35%, #E6FF7A 0%, ${C.lime} 55%, #B9E21A 100%)"></div>
  <div class="abs" style="inset:70px;border-radius:50%;border:4px dashed rgba(10,10,11,.28)"></div>
  <div class="abs" style="left:152px;top:190px">${hangerSVG(720, C.ink, 0.085)}</div>
  <div class="abs" style="right:200px;top:220px">${sparkle(96, C.ink)}</div>
  <div class="abs" style="left:230px;top:300px">${sparkle(44, C.ink)}</div>
`, '', C.lime));

// 3) SERVER BANNER — 960x540, shown small above the channel list, so keep it bold
add('server_banner.png', 960, 540, page(960, 540, `
  <div class="abs" style="inset:0;background:radial-gradient(120% 90% at 85% 10%, #1E1E22 0%, ${C.ink} 60%)"></div>
  <div class="abs label" style="left:56px;top:46px;font-size:20px;color:${C.grey}">${BRAND.est}</div>
  <div class="abs label" style="right:56px;top:46px;font-size:20px;color:${C.grey}">No. 001</div>
  <div class="abs anton" style="left:46px;top:110px;font-size:258px;color:${C.cream}">${BRAND.word1}</div>
  <div class="abs serif" style="right:70px;top:282px;font-size:250px;color:${C.lime}">${BRAND.word2}</div>
  <div class="abs" style="left:60px;top:400px;transform:rotate(-6deg)">
    ${tagSVG({ w: 300, h: 92, text: 'DAILY FINDS', textSize: 42, textDx: 6, letter: '2' })}
  </div>
  <div class="abs" style="left:56px;right:56px;bottom:34px">${stitchLine(C.lime, 3, '16 11')}</div>
`));

// 4) INVITE SPLASH — 1920x1080, centre is covered by the invite card, so the edges carry the design
const splashTags = [
  ['STEAL', 120, 140, -12, 330, 110], ['-70%', 1480, 120, 9, 300, 110], ['FIT CHECK', 150, 820, 7, 420, 110],
  ['RESTOCK', 1440, 840, -8, 380, 110], ['NEW IN', 70, 480, -4, 300, 100], ['W', 1690, 470, 12, 200, 100],
];
add('invite_splash.png', 1920, 1080, page(1920, 1080, `
  <div class="abs" style="inset:0;background:radial-gradient(60% 70% at 50% 50%, #1C1C20 0%, ${C.ink} 70%)"></div>
  ${Array.from({ length: 7 }, (_, i) => `<div class="abs anton" style="left:${(i % 2) * -260 - 60}px;top:${i * 165 - 70}px;font-size:200px;white-space:nowrap;color:transparent;-webkit-text-stroke:2px rgba(242,237,228,${i % 2 ? 0.07 : 0.11})">${BRAND.word1} ${BRAND.word2.toUpperCase()} ✦ ${BRAND.word1} ${BRAND.word2.toUpperCase()} ✦ ${BRAND.word1}</div>`).join('')}
  <div class="abs" style="left:50%;top:50%;width:900px;height:900px;margin:-450px 0 0 -450px;border-radius:50%;background:radial-gradient(circle, rgba(215,255,58,.16) 0%, rgba(215,255,58,0) 65%)"></div>
  ${splashTags.map(([t, x, y, r, w, h]) => `<div class="abs" style="left:${x}px;top:${y}px;transform:rotate(${r}deg);filter:drop-shadow(0 18px 24px rgba(0,0,0,.6))">${tagSVG({ w, h, text: t, textSize: h * 0.5, textDx: 8, letter: '2' })}</div>`).join('')}
  <div class="abs label" style="left:70px;top:50px;font-size:22px;color:${C.grey}">${BRAND.word1} ${BRAND.word2.toUpperCase()} — ${BRAND.est}</div>
  <div class="abs label" style="right:70px;bottom:50px;font-size:22px;color:${C.grey}">${BRAND.tagline}</div>
  <div class="abs" style="left:70px;bottom:40px">${barcode(260, 46, 'rgba(242,237,228,.5)', 3)}</div>
  <div class="abs" style="left:70px;right:70px;top:100px;opacity:.6">${stitchLine(C.lime, 3, '18 12')}</div>
  <div class="abs" style="left:70px;right:70px;bottom:110px;opacity:.6">${stitchLine(C.lime, 3, '18 12')}</div>
`));

// 5) BOT PROFILE BANNER — 1200x480 (Discord shows ~600x240)
add('bot_banner.png', 1200, 480, page(1200, 480, `
  <div class="abs anton" style="left:70px;top:70px;font-size:300px;color:${C.ink}">${BRAND.botName}</div>
  <div class="abs serif" style="left:330px;top:300px;font-size:96px;color:${C.ink};white-space:nowrap;--cut:${C.lime}">your finds assistant</div>
  <div class="abs" style="right:70px;top:46px">${hangerSVG(200, C.ink, 0.09)}</div>
  <div class="abs label" style="left:76px;top:36px;font-size:20px;color:rgba(10,10,11,.6)">${BRAND.word1} ${BRAND.word2.toUpperCase()} — Official bot</div>
  <div class="abs" style="left:70px;right:70px;bottom:36px">${stitchLine(C.ink, 3, '16 11')}</div>
`, '', C.lime));

// 6) CHANNEL HEADERS — 1600x400 images posted above the bot's embeds
const headers = [
  ['welcome', 'WELCOME', 'to the club', '01', 'Start here'],
  ['rules', 'RULES', 'keep it clean', '02', 'Read before posting'],
  ['verify', 'VERIFY', "you're almost in", '03', 'One click access'],
  ['roles', 'ROLES', 'pick your style', '04', 'Customise your profile'],
  ['announcements', 'NEWS', 'stay in the loop', '05', 'Official updates'],
  ['finds', 'FINDS', 'fresh every day', '06', 'Hand-picked by our finders'],
  ['giveaways', 'GIVEAWAYS', 'free drip', '07', 'Win the fit'],
  ['support', 'SUPPORT', 'we got you', '08', 'Private help desk'],
  ['faq', 'FAQ', 'quick answers', '09', 'Read this first'],
  ['partners', 'PARTNERS', 'the network', '10', 'Brands & communities'],
  ['vip', 'VIP', 'members only', '11', 'Boosters & VIPs'],
];
for (const [key, big, small, no, sub] of headers) {
  add(`headers/header_${key}.png`, 1600, 400, page(1600, 400, `
    <div class="abs" style="inset:0;background:radial-gradient(90% 140% at 100% 0%, #1F1F23 0%, ${C.ink} 55%)"></div>
    <div class="abs label" style="left:70px;top:44px;font-size:20px;color:${C.grey}">No. ${no} — ${sub}</div>
    <div class="abs label" style="right:70px;top:44px;font-size:20px;color:${C.grey}">${BRAND.word1} ${BRAND.word2.toUpperCase()}</div>
    <div class="abs anton" id="big" style="left:62px;top:96px;font-size:230px;color:${C.cream}">${big}</div>
    <div class="abs serif" id="small" style="top:196px;font-size:150px;color:${C.lime};white-space:nowrap">${small}</div>
    <div class="abs" style="right:70px;top:118px;transform:rotate(8deg)">${tagSVG({ w: 210, h: 84, text: 'No. ' + no, textSize: 38, textDx: 4, letter: '1' })}</div>
    <div class="abs" style="right:70px;bottom:62px">${barcode(200, 34, 'rgba(242,237,228,.45)', Number(no) * 11)}</div>
    <div class="abs" style="left:70px;right:70px;bottom:30px">${stitchLine(C.lime, 3, '16 11')}</div>
  `), {
    // place the italic word so it overlaps the end of the big word
    prepare: async (pg) => pg.evaluate(() => {
      const b = document.getElementById('big').getBoundingClientRect();
      const s = document.getElementById('small');
      const maxRight = 1600 - 330;
      let left = b.right - 70;
      if (left + s.getBoundingClientRect().width > maxRight) left = Math.max(b.left + 120, maxRight - s.getBoundingClientRect().width);
      s.style.left = left + 'px';
    }),
  });
}

// 7) WELCOME CARD BACKGROUND — the bot draws avatar + name on top (see bot/welcome_card.py)
//    avatar circle: centre (250, 250), radius 150 · text area starts at x=470
add('welcome_card_bg.png', 1400, 500, page(1400, 500, `
  <div class="abs" style="inset:0;background:radial-gradient(70% 120% at 15% 50%, #222226 0%, ${C.ink} 60%)"></div>
  <div class="abs" style="left:84px;top:84px;width:332px;height:332px;border-radius:50%;border:4px dashed ${C.lime}"></div>
  <div class="abs" style="left:100px;top:100px;width:300px;height:300px;border-radius:50%;background:${C.coal}"></div>
  <div class="abs label" style="left:470px;top:70px;font-size:22px;color:${C.grey}">${BRAND.word1} ${BRAND.word2.toUpperCase()} — ${BRAND.est}</div>
  <div class="abs" style="right:70px;top:56px;transform:rotate(8deg)">${tagSVG({ w: 220, h: 84, text: 'NEW IN', textSize: 40, textDx: 4, letter: '2' })}</div>
  <div class="abs" style="right:70px;bottom:70px">${barcode(220, 36, 'rgba(242,237,228,.45)', 21)}</div>
  <div class="abs" style="left:470px;right:70px;bottom:40px">${stitchLine(C.lime, 3, '16 11')}</div>
`));

// 8) CUSTOM EMOJIS — 128x128, transparent background
const emojiCSS = `.stage{background:transparent!important}`;
const badge = (bg, inner) => `<div class="abs" style="inset:6px;border-radius:28px;background:${bg};display:flex;align-items:center;justify-content:center">${inner}</div>`;
const emojis = {
  fc_w: badge(C.lime, `<span class="anton" style="font-size:96px;color:${C.ink};line-height:1">W</span>`),
  fc_l: badge(C.red, `<span class="anton" style="font-size:96px;color:${C.cream};line-height:1">L</span>`),
  fc_steal: `<div class="abs" style="left:2px;top:30px;transform:rotate(-12deg)">${tagSVG({ w: 124, h: 64, text: 'STEAL', textSize: 30, textDx: 4, stitch: false, hole: 'transparent' })}</div>`,
  fc_new: badge(C.cream, `<span class="anton" style="font-size:58px;color:${C.ink};line-height:1">NEW</span>`),
  fc_restock: badge(C.ink, `<span class="anton" style="font-size:30px;color:${C.lime};line-height:1;text-align:center">RE<br>STOCK</span>`),
  fc_hanger: `<div class="abs" style="left:4px;top:4px">${hangerSVG(120, C.lime, 0.11)}</div>`,
  fc_tag: `<div class="abs" style="left:4px;top:32px;transform:rotate(-20deg)">${tagSVG({ w: 120, h: 62, stitch: true, hole: 'transparent' })}</div>`,
  fc_check: badge(C.lime, `<svg width="80" height="80" viewBox="0 0 24 24" fill="none" stroke="${C.ink}" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"><path d="M4.5 12.5l5 5L19.5 7"/></svg>`),
  fc_cross: badge(C.red, `<svg width="74" height="74" viewBox="0 0 24 24" fill="none" stroke="${C.cream}" stroke-width="3.4" stroke-linecap="round"><path d="M6 6l12 12M18 6L6 18"/></svg>`),
  fc_sparkle: `<div class="abs" style="left:10px;top:10px">${sparkle(108, C.lime)}</div>`,
};
for (const [name, inner] of Object.entries(emojis)) {
  add(`emojis/${name}.png`, 128, 128, page(128, 128, inner, emojiCSS, 'transparent', false), { transparent: true });
}

// ---------------------------------------------------------------------------
// Render
// ---------------------------------------------------------------------------
const filter = process.argv[2];
const browser = await chromium.launch();
const pg = await browser.newPage({ deviceScaleFactor: 1 });
for (const a of assets) {
  if (filter && !a.file.includes(filter)) continue;
  await pg.setViewportSize({ width: a.w, height: a.h });
  await pg.setContent(a.html, { waitUntil: 'load' });
  await pg.evaluate(() => document.fonts.ready);
  if (a.prepare) await a.prepare(pg);
  const out = path.join(OUT, a.file);
  fs.mkdirSync(path.dirname(out), { recursive: true });
  await pg.locator('#stage').screenshot({ path: out, omitBackground: !!a.transparent });
  console.log('rendered', a.file, `${a.w}x${a.h}`);
}
await browser.close();
