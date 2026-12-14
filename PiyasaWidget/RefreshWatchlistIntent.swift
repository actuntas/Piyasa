//
//  RefreshWatchlistIntent.swift
//  PiyasaWidget
//
//  Created by Can Tuntaş on 14.12.2026.
//

import AppIntents
import WidgetKit

/// Runs when the widget's refresh button is tapped. WidgetKit reloads the
/// timeline after it returns, and the reload fetches fresh tickers.
nonisolated struct RefreshWatchlistIntent: AppIntent {
    static let title: LocalizedStringResource = "Fiyatları yenile"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        .result()
    }
}
