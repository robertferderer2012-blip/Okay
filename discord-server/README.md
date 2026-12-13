# FINDERS CLUB: Discord-Server-Kit

Ein kompletter, englischsprachiger **Fashion-Finds-Discord-Server** mit eigener Marke: Grafiken, Server-Aufbau, Texte und ein eigener Bot (**SCOUT**), der alles automatisch einrichtet.

![Vorschau](branding/preview.png)

---

## Was ist drin?

| Ordner / Datei | Inhalt |
|---|---|
| `branding/` | Alle Grafiken (Icon, Banner, Invite-Hintergrund, Bot-Profilbild, Header, Emojis …) |
| `branding/src/` | Quelldateien, um die Grafiken neu zu erzeugen (Name, Farben änderbar) |
| `bot/` | Der Bot SCOUT: richtet den Server ein und betreibt Verify, Rollen, Tickets, Willkommenskarten und `/find` |
| `SERVER_LAYOUT.md` | Übersicht aller Rollen, Kategorien und Kanäle |

### Marke

- **Name:** FINDERS CLUB · Bot: **SCOUT**
- **Look:** Editorial-Streetwear: Schwarz `#0A0A0B`, Creme `#F2EDE4`, Acid-Lime `#D7FF3A`
- **Schriften:** Anton (Headlines), Instrument Serif Italic (Akzente), Space Grotesk (Labels)
- **Motive:** Preisschild, Nähnaht-Linie, Barcode, „No. 01“-Nummerierung

### Grafiken und wo sie hingehören

| Datei | Wo in Discord | Größe | Voraussetzung |
|---|---|---|---|
| `branding/server_icon.png` | Servereinstellungen → Serverprofil → Icon | 1024×1024 | – |
| `branding/server_banner.png` | Servereinstellungen → Serverprofil → Banner | 960×540 | Boost-Level 2 |
| `branding/invite_splash.png` | Servereinstellungen → Serverprofil → Einladungs-Hintergrund | 1920×1080 | Boost-Level 1 |
| `branding/bot_avatar.png` | Developer Portal → App → Bot → Icon (Bot-Profilbild) | 1024×1024 | – |
| `branding/bot_banner.png` | Developer Portal → App → Bot → Banner | 1200×480 | – |
| `branding/headers/*.png` | Werden vom Bot über den Info-Nachrichten gepostet | 1600×400 | – |
| `branding/emojis/*.png` | Server-Emojis (`:fc_w:`, `:fc_l:`, `:fc_steal:` …) | 128×128 | – |
| `branding/welcome_card_bg.png` | Hintergrund der Willkommenskarte für neue Mitglieder | 1400×500 | – |

> Der Bot lädt Icon, Emojis, Banner und Invite-Hintergrund selbst hoch. Banner und Hintergrund klappen erst, wenn der Server das nötige Boost-Level hat. Danach einfach `setup` noch einmal ausführen.

---

## Server-Aufbau (Kurzfassung)

Die vollständige Liste steht in **[SERVER_LAYOUT.md](SERVER_LAYOUT.md)**.

- **✦ START HERE:** welcome · rules · verify · announcements · roles · faq
- **✦ THE CLUB:** giveaways · drop-calendar · partners · boosts
- **✦ DAILY FINDS:** top-finds · budget-finds · luxury-finds · sales-and-codes · restocks
- **✦ FINDS BY CATEGORY:** sneakers · tees-and-tops · hoodies-and-knits · jackets-and-coats · pants-and-shorts · bags · accessories · jewelry-and-watches · womenswear
- **✦ COMMUNITY:** general · fit-check · hauls · suggestions · bot-commands · where-to-cop (Forum) · store-reviews (Forum)
- **✦ VIP LOUNGE:** vip-chat · early-finds (Finds 24 h früher für VIPs und Booster)
- **✦ VOICE:** Lounge · Shop Together · Fit Review · AFK
- **✦ SUPPORT:** open-a-ticket (privates Ticket per Menü)
- **✦ STAFF** (versteckt): staff-chat · finder-hub · mod-log · discord-updates · Staff Voice

**Rollen:** Owner · Admin · Moderator · Support · Head Finder · Finder · Partner · VIP · Bots · Member, dazu Selbst-Rollen für Pings (6), Region (7) und Style (9).

**Rechte-Konzept:**
- Neue Mitglieder sehen nur *welcome, rules, verify, announcements*. Mit dem Verify-Button bekommen sie die Rolle **Member**, dann ist der Rest frei.
- In die Finds-Kanäle posten nur **Finder** und Staff. Alle anderen stimmen mit W/L ab und diskutieren im Thread zum jeweiligen Find.
- Die VIP Lounge ist nur für **VIP**, **Server-Booster**, **Partner** und Staff.
- **AutoMod** blockiert Invite-Links, Scam-Sätze („free nitro“ …), Mention-Spam und Beleidigungen.

---

## Einrichtung Schritt für Schritt (ca. 10 Minuten)

### 1. Server erstellen
Discord → **+** (Server hinzufügen) → **Eigenen erstellen** → **Für mich und meine Freunde** → Name: `FINDERS CLUB`.

### 2. Bot anlegen
1. Öffne <https://discord.com/developers/applications> → **New Application** → Name `SCOUT`.
2. Links auf **Bot** gehen:
   - **Reset Token** → Token kopieren (geheim halten!)
   - **Server Members Intent** einschalten → speichern
   - Optional: Icon = `branding/bot_avatar.png`, Banner = `branding/bot_banner.png` (macht der Bot sonst beim ersten Setup selbst)
3. Links auf **OAuth2 → URL Generator** gehen: Scopes `bot` + `applications.commands`, Bot-Rechte **Administrator** → Link öffnen → deinen Server auswählen.

### 3. Bot vorbereiten (Python 3.10 oder neuer)
```bash
cd discord-server/bot
pip install -r requirements.txt
cp .env.example .env        # Windows: copy .env.example .env
```
Öffne `.env` und trag ein:
- `DISCORD_TOKEN`: dein Bot-Token
- `GUILD_ID`: Rechtsklick auf dein Server-Icon → **Server-ID kopieren** (vorher in Discord unter Einstellungen → Erweitert den **Entwicklermodus** einschalten)

### 4. Server automatisch aufbauen
```bash
python bot.py setup --remove-defaults
```
Das dauert 2–3 Minuten. Der Bot
- erstellt alle Rollen (in der richtigen Reihenfolge), Kategorien und Kanäle mit Rechten,
- schaltet **Community** ein (nötig für Ankündigungs-Kanal, Foren und Willkommensbildschirm),
- setzt Server-Icon, Sprache (Englisch), Beschreibung, AFK-Kanal und Boost-Kanal,
- lädt die 10 Emojis hoch, richtet AutoMod und den Willkommensbildschirm ein,
- postet alle Info-Nachrichten (Regeln, FAQ, Verify-Button, Rollen-Menüs, Ticket-Menü …) mit Header-Grafiken,
- gibt dir die Rollen **Owner** und **Member**.

`--remove-defaults` löscht nur Discords Standard-Kanäle (`#general`, `General`). Das Setup kannst du jederzeit erneut ausführen: Vorhandenes wird aktualisiert, nichts wird doppelt angelegt. Mit `--repost` werden die Info-Nachrichten neu gepostet, z. B. nachdem du Texte geändert hast.

### 5. Bot dauerhaft laufen lassen
```bash
python bot.py run
```
Solange der Bot läuft, funktionieren Verify-Button, Rollen-Menüs, Tickets, Willkommenskarten und Befehle. Für 24/7-Betrieb brauchst du einen kleinen Server (VPS, Raspberry Pi oder einen Bot-Hoster). Die Buttons funktionieren auch nach einem Neustart weiter.

### 6. Feinschliff von Hand
- Moderatoren und Finder die passenden Rollen geben (Rechtsklick auf Mitglied → Rollen).
- Nach dem Boosten: `python bot.py setup` erneut ausführen, dann werden Banner und Invite-Hintergrund automatisch gesetzt.
- Optional: In den Servereinstellungen unter **Onboarding** Fragen einrichten und Rollen-Icons hochladen (Boost-Level 2).
- Für Giveaways eignet sich ein spezialisierter Giveaway-Bot. Der Kanal `#giveaways` ist schon vorbereitet.

---

## Bot-Befehle

| Befehl | Wer | Was |
|---|---|---|
| `/find` | Finder, Staff | Postet einen Find als gestaltete Karte (Preis, Shop, Größen-Tipp, Bild, Link-Button), fügt W/L-Reaktionen hinzu, öffnet einen Diskussions-Thread und kann die Ping-Rolle erwähnen |
| `/drop` | Finder, Staff | Trägt einen Release in `#drop-calendar` ein. Die Zeit wird jedem Mitglied in seiner eigenen Zeitzone angezeigt |
| `/announce` | Staff | Ankündigung in `#announcements` (wird automatisch an folgende Server veröffentlicht) |
| `/welcome-preview` | Staff | Zeigt dir deine eigene Willkommenskarte |

**Automatisch:**
- Willkommenskarte mit Avatar, Name und Mitgliedsnummer in `#welcome`
- Beitritt und Austritt werden in `#mod-log` protokolliert
- Booster bekommen Zugang zur VIP Lounge
- Tickets: Menü in `#open-a-ticket` → privater Kanal → **Claim**/**Close** → das Protokoll landet als Textdatei in `#mod-log`

![Willkommenskarte](branding/welcome_card_example.png)

---

## Anpassen

- **Kanäle, Rollen, Farben:** `bot/layout.py` ändern und `python bot.py setup` erneut ausführen
- **Texte (Regeln, FAQ …):** `bot/content.py` ändern und `python bot.py setup --repost` ausführen
- **Grafiken neu erzeugen** (z. B. anderer Name): oben in `branding/src/render.mjs` den Block `BRAND` ändern, dann:
  ```bash
  cd discord-server/branding/src
  npm install playwright && npx playwright install chromium   # nur beim ersten Mal
  node render.mjs            # alle Grafiken
  python make_preview.py     # Vorschau-Bild
  ```
- **Layout ansehen ohne Token:** `python bot.py plan`

---

## Hinweise

- Den **Bot-Token** niemals teilen oder hochladen. Die Datei `.env` ist deshalb in `.gitignore` eingetragen.
- Die Regeln verbieten Verkauf und Handel sowie Spam und Scam-Links, und es dürfen nur echte Shops verlinkt werden. Halte dich außerdem an Discords Community-Richtlinien (keine Fälschungen verkaufen o. Ä.), sonst kann Discord den Server sperren.
- Der Bot braucht beim Setup Administrator-Rechte. Danach kannst du sie auf *Rollen verwalten*, *Kanäle verwalten*, *Nachrichten verwalten* und *Mitglieder moderieren* reduzieren.
