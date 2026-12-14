//
//  Asset.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

nonisolated struct Asset: Identifiable, Hashable, Sendable {
    enum Market: String, Sendable {
        case spot
        case futures
    }

    let symbol: String
    let code: String
    let name: String
    let tag: String?
    let market: Market
    let decimals: Int

    var id: String { symbol }
    var displayName: String { name == code ? name : "\(name) · \(code)" }
    var tagLabel: String { tag ?? (market == .spot ? String(localized: "spot") : String(localized: "futures")) }

    static let all: [Asset] = [
        Asset(symbol: "BTCUSDT", code: "BTC", name: "Bitcoin", tag: nil, market: .spot, decimals: 0),
        Asset(symbol: "ETHUSDT", code: "ETH", name: "Ethereum", tag: nil, market: .spot, decimals: 2),
        Asset(symbol: "SOLUSDT", code: "SOL", name: "Solana", tag: nil, market: .spot, decimals: 2),
        Asset(symbol: "XRPUSDT", code: "XRP", name: "XRP", tag: nil, market: .spot, decimals: 4),
        Asset(symbol: "AVAXUSDT", code: "AVAX", name: "Avalanche", tag: nil, market: .spot, decimals: 3),
        Asset(symbol: "XAUTUSDT", code: "XAUT", name: String(localized: "Gold"), tag: String(localized: "oz"), market: .spot, decimals: 1),
        Asset(symbol: "XAGUSDT", code: "XAG", name: String(localized: "Silver"), tag: String(localized: "futures"), market: .futures, decimals: 3),
    ]
}
