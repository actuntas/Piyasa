//
//  Fixtures.swift
//  PiyasaTests
//

import Foundation
@testable import Piyasa

enum Fixtures {
    static let asset = Asset(symbol: "TESTUSDT", code: "TEST", name: "Test", tag: nil, market: .spot, decimals: 0)

    /// An analysis with ATR 100 and the given strong levels; everything else is neutral.
    static func analysis(price: Double = 900, resistance: [Double] = [], support: [Double] = []) -> Analysis {
        Analysis(
            price: price, atr: 100,
            sma20: nil, sma50: nil, sma200: nil, ema21Intraday: nil,
            rsiDaily: 50, rsiIntraday: 50,
            resistance: resistance.map { Level(price: $0, strength: 3, sources: ["test"]) },
            support: support.map { Level(price: $0, strength: 3, sources: ["test"]) },
            high52w: 2000, low52w: 100, volatility30d: 0.5,
            change7d: nil, change30d: nil, change90d: nil,
            trendScore: 0
        )
    }

    /// Candles that close at `closes`, each spanning ±`range / 2` around its close.
    static func candles(_ closes: [Double], range: Double = 10, start: Date = Date(timeIntervalSince1970: 0)) -> [Candle] {
        closes.enumerated().map { i, close in
            let open = i == 0 ? close : closes[i - 1]
            return Candle(
                time: start.addingTimeInterval(Double(i) * 86_400),
                open: open,
                high: max(open, close) + range / 2,
                low: min(open, close) - range / 2,
                close: close
            )
        }
    }
}

/// Drives an `AlertCenter` tick by tick with a controllable clock and throwaway defaults.
@MainActor
final class AlertHarness {
    let center: AlertCenter
    let entry = MarketEntry(asset: Fixtures.asset)
    private(set) var now = Date(timeIntervalSince1970: 1_000_000)
    let defaults: UserDefaults

    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? UserDefaults(suiteName: "PiyasaTests.\(UUID().uuidString)")!
        var clockNow: () -> Date = { .distantPast }
        center = AlertCenter(defaults: self.defaults, clock: { clockNow() })
        clockNow = { [unowned self] in self.now }
    }

    func setLevels(resistance: [Double] = [], support: [Double] = []) {
        entry.analysis = Fixtures.analysis(resistance: resistance, support: support)
    }

    /// Feeds prices one second apart, so the sharp-move rule never triggers.
    func tick(_ prices: Double...) {
        for price in prices {
            now.addTimeInterval(1)
            entry.livePrice = price
            center.onPrice(entry)
        }
    }

    func advance(_ seconds: TimeInterval) { now.addTimeInterval(seconds) }

    func count(_ kind: AlertRecord.Kind) -> Int { center.history.filter { $0.kind == kind }.count }
    var breaks: [AlertRecord] { center.history.filter { $0.kind == .break } }
}
