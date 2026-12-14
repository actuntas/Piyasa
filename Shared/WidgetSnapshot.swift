//
//  WidgetSnapshot.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

/// The app's latest prices and nearest strong levels, for the widget to show
/// next to the tickers it fetches itself.
nonisolated struct WidgetSnapshot: Codable, Sendable {
    struct Item: Codable, Sendable {
        let price: Double
        let change: Double?
        let support: Double?
        let resistance: Double?
    }

    var items: [String: Item]
    var updatedAt: Date

    private static let key = "widget.snapshot.v1"

    static func load() -> WidgetSnapshot? {
        AppGroup.defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) }
    }

    func save() {
        AppGroup.defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}
