<p align="center">
  <img src="docs/github/hero.png" alt="KALK – calculator for Mac and iPhone" width="100%">
</p>

<h1 align="center">KALK</h1>

<p align="center">
  A calm, beautiful calculator for <b>Mac</b> and <b>iPhone</b> — big numbers, named lines, VAT in one tap and a currency converter that shows the real fee.<br>
  Free and open source. No ads, no tracking, no account.
</p>

<p align="center">
  <a href="https://github.com/LordMajor2000/kalk/releases/latest"><b>⬇︎ Download for macOS</b></a>
  &nbsp;·&nbsp;
  <a href="#build-it-yourself">Build for iPhone</a>
  &nbsp;·&nbsp;
  <a href="#magyarul">Magyarul</a>
</p>

---

## Why

Most calculators either look like 1985 or bury the one number you need under features.
KALK starts with a **dead-simple first screen with huge digits**, and keeps the power tools one tab away.

## Features

| | |
|---|---|
| **Simple mode** | Big, readable result, running history above it, `+VAT` / `−VAT` with one tap. |
| **Tape (“Szalag”)** | Every line can have a name (`Flour 25 × 320`), lines can reference each other, sums update live. Exact decimal math — no `0.1 + 0.2 = 0.30000000004`. |
| **Templates** | Ready-made sheets: menu-price planner, daily cash-up, inventory, and more. |
| **Currency** | ECB reference rates with a chart, plus bank / custom rate and fee. A Revolut mode estimates the real cost with the published Standard / Plus / Premium fee table (weekend markup, monthly limits). |
| **Sheets** | Unlimited sheets, full-text search across lines and numbers, CSV / text export. |
| **Sync** | iCloud sync between iPhone and Mac, widgets, Siri Shortcuts. |
| **Mac keyboard** | Type everything; `x` and `:` work as multiply / divide on Hungarian layouts. |
| **Themes** | Graphite, Paper, Obsidian, Gold, Titanium, Ink. |
| **AI (optional)** | Bring your own Anthropic API key to read handwritten lists or receipts into a sheet, or ask questions about it. The key stays on the device and is never synced. |
| **Languages** | Hungarian and English. |

> **Revolut live rate** is **off by default**. It can be switched on in Settings, but it uses an unofficial public endpoint of revolut.com that may change or stop working at any time. KALK is not affiliated with Revolut.

## Screenshots

<p>
  <img src="docs/kepek/02-szamol.jpg" width="24%" alt="Simple mode">
  <img src="docs/kepek/06-gyors-lista.jpg" width="24%" alt="Tape with named lines">
  <img src="docs/kepek/07-arfolyam.jpg" width="24%" alt="Currency converter">
  <img src="docs/kepek/08-lapok.jpg" width="24%" alt="Sheets">
</p>
<p>
  <img src="docs/kepek/03-etlapar.jpg" width="24%" alt="Menu price template">
  <img src="docs/kepek/04-kasszazaras.jpg" width="24%" alt="Daily cash-up template">
  <img src="docs/kepek/05-sablontar.jpg" width="24%" alt="Template library">
  <img src="docs/kepek/01-beallitasok.jpg" width="24%" alt="Settings">
</p>

## Install

### macOS (14 Sonoma or newer)

1. Download **KALK-macOS.dmg** from the [latest release](https://github.com/LordMajor2000/kalk/releases/latest).
2. Open it and drag **KALK** into **Applications**.

The app is signed and notarized by Apple, so it opens without warnings.

### iPhone (iOS 17 or newer)

KALK is not on the App Store (yet). You can install it on your own iPhone from source with Xcode — see below.

### Android (beta)

There is an experimental Jetpack Compose port in [`android/`](android). Build it with `./gradlew assembleDebug`.

## Build it yourself

Requirements: Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
git clone https://github.com/LordMajor2000/kalk.git
cd kalk/ios
```

1. In `project.yml`, set `DEVELOPMENT_TEAM` to your own team ID and change the `eu.kalkapp` bundle IDs / app group to something of your own.
2. Generate the project and open it:

```bash
xcodegen && open KALK.xcodeproj
```

3. Pick the **KALK** scheme (iPhone) or **KALK-macOS** (Mac), select your device and press Run.

With a free Apple ID, remove the iCloud and App Group entitlements first (those need a paid developer account); everything else works.

Core math tests:

```bash
cd ios/KalkCore && swift test
```

## Project layout

```
ios/KalkCore     Pure-Swift engine: decimal math, formulas, FX, templates (+ tests)
ios/KalkApp      SwiftUI app shared by iOS and macOS
ios/KalkWidget   Home-screen / desktop widget
android/         Experimental Android port (Kotlin, Jetpack Compose)
design/          App icon source
docs/            Screenshots and a Hungarian restaurant guide
web/             Early web prototype (not maintained)
```

## Privacy

KALK has no analytics and no server. Network calls: ECB rates (via frankfurter.dev), optionally the Revolut quote, optionally the Anthropic API with your own key, and iCloud if you enable sync.

## Contributing

Issues and pull requests are welcome. Please keep the first screen simple.

## License

[MIT](LICENSE) © 2026 Three Guys s.r.o.

---

## Magyarul

**KALK** – szép, nyugodt számológép **Macre** és **iPhone-ra**, nagy számokkal. Ingyenes és nyílt forráskódú: nincs reklám, nincs követés, nem kell fiók.

- **Számol:** egyszerű első képernyő óriási számokkal, `+ÁFA` / `−ÁFA` egy gombbal.
- **Szalag:** elnevezhető sorok (`Liszt 25 × 320`), a sorok hivatkozhatnak egymásra, pontos tizedes számolás.
- **Sablonok:** étlapár-tervező, napi kasszazárás, leltár és még sok más.
- **Árfolyam:** EKB-árfolyam grafikonnal, banki és saját díj, Revolut-díjbecslés a hivatalos díjtáblázat alapján. A Revolut élő árfolyama alapból ki van kapcsolva (nem hivatalos végpont), a Beállításokban bekapcsolható.
- **Lapok:** korlátlan lap, keresés, CSV-export, iCloud-szinkron iPhone és Mac között, widget, Siri.

**Letöltés Macre:** [legfrissebb kiadás](https://github.com/LordMajor2000/kalk/releases/latest) → `KALK-macOS.dmg` → húzd az Alkalmazások mappába.
**iPhone-ra:** egyelőre nincs az App Store-ban, Xcode-dal a forrásból telepíthető (lásd fent).
