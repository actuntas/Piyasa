//
//  MarketStore.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation
import WidgetKit

@Observable
final class MarketStore {
    private static let refreshInterval: TimeInterval = 5 * 60
    private static let depthInterval: Duration = .seconds(60)
    private static let selectedKey = "market.selected.v1"

    let entries: [MarketEntry]
    private(set) var selectedSymbol: String
    private(set) var connected: Set<Asset.Market> = []
    private(set) var isRefreshing = false

    @ObservationIgnored private let client: BinanceClient
    @ObservationIgnored private let alerts: AlertCenter
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var lastRefresh: Date?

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
                if let self, self.isStale { await self.refresh() }
                try? await Task.sleep(for: .seconds(30))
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

    private var isStale: Bool {
        guard let lastRefresh else { return true }
        return Date.now.timeIntervalSince(lastRefresh) >= Self.refreshInterval
    }

    // MARK: - Live feed

    private func handle(_ event: TickerStream.Event, market: Asset.Market) {
        switch event {
        case .connected(let isOn):
            if isOn { connected.insert(market) } else { connected.remove(market) }
        case .ticker(let ticker):
            guard let entry = entry(for: ticker.symbol) else { return }
            entry.livePrice = ticker.price
            entry.change24h = ticker.changePct
            entry.candles?.apply(livePrice: ticker.price)
            alerts.onPrice(entry)
        }
    }

    // MARK: - Data refresh

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        await withTaskGroup(of: Void.self) { group in
            for entry in entries {
                group.addTask { await self.load(entry) }
            }
        }
        lastRefresh = .now
        updateWidget()
        if selected.walls == nil { await refreshDepth() }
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

    private func load(_ entry: MarketEntry) async {
        let asset = entry.asset
        do {
            async let candles = client.candles(for: asset)
            async let derivatives = client.derivatives(symbol: asset.symbol)
            async let ticker = client.ticker(for: asset)
            let (c, d, t) = try await (candles, derivatives, ticker)

            if entry.livePrice == nil { entry.livePrice = t.price }
            if entry.change24h == nil { entry.change24h = t.changePct }
            entry.candles = c
            entry.derivatives = d
            entry.analysis = Analyzer.analyze(daily: c.daily, intraday: c.intraday, price: entry.livePrice ?? t.price)
            alerts.onRefresh(entry)
        } catch {
            print("Failed to load \(asset.symbol): \(error)")
        }
    }

    func refreshDepth() async {
        let entry = selected
        guard let analysis = entry.analysis, let price = entry.price else { return }
        do {
            let book = try await client.depth(for: entry.asset)
            entry.walls = WallFinder.find(in: book, price: price, atr: analysis.atr)
            alerts.onWalls(entry)
        } catch {
            print("Depth failed for \(entry.asset.symbol): \(error)")
        }
    }
}
