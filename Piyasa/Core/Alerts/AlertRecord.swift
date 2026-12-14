//
//  AlertRecord.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

nonisolated struct AlertRecord: Codable, Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case approach
        case `break`
        case move
        case funding
        case rsi
        case wall

        var label: String {
            switch self {
            case .approach: String(localized: "Seviyeye yaklaşma")
            case .break: String(localized: "Kırılım")
            case .move: String(localized: "Sert hareket")
            case .funding: String(localized: "Vadeli")
            case .rsi: "RSI"
            case .wall: String(localized: "Büyük emir")
            }
        }

        /// The same alert stays quiet for this long after firing.
        var cooldown: TimeInterval {
            switch self {
            case .approach: 4 * 3600
            case .break: 6 * 3600
            case .move: 30 * 60
            case .funding: 8 * 3600
            case .rsi: 12 * 3600
            case .wall: 6 * 3600
            }
        }
    }

    enum Severity: String, Codable, Sendable {
        case high
        case medium
        case info
    }

    let id: String
    let kind: Kind
    let severity: Severity
    let symbol: String
    let code: String
    let title: String
    let body: String
    let time: Date
}

/// The nearest strong level on each side of one asset, for the proximity list.
struct WatchItem: Identifiable {
    let entry: MarketEntry
    let price: Double
    let resistance: Level?
    let support: Level?
    let resistanceAtr: Double?
    let supportAtr: Double?

    var id: String { entry.id }
}
