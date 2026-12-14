//
//  RootView.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

struct RootView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var container = container
        TabView(selection: $container.tab) {
            Tab("Piyasa", systemImage: "chart.xyaxis.line", value: AppTab.market) {
                MarketView()
            }
            Tab("Alarmlar", systemImage: "bell", value: AppTab.alerts) {
                AlertsView()
            }
            .badge(container.alerts.unread)
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .overlay(alignment: .top) {
            AlertToast()
        }
        .onChange(of: container.tab, initial: true) { _, tab in
            container.alerts.isViewingAlerts = tab == .alerts
            if tab == .alerts {
                container.alerts.unread = 0
                container.alerts.toast = nil
            }
        }
        .onOpenURL { url in
            // piyasa://asset/BTCUSDT from the widget
            guard url.scheme == "piyasa" else { return }
            if url.host() == "asset", let symbol = url.pathComponents.last, symbol != "/" {
                container.show(symbol)
            } else {
                container.tab = .market
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active: container.market.start()
            case .background: container.market.stop()
            default: break
            }
        }
    }
}

#Preview {
    RootView()
        .environment(AppContainer())
}
