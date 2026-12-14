//
//  Analyzer.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

/// Support and resistance from several methods, merged where they agree.
nonisolated enum Analyzer {
    private struct Candidate {
        let price: Double
        let source: String
        let weight: Double
    }

    private struct Pivots {
        let values: [(name: String, price: Double)]

        init(high: Double, low: Double, close: Double) {
            let p = (high + low + close) / 3
            values = [
                ("P", p),
                ("R1", 2 * p - low), ("R2", p + (high - low)),
                ("S1", 2 * p - high), ("S2", p - (high - low)),
            ]
        }
    }

    /// `intraday` may be nil: 4h inputs then fall back to daily data.
    static func analyze(daily: [Candle], intraday: [Candle]?, price: Double) -> Analysis? {
        guard daily.count >= 30, let atr = Indicators.last(Indicators.atr(daily)), atr > 0 else { return nil }
        let closes = daily.map(\.close)
        let intradayCloses = intraday?.map(\.close) ?? closes

        let sma20 = Indicators.last(Indicators.sma(closes, period: 20))
        let sma50 = Indicators.last(Indicators.sma(closes, period: 50))
        let sma200 = closes.count >= 200 ? Indicators.last(Indicators.sma(closes, period: 200)) : nil
        let ema21 = Indicators.last(Indicators.ema(intradayCloses, period: 21))

        let prevDay = daily[daily.count - 2]
        let dayPivots = Pivots(high: prevDay.high, low: prevDay.low, close: prevDay.close)
        let prevWeek = daily[(daily.count - 8)..<(daily.count - 1)]
        let weekPivots = Pivots(
            high: prevWeek.map(\.high).max() ?? prevDay.high,
            low: prevWeek.map(\.low).min() ?? prevDay.low,
            close: prevWeek.last?.close ?? prevDay.close
        )

        // Fibonacci retracement of the 90-day swing
        let last90 = Array(daily.suffix(90))
        let high90 = last90.map(\.high).max() ?? price
        let low90 = last90.map(\.low).min() ?? price
        let highIndex = last90.firstIndex { $0.high == high90 } ?? 0
        let lowIndex = last90.firstIndex { $0.low == low90 } ?? 0
        let isDownSwing = highIndex < lowIndex
        let fibonacci = [0.236, 0.382, 0.5, 0.618, 0.786].map { ratio in
            (ratio, isDownSwing ? low90 + (high90 - low90) * ratio : high90 - (high90 - low90) * ratio)
        }

        let last365 = daily.suffix(365)
        let high52w = last365.map(\.high).max() ?? price
        let low52w = last365.map(\.low).min() ?? price

        var candidates: [Candidate] = []
        func add(_ price: Double?, _ source: String, _ weight: Double) {
            if let price { candidates.append(Candidate(price: price, source: source, weight: weight)) }
        }
        for l in swingLevels(daily, wing: 3, tolerance: atr * 0.5) {
            add(l.price, String(localized: "Günlük salınım ×\(l.touches)"), 1 + Double(min(l.touches, 6)) * 0.5)
        }
        if let intraday {
            for l in swingLevels(Array(intraday.suffix(360)), wing: 4, tolerance: atr * 0.3) {
                add(l.price, String(localized: "4s salınım ×\(l.touches)"), 0.6 + Double(min(l.touches, 6)) * 0.3)
            }
        }
        for (name, value) in dayPivots.values { add(value, name == "P" ? String(localized: "Günlük pivot") : String(localized: "Günlük \(name)"), 0.7) }
        for (name, value) in weekPivots.values { add(value, name == "P" ? String(localized: "Haftalık pivot") : String(localized: "Haftalık \(name)"), 1) }
        add(sma20, "SMA20", 1)
        add(sma50, "SMA50", 1)
        add(sma200, "SMA200", 1)
        for (ratio, value) in fibonacci { add(value, String(format: "Fib %%%.1f", ratio * 100), 0.8) }
        add(high52w, String(localized: "52 hafta zirve"), 1.5)
        add(low52w, String(localized: "52 hafta dip"), 1.5)

        let levels = confluence(candidates, atr: atr)
        let resistance = pick(levels.filter { $0.price > price + atr * 0.1 }.sorted { $0.price < $1.price }, atr: atr)
        let support = pick(levels.filter { $0.price < price - atr * 0.1 }.sorted { $0.price > $1.price }, atr: atr)

        // Realized volatility, 30 days, annualized
        let returns = zip(closes.dropFirst(), closes).map { log($0 / $1) }
        let recent = Array(returns.suffix(30))
        let mean = recent.reduce(0, +) / Double(max(recent.count, 1))
        let variance = recent.reduce(0) { $0 + pow($1 - mean, 2) } / Double(max(recent.count - 1, 1))
        let volatility = sqrt(variance) * sqrt(365)

        func vote(_ condition: Bool) -> Int { condition ? 1 : -1 }
        func above(_ value: Double?) -> Bool { value.map { price > $0 } ?? false }
        var trend = vote(above(sma20)) + vote(above(sma50)) + vote(above(ema21))
        if let sma200 { trend += vote(price > sma200) }
        if let sma20, let sma50 { trend += vote(sma20 > sma50) } else { trend -= 1 }

        func change(over days: Int) -> Double? {
            let index = closes.count - 1 - days
            return index >= 0 ? (price / closes[index] - 1) * 100 : nil
        }

        return Analysis(
            price: price, atr: atr,
            sma20: sma20, sma50: sma50, sma200: sma200, ema21Intraday: ema21,
            rsiDaily: Indicators.last(Indicators.rsi(closes)),
            rsiIntraday: Indicators.last(Indicators.rsi(intradayCloses)),
            resistance: resistance, support: support,
            high52w: high52w, low52w: low52w,
            volatility30d: volatility,
            change7d: change(over: 7), change30d: change(over: 30), change90d: change(over: 90),
            trendScore: trend
        )
    }

    /// Fractal swing highs and lows, clustered within `tolerance`.
    private static func swingLevels(_ candles: [Candle], wing: Int, tolerance: Double) -> [(price: Double, touches: Int)] {
        guard candles.count > wing * 2 else { return [] }
        var points: [Double] = []
        for i in wing..<(candles.count - wing) {
            let window = candles[(i - wing)...(i + wing)]
            if candles[i].high == window.map(\.high).max() { points.append(candles[i].high) }
            if candles[i].low == window.map(\.low).min() { points.append(candles[i].low) }
        }
        points.sort()

        var clusters: [[Double]] = []
        for price in points {
            if let last = clusters.last?.last, price - last <= tolerance {
                clusters[clusters.count - 1].append(price)
            } else {
                clusters.append([price])
            }
        }
        return clusters.map { ($0.reduce(0, +) / Double($0.count), $0.count) }
    }

    /// Merges candidates within 0.3 ATR; strength is the summed weight.
    private static func confluence(_ candidates: [Candidate], atr: Double) -> [Level] {
        var zones: [[Candidate]] = []
        for c in candidates.sorted(by: { $0.price < $1.price }) {
            if let last = zones.last?.last, c.price - last.price <= atr * 0.3 {
                zones[zones.count - 1].append(c)
            } else {
                zones.append([c])
            }
        }
        return zones.map { items in
            let weight = items.reduce(0) { $0 + $1.weight }
            var seen = Set<String>()
            return Level(
                price: items.reduce(0) { $0 + $1.price * $1.weight } / weight,
                strength: weight,
                sources: items.map(\.source).filter { seen.insert($0).inserted }
            )
        }
    }

    /// Nearest levels on one side, at least 0.4 ATR apart; the stronger one wins.
    private static func pick(_ levels: [Level], atr: Double, max: Int = 4) -> [Level] {
        var out: [Level] = []
        for level in levels {
            if out.count >= max { break }
            guard let prev = out.last else {
                out.append(level)
                continue
            }
            if abs(level.price - prev.price) >= atr * 0.4 {
                out.append(level)
            } else if level.strength > prev.strength {
                out[out.count - 1] = level
            }
        }
        return out
    }
}
