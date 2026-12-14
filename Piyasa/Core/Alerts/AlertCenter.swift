//
//  AlertCenter.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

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
        static let historyLimit = 60
    }

    private enum Keys {
        static let history = "alerts.history.v1"
        static let fired = "alerts.fired.v1"
        static let muted = "alerts.muted.v1"
    }

    private struct SymbolMemory {
        var sides: [String: Double] = [:]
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
        muted = Set(defaults.stringArray(forKey: Keys.muted) ?? [])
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
        defaults.set(muted.sorted(), forKey: Keys.muted)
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

    /// Price-driven rules, run on every tick.
    func onPrice(_ entry: MarketEntry) {
        guard let a = entry.analysis, let price = entry.livePrice, price.isFinite else { return }
        let asset = entry.asset
        var s = memory[asset.symbol, default: SymbolMemory()]
        defer { memory[asset.symbol] = s }
        let p = { Format.price($0, asset.decimals) }

        for (level, kind) in strongLevels(a) {
            let levelKey = key(asset.symbol, level.price)
            let distance = price - level.price
            let side: Double = distance > 0 ? 1 : distance < 0 ? -1 : 0
            let prevSide = s.sides[levelKey]
            s.sides[levelKey] = side

            let isResistance = kind == .resistance
            if let prevSide, prevSide != side, abs(distance) >= a.atr * Rules.breakAtr {
                let up = side > 0
                fire(.break, levelKey, severity: .high, asset: asset,
                     title: "\(asset.code) \(p(level.price)) \(isResistance ? "direncini" : "desteğini") \(up ? "yukarı" : "aşağı") kırdı",
                     body: "Fiyat şu an \(p(price)). " + (up
                        ? "Gün bu seviyenin üzerinde kapanırsa yükselişin devam etme ihtimali artar."
                        : "Gün bu seviyenin altında kapanırsa düşüşün devam etme ihtimali artar."))
            } else if abs(distance) <= a.atr * Rules.approachAtr {
                let gap = Format.number(abs(level.price / price - 1) * 100, 1)
                fire(.approach, levelKey, severity: .medium, asset: asset,
                     title: "\(asset.code) \(isResistance ? "dirence" : "desteğe") yaklaştı",
                     body: "Fiyat \(p(price)), \(isResistance ? "direnç" : "destek") \(p(level.price)). Arada %\(gap) var. " + (isResistance
                        ? "Burada satış gelip fiyat geri dönebilir ya da seviye kırılabilir."
                        : "Burada alım gelip fiyat toparlanabilir ya da seviye kırılabilir."))
            }
        }

        // Sharp move over the rolling window
        let now = Date.now
        s.prices.append((now, price))
        s.prices.removeAll { now.timeIntervalSince($0.time) > Rules.sharpMoveWindow }
        if let first = s.prices.first, now.timeIntervalSince(first.time) > Rules.sharpMoveWindow * 0.5 {
            let move = price - first.price
            if abs(move) >= a.atr * Rules.sharpMoveAtr {
                let minutes = Int((now.timeIntervalSince(first.time) / 60).rounded())
                let pct = Format.number(abs(price / first.price - 1) * 100, 1)
                fire(.move, asset.symbol, severity: .medium, asset: asset,
                     title: "\(asset.code) \(minutes) dakikada %\(pct) \(move > 0 ? "yükseldi" : "düştü")",
                     body: "\(p(first.price)) → \(p(price)). Bu varlık için normalden hızlı bir hareket.")
            }
        }
    }

    /// Funding and RSI rules, run after every data refresh.
    func onRefresh(_ entry: MarketEntry) {
        guard let a = entry.analysis else { return }
        let asset = entry.asset
        var s = memory[asset.symbol, default: SymbolMemory()]
        defer { memory[asset.symbol] = s }

        if let funding = entry.derivatives?.fundingPct, funding.isFinite {
            let sign: Double = abs(funding) < Rules.fundingFlipMinPct ? 0 : (funding > 0 ? 1 : -1)
            if let prev = s.funding, prev != 0, sign != 0, sign != prev {
                fire(.funding, asset.symbol, severity: .medium, asset: asset,
                     title: "\(asset.code) vadelide \(sign < 0 ? "düşüş" : "yükseliş") beklentisi ağır bastı",
                     body: sign < 0
                        ? "Fonlama negatife döndü: vadelide düşüşe oynayanlar (short) artık yükselişe oynayanlara ödeme yapıyor. Kalabalık short tarafı ani yükselişlerle sıkışabilir."
                        : "Fonlama pozitife döndü: vadelide yükselişe oynayanlar (long) artık düşüşe oynayanlara ödeme yapıyor. Kalabalık long tarafı ani düşüşlerde zorlanabilir.")
            }
            if sign != 0 { s.funding = sign } else if s.funding == nil { s.funding = 0 }
        }

        guard let rsi = a.rsiDaily else { return }
        let zone = rsi < 30 ? "low" : rsi > 70 ? "high" : "mid"
        if let prev = s.rsiZone, prev != zone, zone != "mid" {
            fire(.rsi, "\(asset.symbol):\(zone)", severity: .medium, asset: asset,
                 title: "\(asset.code) \(zone == "low" ? "aşırı satım" : "aşırı alım") bölgesinde (RSI \(Format.number(rsi, 0)))",
                 body: zone == "low"
                    ? "Fiyat kısa sürede çok düştü, tepki yükselişi gelebilir. Tek başına dönüş sinyali değildir."
                    : "Fiyat kısa sürede çok yükseldi, geri çekilme gelebilir. Tek başına dönüş sinyali değildir.")
        }
        s.rsiZone = zone
    }

    func onWalls(_ entry: MarketEntry) {
        guard let a = entry.analysis, let walls = entry.walls else { return }
        let asset = entry.asset
        for (level, kind) in strongLevels(a) {
            guard let wall = walls.wall(near: level, kind: kind) else { continue }
            let isResistance = kind == .resistance
            fire(.wall, key(asset.symbol, level.price), severity: .info, asset: asset,
                 title: "\(asset.code) \(Format.price(level.price, asset.decimals)) \(isResistance ? "direncinde büyük satış emri" : "desteğinde büyük alış emri")",
                 body: "Bu seviyede \(Format.usd(wall.usd)) \(isResistance ? "satış" : "alış") emri bekliyor, normalin \(Format.number(wall.multiple, 1)) katı. \(isResistance ? "Direnç" : "Destek") güçlenmiş olabilir.")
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
