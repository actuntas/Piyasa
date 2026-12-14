//
//  Indicators.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

nonisolated enum Indicators {
    static func sma(_ values: [Double], period: Int) -> [Double?] {
        var out = [Double?](repeating: nil, count: values.count)
        var sum = 0.0
        for i in values.indices {
            sum += values[i]
            if i >= period { sum -= values[i - period] }
            if i >= period - 1 { out[i] = sum / Double(period) }
        }
        return out
    }

    static func ema(_ values: [Double], period: Int) -> [Double?] {
        var out = [Double?](repeating: nil, count: values.count)
        guard values.count >= period else { return out }
        let k = 2 / Double(period + 1)
        var prev = values.prefix(period).reduce(0, +) / Double(period)
        out[period - 1] = prev
        for i in period..<values.count {
            prev = values[i] * k + prev * (1 - k)
            out[i] = prev
        }
        return out
    }

    /// Wilder's RSI.
    static func rsi(_ closes: [Double], period: Int = 14) -> [Double?] {
        var out = [Double?](repeating: nil, count: closes.count)
        guard closes.count > period else { return out }
        var gain = 0.0, loss = 0.0
        for i in 1...period {
            let d = closes[i] - closes[i - 1]
            gain += max(d, 0)
            loss += max(-d, 0)
        }
        gain /= Double(period)
        loss /= Double(period)
        out[period] = toRsi(gain, loss)
        for i in (period + 1)..<closes.count {
            let d = closes[i] - closes[i - 1]
            gain = (gain * Double(period - 1) + max(d, 0)) / Double(period)
            loss = (loss * Double(period - 1) + max(-d, 0)) / Double(period)
            out[i] = toRsi(gain, loss)
        }
        return out
    }

    private static func toRsi(_ gain: Double, _ loss: Double) -> Double {
        loss == 0 ? 100 : 100 - 100 / (1 + gain / loss)
    }

    /// Wilder's ATR.
    static func atr(_ candles: [Candle], period: Int = 14) -> [Double?] {
        let tr = candles.indices.map { i in
            let c = candles[i]
            guard i > 0 else { return c.high - c.low }
            let prevClose = candles[i - 1].close
            return max(c.high - c.low, abs(c.high - prevClose), abs(c.low - prevClose))
        }
        var out = [Double?](repeating: nil, count: candles.count)
        guard tr.count >= period else { return out }
        var prev = tr.prefix(period).reduce(0, +) / Double(period)
        out[period - 1] = prev
        for i in period..<tr.count {
            prev = (prev * Double(period - 1) + tr[i]) / Double(period)
            out[i] = prev
        }
        return out
    }

    static func last(_ values: [Double?]) -> Double? {
        values.last { $0 != nil } ?? nil
    }
}
