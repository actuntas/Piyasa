//
//  Analysis.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

nonisolated enum LevelKind: Sendable {
    case resistance
    case support
}

nonisolated struct Level: Hashable, Sendable {
    let price: Double
    /// Summed weight of every method that put a level here.
    let strength: Double
    let sources: [String]
}

nonisolated struct Analysis: Sendable {
    let price: Double
    let atr: Double
    let sma20: Double?
    let sma50: Double?
    let sma200: Double?
    let ema21Intraday: Double?
    let rsiDaily: Double?
    let rsiIntraday: Double?
    let resistance: [Level]
    let support: [Level]
    let high52w: Double
    let low52w: Double
    let volatility30d: Double
    let change7d: Double?
    let change30d: Double?
    let change90d: Double?
    /// -5 (strong down) ... 5 (strong up).
    let trendScore: Int

    var trendLabel: String {
        switch trendScore {
        case 3...: String(localized: "Strong uptrend")
        case 1...: String(localized: "Weak uptrend")
        case ...(-3): String(localized: "Strong downtrend")
        case ...(-1): String(localized: "Weak downtrend")
        default: String(localized: "Sideways")
        }
    }
}

nonisolated struct Derivatives: Sendable {
    /// Rate for one funding period, in percent.
    var fundingPct: Double?
    /// Most perpetuals fund every 8 hours, some (e.g. gold and silver) every 4.
    var fundingIntervalHours = 8
    var openInterest: Double?
    var openInterestChangePct: Double?
    var longShortAccounts: Double?
    var longShortTopTraders: Double?
}
