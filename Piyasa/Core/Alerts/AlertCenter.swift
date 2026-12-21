//
//  AlertCenter.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation
import WidgetKit

/// Detects level approaches and breaks, sharp moves, funding flips, RSI extremes
/// and order book walls, and keeps the alert history.
@Observable
final class AlertCenter {
    enum Rules {
        static let approachAtr = 0.25
        static let breakAtr = 0.15
        static let sharpMoveAtr = 0.35
        static let sharpMoveWindow: TimeInterval = 15 * 60
        static let fundingFlipMinPct = 0.002
        static let strongLevel = 2.5
        /// Levels within this many ATRs of each other across refreshes count as the same level.
        static let sameLevelAtr = 0.3
        /// A level missing from the analysis this long is forgotten. Longer than a refresh,
        /// because the analysis leaves out levels the price is sitting on.
        static let levelMemory: TimeInterval = 15 * 60
        static let historyLimit = 60
    }

    private enum Keys {
        static let history = "alerts.history.v1"
        static let fired = "alerts.fired.v1"
    }

    /// A level followed across data refreshes, whose computed price drifts a little each time.
    private struct TrackedLevel {
        let key: String
        var price: Double
        /// The side of the level the price was last clearly on: 1 above, -1 below.
        var side: Double?
        var lastSeen: Date
    }

    private struct SymbolMemory {
        var levels: [TrackedLevel] = []
        var prices: [(time: Date, price: Double)] = []
        var funding: Double?
        var rsiZone: String?
    }

    private(set) var history: [AlertRecord]
    private(set) var muted: Set<String>
    var unread = 0
    var toast: AlertRecord?
    /// The alerts screen lists new alerts itself, so it gets no toast or badge.
    var isViewingAlerts = false

    @ObservationIgnored private var fired: [String: Date]
    @ObservationIgnored private var firedSavedAt: Date = .distantPast
    @ObservationIgnored private var memory: [String: SymbolMemory] = [:]
    @ObservationIgnored private let defaults: UserDefaults
    /// Injected so tests can step through time.
    @ObservationIgnored private let clock: () -> Date

    init(defaults: UserDefaults = .standard, clock: @escaping () -> Date = { .now }) {
        self.defaults = defaults
        self.clock = clock
        let decoder = JSONDecoder()
        history = defaults.data(forKey: Keys.history).flatMap { try? decoder.decode([AlertRecord].self, from: $0) } ?? []
        fired = defaults.data(forKey: Keys.fired).flatMap { try? decoder.decode([String: Date].self, from: $0) } ?? [:]
        muted = MutedAssets.load()
    }

    var visibleHistory: [AlertRecord] {
        history.filter { !muted.contains($0.symbol) }
    }

    // MARK: - Muting

    func isMuted(_ symbol: String) -> Bool {
        muted.contains(symbol)
    }

    func toggleMute(_ symbol: String) {
        if muted.contains(symbol) { muted.remove(symbol) } else { muted.insert(symbol) }
        saveMuted()
    }

    func setMuted(_ symbols: Set<String>) {
        muted = symbols
        saveMuted()
    }

    private func saveMuted() {
        MutedAssets.save(muted)
        WidgetCenter.shared.reloadAllTimelines()
        if let toast, muted.contains(toast.symbol) { self.toast = nil }
    }

    func clearHistory() {
        history.removeAll()
        save()
    }

    // MARK: - Rules

    private func strongLevels(_ a: Analysis) -> [(level: Level, kind: LevelKind)] {
        a.resistance.filter { $0.strength >= Rules.strongLevel }.map { ($0, .resistance) }
            + a.support.filter { $0.strength >= Rules.strongLevel }.map { ($0, .support) }
    }

    private func key(_ symbol: String, _ price: Double) -> String {
        "\(symbol):\(String(format: "%.5g", price))"
    }

    /// Finds the tracked level for `level`, or starts tracking it. Each tracked level is
    /// claimed by at most one level per pass, so two nearby levels never share state.
    /// A new level reuses the key of a recent alert at nearly the same price, so cooldowns
    /// survive relaunches.
    private func track(_ level: Level, symbol: String, atr: Double, now: Date,
                       claimed: inout Set<Int>, in s: inout SymbolMemory) -> Int {
        let tolerance = atr * Rules.sameLevelAtr
        let prices = s.levels.map(\.price)
        let distance = { (i: Int) in abs(prices[i] - level.price) }
        if let index = s.levels.indices
            .filter({ !claimed.contains($0) && distance($0) <= tolerance })
            .min(by: { distance($0) < distance($1) }) {
            s.levels[index].price = level.price
            s.levels[index].lastSeen = now
            claimed.insert(index)
            return index
        }
        let taken = Set(s.levels.map(\.key))
        let recent = fired.keys.compactMap { full -> (key: String, price: Double)? in
            let parts = full.split(separator: ":")
            guard parts.count >= 3, parts[1] == symbol, let price = Double(parts[2]) else { return nil }
            let key = "\(parts[1]):\(parts[2])"
            return taken.contains(key) ? nil : (key, price)
        }
        let reused = recent
            .filter { abs($0.price - level.price) <= tolerance }
            .min { abs($0.price - level.price) < abs($1.price - level.price) }?.key
        s.levels.append(TrackedLevel(key: reused ?? key(symbol, level.price), price: level.price, lastSeen: now))
        claimed.insert(s.levels.count - 1)
        return s.levels.count - 1
    }

    /// Price-driven rules, run on every tick.
    func onPrice(_ entry: MarketEntry) {
        guard let a = entry.analysis, let price = entry.livePrice, price.isFinite else { return }
        let asset = entry.asset
        var s = memory[asset.symbol, default: SymbolMemory()]
        defer { memory[asset.symbol] = s }
        let p = { Format.price($0, asset.decimals) }

        let now = clock()

        /// Inside the band around a level its side stays as it was, so the price has to clear
        /// the band on the other side to count as a break, however slowly it gets there.
        /// Breaking upward goes through resistance and downward through support, whatever the
        /// level is classed as now. Each direction has its own cooldown, so a failed breakout
        /// is reported too.
        func checkBreak(_ index: Int) -> Bool {
            let levelPrice = s.levels[index].price, distance = price - levelPrice
            guard abs(distance) >= a.atr * Rules.breakAtr else { return false }
            let side: Double = distance > 0 ? 1 : -1
            let broke = s.levels[index].side.map { $0 != side } ?? false
            s.levels[index].side = side
            guard broke else { return false }
            let up = side > 0
            let code = asset.code, shown = p(levelPrice)
            fire(.break, "\(s.levels[index].key):\(up ? "up" : "down")", severity: .high, asset: asset,
                 title: up
                    ? String(localized: "\(code) broke above \(shown) resistance")
                    : String(localized: "\(code) broke below \(shown) support"),
                 body: String(localized: "The price is now \(p(price)).") + " " + (up
                    ? String(localized: "If the day closes above this level, the rally is more likely to continue.")
                    : String(localized: "If the day closes below this level, the decline is more likely to continue.")))
            return true
        }

        var claimed: Set<Int> = []
        for (level, kind) in strongLevels(a) {
            let index = track(level, symbol: asset.symbol, atr: a.atr, now: now, claimed: &claimed, in: &s)
            let levelKey = s.levels[index].key
            let distance = price - level.price
            let isResistance = kind == .resistance

            if checkBreak(index) {
                continue
            } else if abs(distance) <= a.atr * Rules.approachAtr, isResistance ? distance < 0 : distance > 0 {
                let gap = Format.share(abs(level.price / price - 1), 1)
                let current = p(price), levelPrice = p(level.price)
                fire(.approach, levelKey, severity: .medium, asset: asset, ongoing: true,
                     title: isResistance
                        ? String(localized: "\(asset.code) is nearing resistance")
                        : String(localized: "\(asset.code) is nearing support"),
                     body: isResistance
                        ? String(localized: "Price \(current), resistance \(levelPrice), \(gap) apart. Sellers may step in here and push the price back, or the level may break.")
                        : String(localized: "Price \(current), support \(levelPrice), \(gap) apart. Buyers may step in here and lift the price, or the level may break."))
            }
        }
        // Levels left out of this analysis, usually because the price is sitting on them,
        // are still watched for a break until they're forgotten.
        for index in s.levels.indices where !claimed.contains(index) {
            _ = checkBreak(index)
        }
        s.levels.removeAll { now.timeIntervalSince($0.lastSeen) > Rules.levelMemory }

        // Sharp move over the rolling window
        s.prices.append((now, price))
        s.prices.removeAll { now.timeIntervalSince($0.time) > Rules.sharpMoveWindow }
        if let first = s.prices.first, now.timeIntervalSince(first.time) > Rules.sharpMoveWindow * 0.5 {
            let move = price - first.price
            if abs(move) >= a.atr * Rules.sharpMoveAtr {
                let minutes = Int((now.timeIntervalSince(first.time) / 60).rounded())
                let pct = Format.share(abs(price / first.price - 1), 1)
                fire(.move, asset.symbol, severity: .medium, asset: asset,
                     title: move > 0
                        ? String(localized: "\(asset.code) rose \(pct) in \(minutes) min")
                        : String(localized: "\(asset.code) fell \(pct) in \(minutes) min"),
                     body: "\(p(first.price)) → \(p(price)). " + String(localized: "An unusually fast move for this asset."))
            }
        }
    }

    /// Funding and RSI rules, run after every data refresh.
    func onRefresh(_ entry: MarketEntry) {
        guard let a = entry.analysis else { return }
        let asset = entry.asset
        var s = memory[asset.symbol, default: SymbolMemory()]
        defer { memory[asset.symbol] = s }

        if let d = entry.derivatives, let funding = d.fundingPct, funding.isFinite {
            // The threshold is per 8 hours; shorter funding periods carry proportionally less.
            let threshold = Rules.fundingFlipMinPct * Double(d.fundingIntervalHours) / 8
            let sign: Double = abs(funding) < threshold ? 0 : (funding > 0 ? 1 : -1)
            if let prev = s.funding, prev != 0, sign != 0, sign != prev {
                fire(.funding, asset.symbol, severity: .medium, asset: asset,
                     title: sign < 0
                        ? String(localized: "\(asset.code): futures traders now lean bearish")
                        : String(localized: "\(asset.code): futures traders now lean bullish"),
                     body: sign < 0
                        ? String(localized: "Funding turned negative: in futures, those betting on a fall (shorts) now pay those betting on a rise. A crowded short side can get squeezed by sudden rallies.")
                        : String(localized: "Funding turned positive: in futures, those betting on a rise (longs) now pay those betting on a fall. A crowded long side can struggle in sudden drops."))
            }
            if sign != 0 { s.funding = sign } else if s.funding == nil { s.funding = 0 }
        }

        guard let rsi = a.rsiDaily else { return }
        let zone = rsi < 30 ? "low" : rsi > 70 ? "high" : "mid"
        if let prev = s.rsiZone, prev != zone, zone != "mid" {
            let value = Format.number(rsi, 0)
            fire(.rsi, "\(asset.symbol):\(zone)", severity: .medium, asset: asset,
                 title: zone == "low"
                    ? String(localized: "\(asset.code) is oversold (RSI \(value))")
                    : String(localized: "\(asset.code) is overbought (RSI \(value))"),
                 body: zone == "low"
                    ? String(localized: "The price fell a lot in a short time; a relief bounce may follow. On its own this is not a reversal signal.")
                    : String(localized: "The price rose a lot in a short time; a pullback may follow. On its own this is not a reversal signal."))
        }
        s.rsiZone = zone
    }

    func onWalls(_ entry: MarketEntry) {
        guard let a = entry.analysis, let walls = entry.walls else { return }
        let asset = entry.asset
        var s = memory[asset.symbol, default: SymbolMemory()]
        defer { memory[asset.symbol] = s }
        var claimed: Set<Int> = []
        for (level, kind) in strongLevels(a) {
            let index = track(level, symbol: asset.symbol, atr: a.atr, now: clock(), claimed: &claimed, in: &s)
            guard let wall = walls.wall(near: level, kind: kind) else { continue }
            let levelKey = s.levels[index].key
            let isResistance = kind == .resistance
            let code = asset.code, levelPrice = Format.price(level.price, asset.decimals)
            let usd = Format.usd(wall.usd), multiple = Format.number(wall.multiple, 1)
            fire(.wall, levelKey, severity: .info, asset: asset, ongoing: true,
                 title: isResistance
                    ? String(localized: "\(code): large sell order at \(levelPrice) resistance")
                    : String(localized: "\(code): large buy order at \(levelPrice) support"),
                 body: isResistance
                    ? String(localized: "\(usd) in sell orders are waiting at this level, \(multiple)× the usual. Resistance may have strengthened.")
                    : String(localized: "\(usd) in buy orders are waiting at this level, \(multiple)× the usual. Support may have strengthened."))
        }
    }

    // MARK: - Proximity

    func watchlist(_ entries: [MarketEntry]) -> [WatchItem] {
        entries.compactMap { entry in
            guard let a = entry.analysis, let price = entry.price, price.isFinite else { return nil }
            let res = a.resistance.first { $0.strength >= Rules.strongLevel }
            let sup = a.support.first { $0.strength >= Rules.strongLevel }
            let distance = { (l: Level?) in l.map { abs($0.price - price) / a.atr } }
            return WatchItem(entry: entry, price: price, resistance: res, support: sup,
                             resistanceAtr: distance(res), supportAtr: distance(sup))
        }
    }

    // MARK: - Firing

    /// An `ongoing` alert reports a state rather than an event, such as a wall sitting at a level
    /// or the price hovering near one. While the state holds its cooldown starts over, so it
    /// fires again only after the state has been gone for a whole cooldown, not every time
    /// the cooldown runs out.
    private func fire(_ kind: AlertRecord.Kind, _ key: String, severity: AlertRecord.Severity, asset: Asset,
                      ongoing: Bool = false, title: String, body: String) {
        let now = clock()
        let fullKey = "\(kind.rawValue):\(key)"
        if let last = fired[fullKey], now.timeIntervalSince(last) < kind.cooldown {
            if ongoing {
                fired[fullKey] = now
                // Approaches renew on every tick, so the renewal is written out at most once a minute.
                if now.timeIntervalSince(firedSavedAt) >= 60 { saveFired(now) }
            }
            return
        }
        fired[fullKey] = now
        fired = fired.filter { now.timeIntervalSince($0.value) <= 24 * 3600 }

        let record = AlertRecord(
            id: "\(fullKey):\(now.timeIntervalSince1970)", kind: kind, severity: severity,
            symbol: asset.symbol, code: asset.code, title: title, body: body, time: now
        )
        history.insert(record, at: 0)
        if history.count > Rules.historyLimit { history.removeLast(history.count - Rules.historyLimit) }
        save()

        guard !muted.contains(asset.symbol), !isViewingAlerts else { return }
        unread += 1
        toast = record
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(history), forKey: Keys.history)
        saveFired(clock())
    }

    private func saveFired(_ now: Date) {
        defaults.set(try? JSONEncoder().encode(fired), forKey: Keys.fired)
        firedSavedAt = now
    }
}
