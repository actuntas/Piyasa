//
//  MarketEntry.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

/// One asset's live state. Observed on its own, so a tick only redraws what reads it.
@Observable
final class MarketEntry: Identifiable {
    let asset: Asset
    var livePrice: Double?
    var change24h: Double?
    var candles: CandleSet?
    var analysis: Analysis?
    var derivatives: Derivatives?
    var walls: BookWalls?

    var id: String { asset.symbol }
    var price: Double? { livePrice ?? analysis?.price }

    init(asset: Asset) {
        self.asset = asset
    }
}
