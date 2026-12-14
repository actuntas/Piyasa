//
//  OrderBook.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

nonisolated struct BookLevel: Sendable {
    let price: Double
    let quantity: Double
}

nonisolated struct OrderBook: Sendable {
    let bids: [BookLevel]
    let asks: [BookLevel]
}

nonisolated struct Wall: Hashable, Sendable {
    let price: Double
    let usd: Double
    /// How many times the median bin this wall holds.
    let multiple: Double?
}

nonisolated struct BookWalls: Sendable {
    let binSize: Double
    let bidWalls: [Wall]
    let askWalls: [Wall]
    let bidShare: Double?
    let bidNear: Double
    let askNear: Double
    let updatedAt: Date

    /// A wall on the level's own side, within one bin of it.
    func wall(near level: Level, kind: LevelKind) -> Wall? {
        let list = kind == .resistance ? askWalls : bidWalls
        return list.first { abs($0.price - level.price) <= binSize }
    }
}
