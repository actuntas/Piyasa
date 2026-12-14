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
    /// Why the last data refresh failed; nil once it succeeds.
    var loadError: LoadError?
    var depthFailed = false

    var id: String { asset.symbol }
    var price: Double? { livePrice ?? analysis?.price }

    init(asset: Asset) {
        self.asset = asset
    }
}

/// What the user is told when Binance can't be reached.
enum LoadError: Equatable {
    /// Binance refuses connections from the user's region (HTTP 451/403).
    case regionBlocked
    case offline
    case failed

    init(_ error: any Error) {
        switch error {
        case BinanceClient.Failure.status(451), BinanceClient.Failure.status(403):
            self = .regionBlocked
        case let error as URLError where Self.offlineCodes.contains(error.code):
            self = .offline
        default:
            self = .failed
        }
    }

    private static let offlineCodes: Set<URLError.Code> = [
        .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
        .internationalRoamingOff, .cannotFindHost, .cannotConnectToHost, .timedOut,
    ]
}
