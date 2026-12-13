"""All texts the bot posts. Placeholders:
    {ch:key}    -> channel mention, e.g. {ch:rules} -> #📜・rules
    {role:key}  -> role mention
    {brand}     -> server name
Each panel = header image (branding/headers/header_<image>.png) + one or more embeds + optional view.
"""

PANELS = {
    "welcome": {
        "image": "welcome",
        "embeds": [{
            "title": "Welcome to {brand} ✦",
            "description": (
                "The daily fashion finds community. Our **Finders** dig through stores, sales and drops "
                "so you don't have to: steals, budget gems, luxury picks and restocks, posted every day.\n\n"
                "**Get started in 3 steps**\n"
                "`01` Read the rules in {ch:rules}\n"
                "`02` Unlock the server in {ch:verify}\n"
                "`03` Pick your pings, region and style in {ch:roles}"
            ),
            "fields": [
                ("🔥 Finds", "{ch:top_finds}\n{ch:budget_finds}\n{ch:luxury_finds}", True),
                ("💬 Community", "{ch:general}\n{ch:fit_check}\n{ch:w2c}", True),
                ("🎫 Help", "{ch:faq}\n{ch:open_ticket}", True),
            ],
            "footer": "New members are welcomed below 👇",
        }],
    },
    "rules": {
        "image": "rules",
        "embeds": [{
            "title": "📜 Club rules",
            "description": (
                "Keep it clean and everybody wins. By being here you agree to these rules and to "
                "[Discord's Terms of Service](https://discord.com/terms) and "
                "[Community Guidelines](https://discord.com/guidelines)."
            ),
            "fields": [
                ("`01` Respect everyone",
                 "No harassment, hate speech, discrimination or personal attacks. Roast the fit, never the person.", False),
                ("`02` No spam or self-promotion",
                 "No advertising, invite links, referral links or unsolicited DMs. Partnerships go through a ticket.", False),
                ("`03` No selling or trading",
                 "This is a finds community, not a marketplace. No buy/sell/trade posts and no middle-manning.", False),
                ("`04` Safe links only",
                 "Only post links to real stores and platforms. Phishing, IP grabbers or shady downloads = instant ban.", False),
                ("`05` Stay on topic",
                 "Use the right channel. Looking for an item? Ask in {ch:w2c}. Finds are posted by Finders only.", False),
                ("`06` No NSFW or illegal content",
                 "Keep everything safe for work. No gore, nudity, drugs or anything illegal.", False),
                ("`07` English only",
                 "Please use English in public channels so everyone can follow the conversation.", False),
                ("`08` No pinging staff for no reason",
                 "Need help? Open a ticket in {ch:open_ticket}. Don't DM or mass-ping staff.", False),
                ("`09` Staff have the final word",
                 "Mods may act on anything that harms the community, even if it isn't listed here.", False),
            ],
            "footer": "Warnings → timeout → ban. Serious breaks skip straight to a ban.",
        }],
    },
    "verify": {
        "image": "verify",
        "view": "verify",
        "embeds": [{
            "title": "✅ Unlock the club",
            "description": (
                "Press the button below to confirm you've read {ch:rules} and get full access to every "
                "finds channel, the community chats and giveaways.\n\n"
                "*This keeps bots and spam accounts out — thanks for helping.*"
            ),
        }],
    },
    "roles": {
        "image": "roles",
        "view": "roles",
        "embeds": [{
            "title": "🎭 Make it yours",
            "description": (
                "Use the menus below to choose your roles. You can change them any time — "
                "remove everything in a menu to clear it.\n\n"
                "**🔔 Notifications** — only get pinged for what you care about\n"
                "**🌍 Region** — see who shops from where (one choice)\n"
                "**🧥 Style** — show your taste on your profile"
            ),
        }],
    },
    "announcements": {
        "image": "announcements",
        "embeds": [{
            "title": "We're live ✦",
            "description": (
                "**{brand}** is open. Expect fresh finds every day, restock alerts, giveaways and a community "
                "that actually knows what's good.\n\n"
                "Want updates without the noise? Grab {role:ping_news} in {ch:roles}."
            ),
        }],
    },
    "faq": {
        "image": "faq",
        "embeds": [{
            "title": "❓ Frequently asked questions",
            "fields": [
                ("What is a find?",
                 "A piece our Finders think is worth your money: a great price, a sale, a restock or a "
                 "hidden gem. Every find has the price, store and a link.", False),
                ("How do I vote on finds?",
                 "React with W or L under any find. The highest-rated ones are pinned and shared in "
                 "{ch:top_finds}.", False),
                ("Can I post my own finds?",
                 "Finds channels are curated. Share what you found in {ch:general} or {ch:hauls} — "
                 "great contributors get invited to become Finders. You can also apply in {ch:open_ticket}.", False),
                ("I'm looking for a specific item",
                 "Make a post in {ch:w2c} with a photo and details. Tag it ✅ Found once you have an answer.", False),
                ("How do I get pinged for new finds?",
                 "Pick {role:ping_finds}, {role:ping_restock} or {role:ping_sales} in {ch:roles}.", False),
                ("What do Boosters and VIPs get?",
                 "Access to {ch:vip_chat}, finds 24h early in {ch:early_finds}, a hoisted role and our eternal "
                 "gratitude.", False),
                ("Someone DM'd me a 'deal'",
                 "Staff will never DM you first to sell you anything. Report it in {ch:open_ticket}.", False),
            ],
        }],
    },
    "giveaways": {
        "image": "giveaways",
        "embeds": [{
            "title": "🎉 How giveaways work",
            "description": (
                "We regularly give away pieces, gift cards and VIP access.\n\n"
                "**How to enter:** react or press the button on the giveaway post.\n"
                "**Requirements:** be verified and follow the {ch:rules}. Alt accounts are disqualified.\n"
                "**Winners** are pinged here and have **48 hours** to open a ticket in {ch:open_ticket}.\n\n"
                "Never miss one — grab {role:ping_give} in {ch:roles}."
            ),
        }],
    },
    "drop_calendar": {
        "image": "finds",
        "embeds": [{
            "title": "🗓️ Drop calendar",
            "description": (
                "Upcoming releases and restocks worth setting an alarm for. Staff post each drop in this "
                "format:\n\n"
                "**Item** — name and colourway\n"
                "**Date** — Discord timestamp, so it shows in your time zone\n"
                "**Price** — retail price\n"
                "**Where** — official store links\n\n"
                "Get a ping for every drop with {role:ping_drops} in {ch:roles}."
            ),
        }],
    },
    "partners": {
        "image": "partners",
        "embeds": [{
            "title": "🤝 Partners",
            "description": (
                "Brands, stores and communities we work with. Every partner is checked by staff.\n\n"
                "**Want to partner?**\n"
                "• Fashion-related brand, store or community\n"
                "• Active, safe and following Discord's guidelines\n"
                "• Open a **Partnership** ticket in {ch:open_ticket}"
            ),
        }],
    },
    "finds": {
        "image": "finds",
        "embeds": [{
            "title": "🔥 How finds work",
            "description": (
                "Every post here is hand-picked by a {role:finder}. Each find shows the **price**, **store**, "
                "**sizing notes** and a **link**.\n\n"
                "**Vote** with W or L under each find.\n"
                "**Discuss** a find in its thread — keep the channel itself clean.\n"
                "**Get pinged** for new finds with {role:ping_finds} in {ch:roles}."
            ),
            "footer": "Prices can change — always double-check before you buy.",
        }],
    },
    "vip": {
        "image": "vip",
        "embeds": [{
            "title": "💎 Welcome to the VIP lounge",
            "description": (
                "You're here because you support the club — thank you.\n\n"
                "**Your perks**\n"
                "• Finds 24h early in {ch:early_finds}\n"
                "• This private chat with the Finders\n"
                "• A hoisted role and a priority line in {ch:open_ticket}\n\n"
                "Boost the server to get VIP access automatically."
            ),
        }],
    },
    "tickets": {
        "image": "support",
        "view": "tickets",
        "embeds": [{
            "title": "🎫 Need help?",
            "description": (
                "Choose a topic in the menu below and a **private channel** opens between you and the staff "
                "team.\n\n"
                "❓ **General help** — questions about the server or a find\n"
                "🚨 **Report a member** — scams, harassment, rule breaks\n"
                "🏷️ **Apply as a Finder** — post finds for the club\n"
                "🤝 **Partnership** — brands, stores and communities\n"
                "💬 **Something else**\n\n"
                "*One open ticket per member. Please be patient — we answer every ticket.*"
            ),
        }],
    },
}

TICKET_INTRO = {
    "help": "Tell us what you need help with. Screenshots and links help a lot.",
    "report": "Who are you reporting and why? Add their username/ID, screenshots and message links.",
    "finder": "Tell us a bit about yourself:\n• Your style and what you shop\n• 2–3 example finds (links + price)\n"
              "• How often you could post",
    "partner": "Tell us about your brand / store / community: links, size and what kind of partnership you have in "
               "mind.",
    "other": "Describe what's going on and a staff member will be with you shortly.",
}
