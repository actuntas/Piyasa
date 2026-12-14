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
    @ObservationIgnored private var memory: [String: SymbolMemory] = [:]
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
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

        let now = Date.now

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
                    ? String(localized: "\(code) \(shown) direncini yukarı kırdı")
                    : String(localized: "\(code) \(shown) desteğini aşağı kırdı"),
                 body: String(localized: "Fiyat şu an \(p(price)).") + " " + (up
                    ? String(localized: "Gün bu seviyenin üzerinde kapanırsa yükselişin devam etme ihtimali artar.")
                    : String(localized: "Gün bu seviyenin altında kapanırsa düşüşün devam etme ihtimali artar.")))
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
                fire(.approach, levelKey, severity: .medium, asset: asset,
                     title: isResistance
                        ? String(localized: "\(asset.code) dirence yaklaştı")
                        : String(localized: "\(asset.code) desteğe yaklaştı"),
                     body: isResistance
                        ? String(localized: "Fiyat \(current), direnç \(levelPrice). Arada \(gap) var. Burada satış gelip fiyat geri dönebilir ya da seviye kırılabilir.")
                        : String(localized: "Fiyat \(current), destek \(levelPrice). Arada \(gap) var. Burada alım gelip fiyat toparlanabilir ya da seviye kırılabilir."))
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
                        ? String(localized: "\(asset.code) \(minutes) dakikada \(pct) yükseldi")
                        : String(localized: "\(asset.code) \(minutes) dakikada \(pct) düştü"),
                     body: "\(p(first.price)) → \(p(price)). " + String(localized: "Bu varlık için normalden hızlı bir hareket."))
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
                        ? String(localized: "\(asset.code) vadelide düşüş beklentisi ağır bastı")
                        : String(localized: "\(asset.code) vadelide yükseliş beklentisi ağır bastı"),
                     body: sign < 0
                        ? String(localized: "Fonlama negatife döndü: vadelide düşüşe oynayanlar (short) artık yükselişe oynayanlara ödeme yapıyor. Kalabalık short tarafı ani yükselişlerle sıkışabilir.")
                        : String(localized: "Fonlama pozitife döndü: vadelide yükselişe oynayanlar (long) artık düşüşe oynayanlara ödeme yapıyor. Kalabalık long tarafı ani düşüşlerde zorlanabilir."))
            }
            if sign != 0 { s.funding = sign } else if s.funding == nil { s.funding = 0 }
        }

        guard let rsi = a.rsiDaily else { return }
        let zone = rsi < 30 ? "low" : rsi > 70 ? "high" : "mid"
        if let prev = s.rsiZone, prev != zone, zone != "mid" {
            let value = Format.number(rsi, 0)
            fire(.rsi, "\(asset.symbol):\(zone)", severity: .medium, asset: asset,
                 title: zone == "low"
                    ? String(localized: "\(asset.code) aşırı satım bölgesinde (RSI \(value))")
                    : String(localized: "\(asset.code) aşırı alım bölgesinde (RSI \(value))"),
                 body: zone == "low"
                    ? String(localized: "Fiyat kısa sürede çok düştü, tepki yükselişi gelebilir. Tek başına dönüş sinyali değildir.")
                    : String(localized: "Fiyat kısa sürede çok yükseldi, geri çekilme gelebilir. Tek başına dönüş sinyali değildir."))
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
            let index = track(level, symbol: asset.symbol, atr: a.atr, now: .now, claimed: &claimed, in: &s)
            guard let wall = walls.wall(near: level, kind: kind) else { continue }
            let levelKey = s.levels[index].key
            let isResistance = kind == .resistance
            let code = asset.code, levelPrice = Format.price(level.price, asset.decimals)
            let usd = Format.usd(wall.usd), multiple = Format.number(wall.multiple, 1)
            fire(.wall, levelKey, severity: .info, asset: asset,
                 title: isResistance
                    ? String(localized: "\(code) \(levelPrice) direncinde büyük satış emri")
                    : String(localized: "\(code) \(levelPrice) desteğinde büyük alış emri"),
                 body: isResistance
                    ? String(localized: "Bu seviyede \(usd) satış emri bekliyor, normalin \(multiple) katı. Direnç güçlenmiş olabilir.")
                    : String(localized: "Bu seviyede \(usd) alış emri bekliyor, normalin \(multiple) katı. Destek güçlenmiş olabilir."))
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

    private func fire(_ kind: AlertRecord.Kind, _ key: String, severity: AlertRecord.Severity, asset: Asset, title: String, body: String) {
        let now = Date.now
        let fullKey = "\(kind.rawValue):\(key)"
        if let last = fired[fullKey], now.timeIntervalSince(last) < kind.cooldown { return }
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
        let encoder = JSONEncoder()
        defaults.set(try? encoder.encode(history), forKey: Keys.history)
        defaults.set(try? encoder.encode(fired), forKey: Keys.fired)
    }
}
