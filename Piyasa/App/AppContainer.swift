//
//  AppContainer.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

enum AppTab: Hashable {
    case market
    case alerts
}

/// Composition root: everything long-lived is built here and injected.
@Observable
final class AppContainer {
    let alerts: AlertCenter
    let market: MarketStore
    var tab: AppTab = .market

    init(client: BinanceClient = BinanceClient(), defaults: UserDefaults = .standard) {
        alerts = AlertCenter(defaults: defaults)
        market = MarketStore(client: client, alerts: alerts)
        #if DEBUG
        // Lets screenshot runs open straight onto the alerts tab.
        if ProcessInfo.processInfo.arguments.contains("-openAlerts") { tab = .alerts }
        #endif
    }

    /// Opens an asset on the market tab, from an alert or the proximity list.
    func show(_ symbol: String) {
        market.select(symbol)
        tab = .market
    }
}
