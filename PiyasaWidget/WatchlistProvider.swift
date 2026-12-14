//
//  WatchlistProvider.swift
//  PiyasaWidget
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation
import WidgetKit

nonisolated struct WatchlistEntry: TimelineEntry, Sendable {
    struct Row: Identifiable, Sendable {
        let asset: Asset
        let price: Double?
        let change: Double?
        let support: Double?
        let resistance: Double?

        var id: String { asset.symbol }
    }

    let date: Date
    let rows: [Row]

    static let sample = WatchlistEntry(date: .now, rows: [
        Row(asset: Asset.all[0], price: 46_835, change: -1.68, support: 45_120, resistance: 48_900),
        Row(asset: Asset.all[1], price: 1_449.57, change: -1.63, support: 1_402.3, resistance: 1_512.8),
        Row(asset: Asset.all[5], price: 2_653.4, change: 0.42, support: 2_610.0, resistance: 2_700.5),
    ])
}

/// Fetches fresh tickers for the assets whose alerts are on; levels come from
/// the app's last snapshot, since computing them needs a year of candles.
nonisolated struct WatchlistProvider: TimelineProvider {
    private static let refresh: TimeInterval = 15 * 60

    func placeholder(in context: Context) -> WatchlistEntry {
        .sample
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (WatchlistEntry) -> Void) {
        if context.isPreview {
            completion(.sample)
            return
        }
        Task { completion(await Self.load()) }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<WatchlistEntry>) -> Void) {
        Task {
            let entry = await Self.load()
            completion(Timeline(entries: [entry], policy: .after(entry.date.addingTimeInterval(Self.refresh))))
        }
    }

    private static func load() async -> WatchlistEntry {
        let muted = MutedAssets.load()
        let watched = Asset.all.filter { !muted.contains($0.symbol) }
        let snapshot = WidgetSnapshot.load()
        let client = BinanceClient()

        let tickers = await withTaskGroup(of: (String, Double, Double)?.self) { group in
            for asset in watched {
                group.addTask {
                    guard let t = try? await client.ticker(for: asset) else { return nil }
                    return (asset.symbol, t.price, t.changePct)
                }
            }
            var out: [String: (price: Double, change: Double)] = [:]
            for await result in group {
                if let (symbol, price, change) = result { out[symbol] = (price, change) }
            }
            return out
        }

        let rows = watched.map { asset in
            let cached = snapshot?.items[asset.symbol]
            let live = tickers[asset.symbol]
            return WatchlistEntry.Row(
                asset: asset,
                price: live?.price ?? cached?.price,
                change: live?.change ?? cached?.change,
                support: cached?.support,
                resistance: cached?.resistance
            )
        }
        return WatchlistEntry(date: .now, rows: rows)
    }
}
