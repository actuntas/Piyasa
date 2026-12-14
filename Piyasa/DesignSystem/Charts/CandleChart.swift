//
//  CandleChart.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Charts
import SwiftUI

/// Candles with SMA 20 / 50, the nearest levels and the live price.
struct CandleChart: View {
    let candles: CandleSet
    let analysis: Analysis
    let price: Double
    let decimals: Int
    let timeframe: Timeframe

    @State private var selection: Int?

    private struct Bar: Identifiable {
        let id: Int
        let candle: Candle
        var isUp: Bool { candle.close >= candle.open }
    }

    private struct Point: Identifiable {
        let id: Int
        let value: Double
    }

    private struct LevelLine: Identifiable {
        let id: String
        let price: Double
        let color: Color
    }

    private struct Model {
        let bars: [Bar]
        let sma20: [Point]
        let sma50: [Point]
        let levels: [LevelLine]
        let domain: ClosedRange<Double>
        let ticks: [Int]
        let minBody: Double
    }

    private var model: Model {
        let series = timeframe == .daily ? candles.daily : candles.intraday
        let count = min(timeframe.barCount, series.count)
        let closes = series.map(\.close)
        let points = { (values: [Double?]) in
            values.suffix(count).enumerated().compactMap { i, v in v.map { Point(id: i, value: $0) } }
        }
        let bars = series.suffix(count).enumerated().map { Bar(id: $0.offset, candle: $0.element) }

        // Y range covers the candles and the two nearest levels on each side, within 25 %.
        var low = bars.map(\.candle.low).min() ?? price
        var high = bars.map(\.candle.high).max() ?? price
        for level in analysis.resistance.prefix(2) + analysis.support.prefix(2) where abs(level.price / price - 1) < 0.25 {
            low = min(low, level.price)
            high = max(high, level.price)
        }
        let pad = (high - low) * 0.06
        let domain = (low - pad)...(high + pad)

        let levels = analysis.resistance.enumerated().map { LevelLine(id: "R\($0.offset + 1)", price: $0.element.price, color: PiyasaColor.down) }
            + analysis.support.enumerated().map { LevelLine(id: "S\($0.offset + 1)", price: $0.element.price, color: PiyasaColor.up) }

        let step = max(count / 4, 1)
        return Model(
            bars: bars,
            sma20: points(Indicators.sma(closes, period: 20)),
            sma50: points(Indicators.sma(closes, period: 50)),
            levels: levels.filter { domain.contains($0.price) },
            domain: domain,
            ticks: Array(stride(from: step / 2, to: count, by: step)),
            minBody: (domain.upperBound - domain.lowerBound) * 0.002
        )
    }

    var body: some View {
        let m = model
        Chart {
            ForEach(m.levels) { level in
                RuleMark(y: .value("Level", level.price))
                    .foregroundStyle(level.color.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    .annotation(position: .top, alignment: .leading, spacing: 1) {
                        Text(level.id)
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundStyle(level.color)
                    }
            }

            ForEach(m.bars) { bar in
                let color = bar.isUp ? PiyasaColor.up : PiyasaColor.down
                RuleMark(x: .value("Candle", bar.id), yStart: .value("Low", bar.candle.low), yEnd: .value("High", bar.candle.high))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(color)
                RectangleMark(
                    x: .value("Candle", bar.id),
                    yStart: .value("Open", min(bar.candle.open, bar.candle.close)),
                    yEnd: .value("Close", max(max(bar.candle.open, bar.candle.close), min(bar.candle.open, bar.candle.close) + m.minBody)),
                    width: .ratio(0.62)
                )
                .foregroundStyle(color)
            }

            ForEach(m.sma20) { point in
                LineMark(x: .value("Candle", point.id), y: .value("SMA 20", point.value), series: .value("Series", "SMA 20"))
                    .foregroundStyle(PiyasaColor.sma20)
                    .lineStyle(StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
            ForEach(m.sma50) { point in
                LineMark(x: .value("Candle", point.id), y: .value("SMA 50", point.value), series: .value("Series", "SMA 50"))
                    .foregroundStyle(PiyasaColor.sma50)
                    .lineStyle(StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }

            RuleMark(y: .value("Price", price))
                .foregroundStyle(PiyasaColor.textPrimary.opacity(0.35))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                .annotation(position: .trailing, alignment: .center, spacing: 4) {
                    Text(Format.price(price, decimals))
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(PiyasaColor.card)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(PiyasaColor.textPrimary, in: .rect(cornerRadius: 6))
                }

            if let selection, m.bars.indices.contains(selection) {
                RuleMark(x: .value("Candle", selection))
                    .foregroundStyle(PiyasaColor.textPrimary.opacity(0.2))
            }
        }
        .chartXScale(domain: -1...max(m.bars.count, 1))
        .chartYScale(domain: m.domain)
        .chartXSelection(value: $selection)
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 5)) { value in
                AxisGridLine().foregroundStyle(PiyasaColor.grid)
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(Format.axis(v)).font(.system(size: 10).monospacedDigit())
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: m.ticks) { value in
                AxisValueLabel {
                    if let i = value.as(Int.self), m.bars.indices.contains(i) {
                        Text(Format.day(m.bars[i].candle.time, withHour: false))
                            .font(.system(size: 10))
                    }
                }
            }
        }
        .overlay(alignment: .topLeading) {
            if let selection, m.bars.indices.contains(selection) {
                readout(m.bars[selection].candle)
            }
        }
        .onChange(of: timeframe) { selection = nil }
    }

    private func readout(_ c: Candle) -> some View {
        let p = { Format.price($0, decimals) }
        return VStack(alignment: .leading, spacing: 2) {
            Text(Format.day(c.time, withHour: timeframe == .intraday))
                .font(.caption2.weight(.semibold))
            Text("O \(p(c.open))  H \(p(c.high))")
            Text("L \(p(c.low))  C \(p(c.close))")
                .foregroundStyle(PiyasaColor.tone(c.close - c.open))
        }
        .font(.caption2.monospacedDigit())
        .padding(8)
        .glassEffect(.regular, in: .rect(cornerRadius: 12))
        .allowsHitTesting(false)
    }
}
