# Piyasa

[![Tests](https://github.com/actuntas/Piyasa/actions/workflows/tests.yml/badge.svg)](https://github.com/actuntas/Piyasa/actions/workflows/tests.yml)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![No dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)

I wanted support and resistance levels, plus a nudge when price got close to one, without opening a full charting app every time. So I wrote this iOS version of my [web dashboard](https://actuntas.github.io/finance/), for myself and for fun.

There's no asset picker. The list is hard-coded to the seven I happen to watch: BTC, ETH, SOL, XRP, AVAX, gold and silver. If yours are different, change `Asset.swift`.

<p>
  <img src="docs/screenshots/tour.gif" width="260" alt="Switching assets and timeframes, with a live alert">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/market-dark.png">
    <img src="docs/screenshots/market-light.png" width="260" alt="Market screen">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/alerts-dark.png">
    <img src="docs/screenshots/alerts-light.png" width="260" alt="Alerts screen">
  </picture>
</p>

## What it does

- Live prices from Binance over WebSocket.
- Support and resistance from swing points, pivots, moving averages, Fibonacci and the 52-week range, merged where they agree.
- A candle chart with those levels on it.
- Alerts when price nears or breaks a level, moves sharply, or funding flips, each with a short explanation.
- A widget for the home screen, lock screen and CarPlay.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/widget-dark.png">
  <img src="docs/screenshots/widget-light.png" width="360" alt="Home screen widget">
</picture>

It's plain SwiftUI with no dependencies.

## Running it

You need Xcode 26. Open `Piyasa.xcodeproj` and change the development team to your own. The project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
xcodebuild test -project Piyasa.xcodeproj -scheme Piyasa \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## Things to know

- Alerts only fire while the app is open. There's no server behind it.
- Binance is blocked in some regions, the US for example.
- It isn't affiliated with Binance, and none of it is investment advice.

[MIT](LICENSE)
