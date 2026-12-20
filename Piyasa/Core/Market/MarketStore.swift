//
//  MarketStore.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation
import os
import WidgetKit

@Observable
final class MarketStore {
    private static let refreshInterval: TimeInterval = 5 * 60
    private static let log = Logger(subsystem: "com.actuntas.piyasa", category: "market")
    private static let depthInterval: Duration = .seconds(60)
    private static let selectedKey = "market.selected.v1"

    let entries: [MarketEntry]
    private(set) var selectedSymbol: String
    private(set) var connected: Set<Asset.Market> = []
    private(set) var isRefreshing = false

    @ObservationIgnored private let client: BinanceClient
    @ObservationIgnored private let alerts: AlertCenter
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var nextRefresh = Date.distantPast
    @ObservationIgnored private var failedRefreshes = 0
    @ObservationIgnored private var fundingIntervals: [String: Int]?

    init(client: BinanceClient, alerts: AlertCenter, assets: [Asset] = Asset.all) {
        self.client = client
        self.alerts = alerts
        entries = assets.map(MarketEntry.init)
        // Opens on the asset that was selected last time.
        let saved = UserDefaults.standard.string(forKey: Self.selectedKey)
        selectedSymbol = assets.first { $0.symbol == saved }?.symbol ?? assets[0].symbol
    }

    var selected: MarketEntry { entry(for: selectedSymbol) ?? entries[0] }
    var isLive: Bool { connected.count == Set(entries.map(\.asset.market)).count }
    /// Not live, and the last attempt to load data failed.
    var isOffline: Bool { !isLive && entries.contains { $0.loadError != nil } }

    func entry(for symbol: String) -> MarketEntry? {
        entries.first { $0.asset.symbol == symbol }
    }

    func select(_ symbol: String) {
        guard symbol != selectedSymbol, entry(for: symbol) != nil else { return }
        selectedSymbol = symbol
        UserDefaults.standard.set(symbol, forKey: Self.selectedKey)
        Task { await refreshDepth() }
    }

    // MARK: - Lifecycle

    /// Runs while the app is in the foreground; iOS would suspend the sockets anyway.
    func start() {
        guard tasks.isEmpty else { return }
        for market in Set(entries.map(\.asset.market)) {
            let symbols = entries.filter { $0.asset.market == market }.map(\.asset.symbol)
            let stream = TickerStream(market: market, symbols: symbols)
            tasks.append(Task { [weak self] in
                for await event in stream.events() {
                    self?.handle(event, market: market)
                }
            })
        }
        tasks.append(Task { [weak self] in
            while !Task.isCancelled {
                if let self, Date.now >= self.nextRefresh { await self.refresh() }
                try? await Task.sleep(for: .seconds(5))
            }
        })
        tasks.append(Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.depthInterval)
                await self?.refreshDepth()
            }
        })
    }

    func stop() {
        tasks.forEach { $0.cancel() }
        tasks.removeAll()
        connected.removeAll()
    }

    // MARK: - Live feed

    private func handle(_ event: TickerStream.Event, market: Asset.Market) {
        switch event {
        case .connected(let isOn):
            if isOn { connected.insert(market) } else { connected.remove(market) }
        case .ticker(let ticker):
            guard let entry = entry(for: ticker.symbol) else { return }
            // Binance resends the ticker every second when only the volume moved. Observation
            // notifies on every write, equal or not, so unchanged values aren't written: that
            // spares the chart and sparklines a redraw for nearly half the messages.
            if entry.change24h != ticker.changePct { entry.change24h = ticker.changePct }
            if entry.livePrice != ticker.price { entry.livePrice = ticker.price }
            // A refresh replaces the candles with a snapshot that may close elsewhere, so this
            // compares with the candles themselves rather than with the last live price.
            if let candles = entry.candles,
               candles.daily.last?.close != ticker.price || candles.intraday.last?.close != ticker.price {
                entry.candles?.apply(livePrice: ticker.price)
            }
            // Every tick still goes to the alerts, which observe nothing: the sharp-move window
            // needs the flat samples as its baseline, and new levels from a refresh are checked
            // against the current price right away.
            alerts.onPrice(entry)
        }
    }

    // MARK: - Data refresh

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        // Binance shortens funding periods in volatile markets, so this is refetched every time,
        // alongside the loads rather than before them.
        async let intervals = try? client.fundingIntervals()
        let succeeded = await withTaskGroup(of: Bool.self) { group in
            for entry in entries {
                group.addTask { await self.load(entry) }
            }
            var all = true
            for await ok in group { all = all && ok }
            return all
        }
        if let fresh = await intervals {
            fundingIntervals = fresh
            for entry in entries { entry.derivatives?.fundingIntervalHours = fresh[entry.id] ?? 8 }
        }
        // Failures retry sooner, backing off from 15 seconds up to the normal interval.
        failedRefreshes = succeeded ? 0 : failedRefreshes + 1
        let wait = succeeded ? Self.refreshInterval : min(15 * pow(2, Double(failedRefreshes - 1)), Self.refreshInterval)
        nextRefresh = .now.addingTimeInterval(wait)
        updateWidget()
        if selected.walls == nil { await refreshDepth() }
    }

    /// Tries again right away, from the error card's button.
    func retry() async {
        failedRefreshes = 0
        await refresh()
    }

    /// Hands the widget the latest prices and nearest strong levels.
    private func updateWidget() {
        var items: [String: WidgetSnapshot.Item] = [:]
        for entry in entries {
            guard let price = entry.price else { continue }
            let strong = AlertCenter.Rules.strongLevel
            items[entry.id] = WidgetSnapshot.Item(
                price: price,
                change: entry.change24h,
                support: entry.analysis?.support.first { $0.strength >= strong }?.price,
                resistance: entry.analysis?.resistance.first { $0.strength >= strong }?.price
            )
        }
        WidgetSnapshot(items: items, updatedAt: .now).save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func load(_ entry: MarketEntry) async -> Bool {
        let asset = entry.asset
        do {
            async let candles = client.candles(for: asset)
            async let derivatives = client.derivatives(
                symbol: asset.symbol, fundingIntervalHours: fundingIntervals?[asset.symbol] ?? 8
            )
            async let ticker = client.ticker(for: asset)
            let (c, d, t) = try await (candles, derivatives, ticker)

            if entry.livePrice == nil { entry.livePrice = t.price }
            if entry.change24h == nil { entry.change24h = t.changePct }
            entry.candles = c
            entry.derivatives = d
            entry.analysis = Analyzer.analyze(daily: c.daily, intraday: c.intraday, price: entry.livePrice ?? t.price)
            entry.loadError = nil
            alerts.onRefresh(entry)
            return true
        } catch {
            entry.loadError = LoadError(error)
            Self.log.error("Failed to load \(asset.symbol, privacy: .public): \(error)")
            return false
        }
    }

    func refreshDepth() async {
        let entry = selected
        guard let analysis = entry.analysis, let price = entry.price else { return }
        do {
            let book = try await client.depth(for: entry.asset)
            entry.walls = WallFinder.find(in: book, price: price, atr: analysis.atr)
            entry.depthFailed = false
            alerts.onWalls(entry)
        } catch {
            entry.depthFailed = true
            Self.log.error("Depth failed for \(entry.asset.symbol, privacy: .public): \(error)")
        }
    }
}
