// SPDX-License-Identifier: AGPL-3.0-only
# DevToys for iOS

A 100% native Swift and SwiftUI port of [DevToys for Android](https://github.com/Cir0cuit/devtoys-android) by Bartlomiej Aleksander Smolnik (Cir0cuit) — **57 offline developer tools** in 8 categories with zero network access, zero telemetry, and zero data collection.

## Features

- **57 complete offline developer tools** across 8 categories:
  - **Converters (9):** Timestamp Converter, YAML <-> JSON, Cron Parser & Builder, CSV Viewer & Converter, JSON to Types, Number Base Converter, XML <-> JSON, Unit Converter, Math Evaluator
  - **Encoders & decoders (10):** Base64 Encoder / Decoder, URL Encoder / Decoder, Hex Encoder / Decoder, HTML Entity Encoder, ROT13 / Classic Ciphers, Base32 / Base58 / Base85, GZip / Deflate, Basic Auth Header, Image <-> Base64, JWT Decoder
  - **Formatters (3):** JSON Formatter, SQL Formatter, XML Formatter
  - **Generators (5):** UUID Generator, ID & Token Generator, Password Generator, Lorem Ipsum Generator, QR & Barcode Generator
  - **Cryptography (6):** Hash / Checksum, HMAC Calculator, OTP Generator, Text Encryption, Key Pair Generator, X.509 Certificate Decoder
  - **Text (12):** Regex Tester, Case Converter, Text Comparer, Line Tools, Markdown Editor, JSON Diff, Semver Compare, Find & Replace, List Comparer, String Escape, Text Statistics, Unicode Inspector
  - **Network & system (9):** HTTP Reference, Chmod Calculator, CIDR Calculator, IP Address Converter, MAC Address Lookup, MIME Types, Well-Known Ports, Device Information, Cheatsheets
  - **Graphics (3):** Color Converter, Contrast Checker, Color Palette Generator
- **Ranked full-text search** across tool titles, descriptions, and keywords.
- **Favorites** and **Recent tools** persisted locally in `UserDefaults`.
- **Smart theming:** System / Light / Dark modes, 11 accent presets with WCAG contrast enforcement, AMOLED pure black mode, high contrast mode, and hide status bar option.
- **100% on-device processing:** Apple `CryptoKit`, `CommonCrypto`, `Security`, `zlib`, `CoreImage`, and `Vision` power cryptography, compression, QR/barcode generation, and image barcode scanning locally with no network access.

## Requirements

- iOS 16.0+ / iPadOS 16.0+
- Xcode 16.0+ (Swift 5.10)

## Project Structure

- `Sources/DevToysCore/` — Static library containing all 57 tool engines, parsers, codecs, data tables, smart search, theme engine, and settings repository.
- `Sources/DevToysApp/` — Native SwiftUI application shell and all 57 tool views.
- `Tests/DevToysTests/` — Unit test suite linking only `DevToysCore` (ported upstream algorithm tests plus edge cases, persistence, and registry tests).
- `UITests/DevToysUITests/` — XCUITest end-to-end UI tests covering search, favorites, recents, settings, legal screens, and tools across all categories.
- `project.yml` — XcodeGen specification generating `DevToys.xcodeproj`.

## Building and Testing

```bash
xcodegen generate
xcodebuild -project DevToys.xcodeproj -scheme DevToys -destination 'platform=iOS Simulator,name=iPhone 16' test
```

## License and Attribution

- **License:** GNU Affero General Public License v3.0 only (`AGPL-3.0-only`). See [LICENSE](LICENSE).
- **Upstream attribution:** This project is a native iOS port of [DevToys for Android](https://github.com/Cir0cuit/devtoys-android) by Bartlomiej Aleksander Smolnik (Cir0cuit), originally licensed under the Apache License, Version 2.0. Full original copyright and license notices are preserved in [NOTICE](NOTICE) and in the in-app License screen.
- **Third-party assets:** EFF Large Wordlist (CC BY 3.0 US, Electronic Frontier Foundation); WHATWG HTML Standard Named Character References (BSD-3-Clause).
