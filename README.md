# Piyasa

Support, resistance and alert tracking for crypto and commodities, as a native iOS 26 app in SwiftUI. It is the iOS version of the [web dashboard](https://actuntas.github.io/finance/).

[Türkçe](README.tr.md)

<p>
  <img src="docs/screenshots/market-light.png" width="200" alt="Market screen, light">
  <img src="docs/screenshots/market-dark.png" width="200" alt="Market screen, dark">
  <img src="docs/screenshots/alerts-light.png" width="200" alt="Alerts screen, light">
  <img src="docs/screenshots/alerts-dark.png" width="200" alt="Alerts screen, dark">
</p>

## Features

- **Live prices** from Binance over WebSocket. Candles, futures positioning and the order book refresh in the background.
- **Support and resistance** from several methods merged where they agree: swing highs and lows, daily and weekly pivots, moving averages, Fibonacci retracements and the 52-week range.
- **Candle chart** with the levels, SMA 20/50, press-and-drag readout, and 4-hour and daily timeframes.
- **Alerts** for nearing a level, breaking it, sharp moves, funding flips, RSI extremes and large order book walls. Each one is explained in plain language, can be switched on per asset, and has a cooldown so it doesn't repeat.
- **Widget** for the home screen, lock screen and CarPlay, showing the assets you follow with their nearest levels.
- **Five languages:** English, Turkish, Spanish, Russian and Ukrainian, with plurals and locale-aware numbers.
- Liquid Glass interface in light and dark.

## Design decisions

- **No dependencies.** Networking, charts (Swift Charts), persistence and analysis use only Apple frameworks.
- **Swift 6 with MainActor by default.** UI and stores are main-actor isolated; domain types and the analysis engine are `nonisolated` and `Sendable`.
- **Fine-grained observation.** Each asset is its own `@Observable` object, so a price tick redraws only the views that read that asset.
- **Composition root.** `AppContainer` builds the long-lived objects and injects them; the Binance client, `UserDefaults` and the alert clock are all injectable, which is what makes the alert rules testable.
- **Confluence scoring.** Every method proposes candidate levels with a weight. Candidates within 0.3 ATR merge into one level whose strength is the summed weight. Only the strongest, well-spaced levels are kept.
- **Break detection with hysteresis.** A level counts as broken only when the price clears a band of 0.15 ATR on the other side, however slowly it gets there. Levels are tracked across data refreshes by proximity, so cooldowns hold even as computed prices drift.
- **Errors are shown, not swallowed.** Each asset has a load state. Offline, region-blocked (HTTP 451) and other failures each get their own message and a retry button, and failed refreshes back off from 15 seconds to 5 minutes.

## Structure

```
Piyasa/
  App/            Entry point and AppContainer
  Core/
    Alerts/       Alert rules, history and cooldowns
    Analysis/     Indicators, level analysis, order book walls
    Binance/      REST client and WebSocket ticker stream
    Market/       Per-asset state and the refresh loop
  Domain/         Models
  DesignSystem/   Colour tokens, cards, charts, formatting
  Features/       Market and Alerts screens
  Resources/      Assets and the String Catalog
PiyasaWidget/     Widget extension
Shared/           Code shared by the app and the widget
PiyasaTests/      Unit tests
```

## Building

Requires Xcode 26 and an iOS 26 device or simulator. The Xcode project is committed, so you can open `Piyasa.xcodeproj` directly. It is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen); after changing `project.yml`, run:

```sh
xcodegen generate
```

To build on your own account, change `DEVELOPMENT_TEAM` in `project.yml`, and the bundle identifier and app group if needed.

## Tests

Swift Testing covers the alert rules, indicators, level analysis, order book walls and error classification. The alert tests drive the rule engine tick by tick with an injected clock: slow crossings, gaps, oscillation inside the band, failed breakouts, drifting and nearby levels, and cooldowns across relaunches.

```sh
xcodebuild test -project Piyasa.xcodeproj -scheme Piyasa \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## Limitations

- **Alerts work only while the app is open.** iOS suspends the WebSocket in the background, and the app doesn't run a server to send push notifications.
- **Binance isn't available everywhere.** In regions where Binance refuses connections (for example the United States), the app shows a message instead of data.

## Disclaimer

Data comes live from Binance. Piyasa is not affiliated with Binance, and nothing in it is investment advice.

## License

[MIT](LICENSE)
