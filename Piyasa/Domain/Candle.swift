//
//  Candle.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

nonisolated struct Candle: Hashable, Sendable {
    let time: Date
    let open: Double
    var high: Double
    var low: Double
    var close: Double
}

nonisolated struct CandleSet: Sendable {
    var daily: [Candle]
    var intraday: [Candle]

    /// Keeps the forming candle in step with the live price.
    mutating func apply(livePrice price: Double) {
        Self.update(&daily, price)
        Self.update(&intraday, price)
    }

    private static func update(_ series: inout [Candle], _ price: Double) {
        guard let last = series.indices.last else { return }
        series[last].close = price
        series[last].high = max(series[last].high, price)
        series[last].low = min(series[last].low, price)
    }
}

enum Timeframe: String, CaseIterable, Identifiable {
    case intraday
    case daily

    var id: String { rawValue }
    var title: String { self == .daily ? String(localized: "Daily") : String(localized: "4 hours") }
    var barCount: Int { self == .daily ? 120 : 150 }
}
