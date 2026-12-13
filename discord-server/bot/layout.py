"""Server blueprint: every role, category and channel of the server.

Everything here is plain data. `setup_server.py` turns it into a real Discord server and
`bot.py plan` prints it. Change names, colours or channels here and run setup again:
existing items are matched by their key (saved in state.json) or by name, so a second run
updates the server instead of duplicating it.
"""

BRAND = {
    "name": "FINDERS CLUB",
    "short": "Finders Club",
    "tagline": "Fashion finds · steals · fits",
    "description": (
        "The daily fashion finds community. Hand-picked steals, budget gems, luxury picks, "
        "restock alerts and fit checks — curated by our Finders, voted on by you."
    ),
    "color": 0xD7FF3A,      # acid lime, used for embeds
    "color_dark": 0x0A0A0B,
    "bot_name": "SCOUT",
}

# ---------------------------------------------------------------------------
# Roles — listed TOP to BOTTOM, exactly as they appear in the member list.
# perms: admin | mod | support | member | none
# ---------------------------------------------------------------------------
ROLES = [
    # key            name                        colour     hoist  mention  perms
    ("owner",        "👑 Owner",                 0xD7FF3A,  True,  False,   "admin"),
    ("admin",        "🛡️ Admin",                 0xFF4D5E,  True,  False,   "admin"),
    ("mod",          "⚔️ Moderator",             0x5B8CFF,  True,  True,    "mod"),
    ("support",      "🎧 Support",               0x4DD4AC,  True,  True,    "support"),
    ("head_finder",  "🔎 Head Finder",           0xFFB547,  True,  False,   "member"),
    ("finder",       "🏷️ Finder",                0xFFD98A,  True,  False,   "member"),
    ("partner",      "🤝 Partner",               0xB98CFF,  True,  False,   "member"),
    ("vip",          "💎 VIP",                   0xE6C068,  True,  False,   "member"),
    ("bots",         "🤖 Bots",                  0x7A7A85,  True,  False,   "none"),
    ("member",       "Member",                   0xC9C4BA,  False, False,   "member"),

    ("sep_pings",    "────── PINGS ──────",      0x000000,  False, False,   "none"),
    ("ping_news",    "🔔 Announcements Ping",    0x000000,  False, False,   "none"),
    ("ping_finds",   "🔥 New Finds Ping",        0x000000,  False, False,   "none"),
    ("ping_restock", "⚡ Restock Ping",          0x000000,  False, False,   "none"),
    ("ping_sales",   "🏷️ Sales & Codes Ping",    0x000000,  False, False,   "none"),
    ("ping_give",    "🎉 Giveaway Ping",         0x000000,  False, False,   "none"),
    ("ping_drops",   "🗓️ Drop Calendar Ping",    0x000000,  False, False,   "none"),

    ("sep_region",   "────── REGION ──────",     0x000000,  False, False,   "none"),
    ("reg_eu",       "🇪🇺 Europe",                0x000000,  False, False,   "none"),
    ("reg_uk",       "🇬🇧 United Kingdom",        0x000000,  False, False,   "none"),
    ("reg_na",       "🇺🇸 North America",         0x000000,  False, False,   "none"),
    ("reg_latam",    "🌎 Latin America",          0x000000,  False, False,   "none"),
    ("reg_asia",     "🌏 Asia",                   0x000000,  False, False,   "none"),
    ("reg_mea",      "🌍 Africa & Middle East",   0x000000,  False, False,   "none"),
    ("reg_oce",      "🦘 Oceania",                0x000000,  False, False,   "none"),

    ("sep_style",    "────── STYLE ──────",      0x000000,  False, False,   "none"),
    ("st_street",    "🧢 Streetwear",             0x000000,  False, False,   "none"),
    ("st_lux",       "🕶️ Luxury",                 0x000000,  False, False,   "none"),
    ("st_oldmoney",  "💼 Old Money",              0x000000,  False, False,   "none"),
    ("st_minimal",   "🖤 Minimalist",             0x000000,  False, False,   "none"),
    ("st_vintage",   "📼 Vintage",                0x000000,  False, False,   "none"),
    ("st_y2k",       "💿 Y2K",                    0x000000,  False, False,   "none"),
    ("st_tech",      "🧥 Techwear",               0x000000,  False, False,   "none"),
    ("st_gorp",      "🌲 Gorpcore",               0x000000,  False, False,   "none"),
    ("st_sneaker",   "👟 Sneakerhead",            0x000000,  False, False,   "none"),
]

STAFF = ["owner", "admin", "mod", "support"]
FINDERS = ["head_finder", "finder"]

# Self-role menus in #roles: (custom_id, placeholder, min, max, [(role_key, description)])
SELF_ROLE_MENUS = [
    ("fc:roles:pings", "🔔 Notifications — what should we ping you for?", 0, 6, [
        ("ping_news", "Server news and important updates"),
        ("ping_finds", "Every new top find"),
        ("ping_restock", "Popular items back in stock"),
        ("ping_sales", "Sales, discount codes and price drops"),
        ("ping_give", "New giveaways"),
        ("ping_drops", "Release dates from the drop calendar"),
    ]),
    ("fc:roles:region", "🌍 Region — where do you shop from?", 0, 1, [
        ("reg_eu", "EU shipping, prices in €"),
        ("reg_uk", "UK shipping, prices in £"),
        ("reg_na", "US & Canada"),
        ("reg_latam", "Mexico, Brazil and the rest of LATAM"),
        ("reg_asia", "East, South and South-East Asia"),
        ("reg_mea", "Africa and the Middle East"),
        ("reg_oce", "Australia and New Zealand"),
    ]),
    ("fc:roles:style", "🧥 Style — pick everything that fits you", 0, 9, [
        ("st_street", "Hoodies, graphics, caps"),
        ("st_lux", "Designer and high fashion"),
        ("st_oldmoney", "Quiet luxury, knits, loafers"),
        ("st_minimal", "Clean basics, neutral colours"),
        ("st_vintage", "Thrifted and archive pieces"),
        ("st_y2k", "Early 2000s energy"),
        ("st_tech", "Functional, black, technical"),
        ("st_gorp", "Outdoor and trail gear"),
        ("st_sneaker", "Sneakers first, outfit second"),
    ]),
]

# ---------------------------------------------------------------------------
# Channels
#   access presets (see setup_server.overwrites_for):
#     public_ro   everyone (incl. unverified) can read, only staff can write
#     verify      only unverified members can see it
#     members_ro  verified members read + react, staff writes
#     members     verified members read + write
#     finds       members read/react/discuss in threads, Finders + staff post
#     vip         VIP, Boosters, Partners and staff read + write
#     vip_finds   VIP, Boosters and staff read, Finders + staff post
#     finder_hub  Finders + staff only
#     staff       staff only
#     staff_ro    staff read, only the bot writes
#     voice       verified members can join
#   type: text | news | forum | voice
#   panel: which bot message is posted there by setup (see content.PANELS)
# ---------------------------------------------------------------------------
CATEGORIES = [
    {"key": "cat_start", "name": "✦ START HERE", "access": "public_ro", "channels": [
        {"key": "welcome", "name": "👋・welcome", "type": "text", "access": "public_ro", "panel": "welcome",
         "topic": "Welcome to FINDERS CLUB. New members are greeted here."},
        {"key": "rules", "name": "📜・rules", "type": "text", "access": "public_ro", "panel": "rules",
         "topic": "Read the rules before you post. Breaking them = warning, timeout or ban."},
        {"key": "verify", "name": "✅・verify", "type": "text", "access": "verify", "panel": "verify",
         "topic": "Click the button to unlock the server."},
        {"key": "announcements", "name": "📢・announcements", "type": "news", "access": "public_ro",
         "panel": "announcements", "topic": "Official news. Follow this channel to get updates in your own server."},
        {"key": "roles", "name": "🎭・roles", "type": "text", "access": "members_ro", "panel": "roles",
         "topic": "Pick your pings, region and style."},
        {"key": "faq", "name": "❓・faq", "type": "text", "access": "members_ro", "panel": "faq",
         "topic": "Quick answers to the most common questions."},
    ]},
    {"key": "cat_club", "name": "✦ THE CLUB", "access": "members_ro", "channels": [
        {"key": "giveaways", "name": "🎉・giveaways", "type": "text", "access": "members_ro", "panel": "giveaways",
         "topic": "Free drip. Enter with the reaction or button on each giveaway."},
        {"key": "drop_calendar", "name": "🗓️・drop-calendar", "type": "text", "access": "members_ro",
         "panel": "drop_calendar", "topic": "Upcoming releases and restocks worth setting an alarm for."},
        {"key": "partners", "name": "🤝・partners", "type": "text", "access": "members_ro", "panel": "partners",
         "topic": "Brands and communities we work with."},
        {"key": "boosts", "name": "🚀・boosts", "type": "text", "access": "members_ro",
         "topic": "Thank you to everyone who boosts the club 💎"},
    ]},
    {"key": "cat_daily", "name": "✦ DAILY FINDS", "access": "finds", "channels": [
        {"key": "top_finds", "name": "🔥・top-finds", "type": "text", "access": "finds", "panel": "finds",
         "topic": "The best finds of the day, hand-picked by our Finders. Vote W or L."},
        {"key": "budget_finds", "name": "💸・budget-finds", "type": "text", "access": "finds",
         "topic": "Great pieces under $50."},
        {"key": "luxury_finds", "name": "💎・luxury-finds", "type": "text", "access": "finds",
         "topic": "Designer pieces, archive grails and the best luxury deals."},
        {"key": "sales", "name": "🏷️・sales-and-codes", "type": "text", "access": "finds",
         "topic": "Live sales, discount codes and price drops."},
        {"key": "restocks", "name": "⚡・restocks", "type": "text", "access": "finds",
         "topic": "Sold-out favourites that are back in stock."},
    ]},
    {"key": "cat_category", "name": "✦ FINDS BY CATEGORY", "access": "finds", "channels": [
        {"key": "sneakers", "name": "👟・sneakers", "type": "text", "access": "finds", "topic": "Sneakers and shoes."},
        {"key": "tops", "name": "👕・tees-and-tops", "type": "text", "access": "finds",
         "topic": "T-shirts, shirts, polos and longsleeves."},
        {"key": "hoodies", "name": "🧶・hoodies-and-knits", "type": "text", "access": "finds",
         "topic": "Hoodies, sweatshirts, cardigans and knitwear."},
        {"key": "outerwear", "name": "🧥・jackets-and-coats", "type": "text", "access": "finds",
         "topic": "Jackets, puffers, coats and vests."},
        {"key": "bottoms", "name": "👖・pants-and-shorts", "type": "text", "access": "finds",
         "topic": "Jeans, cargos, trousers and shorts."},
        {"key": "bags", "name": "👜・bags", "type": "text", "access": "finds", "topic": "Bags, backpacks and wallets."},
        {"key": "accessories", "name": "🧢・accessories", "type": "text", "access": "finds",
         "topic": "Caps, beanies, belts, scarves and sunglasses."},
        {"key": "jewelry", "name": "💍・jewelry-and-watches", "type": "text", "access": "finds",
         "topic": "Chains, rings, bracelets and watches."},
        {"key": "womenswear", "name": "👗・womenswear", "type": "text", "access": "finds",
         "topic": "Dresses, skirts, tops and everything womenswear."},
    ]},
    {"key": "cat_community", "name": "✦ COMMUNITY", "access": "members", "channels": [
        {"key": "general", "name": "💬・general", "type": "text", "access": "members", "slowmode": 2,
         "topic": "Talk fashion, fits and everything else. English only, keep it friendly."},
        {"key": "fit_check", "name": "📸・fit-check", "type": "text", "access": "members", "slowmode": 30,
         "topic": "Post your fit (photo required). Rate others with W / L. Be honest, not rude."},
        {"key": "hauls", "name": "🛍️・hauls", "type": "text", "access": "members", "slowmode": 30,
         "topic": "Show what you copped. Include prices and where you got it."},
        {"key": "suggestions", "name": "💡・suggestions", "type": "text", "access": "members", "slowmode": 60,
         "topic": "Ideas for the club? Post them here — one suggestion per message."},
        {"key": "bot_commands", "name": "🤖・bot-commands", "type": "text", "access": "members",
         "topic": "Use bot commands here."},
        # Forums need Community to be enabled; setup creates them after it switches Community on.
        {"key": "w2c", "name": "🔎・where-to-cop", "type": "forum", "access": "members",
         "topic": "Looking for something? Make a post with a photo and as many details as you can. "
                  "Mark your post ✅ Found once someone helped you.",
         "tags": [("Sneakers", "👟"), ("Tops", "👕"), ("Bottoms", "👖"), ("Outerwear", "🧥"),
                  ("Bags", "👜"), ("Accessories", "🧢"), ("Jewelry", "💍"), ("Found", "✅")]},
        {"key": "reviews", "name": "⭐・store-reviews", "type": "forum", "access": "members",
         "topic": "Reviews of stores and items: quality, sizing, shipping time. One post per store or item.",
         "tags": [("Positive", "👍"), ("Negative", "👎"), ("Shipping", "📦"), ("Sizing", "📏"),
                  ("Quality", "🧵")]},
    ]},
    {"key": "cat_vip", "name": "✦ VIP LOUNGE", "access": "vip", "channels": [
        {"key": "vip_chat", "name": "💎・vip-chat", "type": "text", "access": "vip", "panel": "vip",
         "topic": "For VIPs, Boosters and Partners. Thank you for supporting the club."},
        {"key": "early_finds", "name": "⏰・early-finds", "type": "text", "access": "vip_finds",
         "topic": "Finds drop here 24h before everyone else."},
    ]},
    {"key": "cat_voice", "name": "✦ VOICE", "access": "voice", "channels": [
        {"key": "vc_lounge", "name": "🔊 Lounge", "type": "voice", "access": "voice"},
        {"key": "vc_shop", "name": "🛒 Shop Together", "type": "voice", "access": "voice"},
        {"key": "vc_fit", "name": "📸 Fit Review", "type": "voice", "access": "voice", "limit": 10},
        {"key": "vc_afk", "name": "💤 AFK", "type": "voice", "access": "voice"},
    ]},
    {"key": "cat_support", "name": "✦ SUPPORT", "access": "members_ro", "channels": [
        {"key": "open_ticket", "name": "🎫・open-a-ticket", "type": "text", "access": "members_ro", "panel": "tickets",
         "topic": "Need help, want to report someone or apply as a Finder? Open a private ticket."},
    ]},
    {"key": "cat_tickets", "name": "✦ TICKETS", "access": "staff", "channels": []},
    {"key": "cat_staff", "name": "✦ STAFF", "access": "staff", "channels": [
        {"key": "staff_chat", "name": "🛡️・staff-chat", "type": "text", "access": "staff",
         "topic": "Staff only. Coordinate moderation here."},
        {"key": "finder_hub", "name": "🏷️・finder-hub", "type": "text", "access": "finder_hub",
         "topic": "Finders + staff: plan posts, avoid duplicates, share sources."},
        {"key": "mod_log", "name": "📋・mod-log", "type": "text", "access": "staff_ro",
         "topic": "Automatic log: joins, leaves, tickets."},
        {"key": "discord_updates", "name": "📮・discord-updates", "type": "text", "access": "staff_ro",
         "topic": "Discord sends Community updates for admins here."},
        {"key": "vc_staff", "name": "🔒 Staff Voice", "type": "voice", "access": "staff"},
    ]},
]

# Channels where /find can post (key -> label shown in the command)
FIND_CHANNELS = [
    ("top_finds", "🔥 Top finds"), ("budget_finds", "💸 Budget finds"), ("luxury_finds", "💎 Luxury finds"),
    ("sales", "🏷️ Sales & codes"), ("restocks", "⚡ Restocks"), ("early_finds", "⏰ Early finds (VIP)"),
    ("sneakers", "👟 Sneakers"), ("tops", "👕 Tees & tops"), ("hoodies", "🧶 Hoodies & knits"),
    ("outerwear", "🧥 Jackets & coats"), ("bottoms", "👖 Pants & shorts"), ("bags", "👜 Bags"),
    ("accessories", "🧢 Accessories"), ("jewelry", "💍 Jewelry & watches"), ("womenswear", "👗 Womenswear"),
]

# Ping role used by /find for a channel (others fall back to ping_finds)
FIND_PING = {"restocks": "ping_restock", "sales": "ping_sales"}

# Ticket reasons shown in the #open-a-ticket menu: (value, label, emoji, description)
TICKET_REASONS = [
    ("help", "General help", "❓", "Questions about the server or a find"),
    ("report", "Report a member", "🚨", "Scams, harassment or rule breaks"),
    ("finder", "Apply as a Finder", "🏷️", "Want to post finds for the club?"),
    ("partner", "Partnership", "🤝", "Brands, stores and other communities"),
    ("other", "Something else", "💬", "Anything that doesn't fit above"),
]

# Server emojis uploaded from branding/emojis (file name without .png)
EMOJIS = ["fc_w", "fc_l", "fc_steal", "fc_new", "fc_restock", "fc_hanger", "fc_tag", "fc_check", "fc_cross",
          "fc_sparkle"]

# Welcome screen (shown to new members in Community servers): (channel key, description, emoji)
WELCOME_SCREEN = [
    ("rules", "Read the rules first", "📜"),
    ("roles", "Pick your pings, region and style", "🎭"),
    ("top_finds", "Today's best finds", "🔥"),
    ("fit_check", "Show off your fit", "📸"),
    ("w2c", "Ask where to cop anything", "🔎"),
]


def all_channels():
    for cat in CATEGORIES:
        for ch in cat["channels"]:
            yield cat, ch


def role_name(key: str) -> str:
    for k, name, *_ in ROLES:
        if k == key:
            return name
    raise KeyError(key)
