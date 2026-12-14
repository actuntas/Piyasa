//
//  MarketView.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

struct MarketView: View {
    @Environment(AppContainer.self) private var container
    @State private var timeframe: Timeframe = .intraday

    private var market: MarketStore { container.market }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    AssetStrip()
                    let entry = market.selected
                    HeroCard(entry: entry, timeframe: $timeframe)
                    if let analysis = entry.analysis, let price = entry.price {
                        LevelsCard(entry: entry, analysis: analysis, price: price)
                        StatsGrid(asset: entry.asset, analysis: analysis, price: price)
                        DerivativesCard(derivatives: entry.derivatives)
                        OrderBookCard(entry: entry, price: price)
                    }
                    Text("Veriler Binance'ten canlı alınır. Yatırım tavsiyesi değildir.")
                        .font(.caption)
                        .foregroundStyle(PiyasaColor.textTertiary)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .animation(.snappy, value: market.selectedSymbol)
            }
            .scrollIndicators(.hidden)
            .background { AmbientBackground() }
            .navigationTitle("Piyasa")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    LiveBadge(isLive: market.isLive, isOffline: market.isOffline)
                }
            }
            .refreshable { await market.refresh() }
        }
    }
}

private struct LiveBadge: View {
    let isLive: Bool
    let isOffline: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "circle.fill")
                .font(.system(size: 7))
                .foregroundStyle(isLive ? PiyasaColor.up : isOffline ? PiyasaColor.down : PiyasaColor.textTertiary)
                .symbolEffect(.pulse, isActive: isLive)
            (isLive ? Text("Canlı") : isOffline ? Text("Bağlantı yok") : Text("Bağlanıyor"))
                .font(.subheadline.weight(.medium))
        }
        .padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
    }
}
