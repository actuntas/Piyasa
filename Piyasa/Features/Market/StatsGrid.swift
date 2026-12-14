//
//  StatsGrid.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

struct StatsGrid: View {
    let asset: Asset
    let analysis: Analysis
    let price: Double

    var body: some View {
        let a = analysis
        let rangeSpan = a.high52w - a.low52w
        let rangePosition = rangeSpan > 0 ? (price - a.low52w) / rangeSpan : 0.5
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            StatTile(title: "RSI (günlük)") {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Format.number(a.rsiDaily, 0)).statValue()
                    Text("4s \(Format.number(a.rsiIntraday, 0))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(PiyasaColor.textTertiary)
                }
                MarkerTrack(
                    position: (a.rsiDaily ?? 50) / 100,
                    fill: AnyShapeStyle(LinearGradient(
                        colors: [PiyasaColor.up.opacity(0.5), PiyasaColor.cardSecondary, PiyasaColor.cardSecondary, PiyasaColor.down.opacity(0.5)],
                        startPoint: .leading, endPoint: .trailing
                    ))
                )
                note(rsiNote)
            }
            StatTile(title: "52 haftalık aralık") {
                Text(Format.share(rangePosition)).statValue()
                MarkerTrack(position: rangePosition, filled: true)
                HStack {
                    Text(Format.price(a.low52w, asset.decimals))
                    Spacer()
                    Text(Format.price(a.high52w, asset.decimals))
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(PiyasaColor.textTertiary)
            }
            StatTile(title: "Günlük ortalama hareket") {
                Text(verbatim: "±\(Format.share(a.atr / price, 1))").statValue()
                note(String(localized: "ATR 14 · ±\(Format.price(a.atr, asset.decimals)) · yıllık oynaklık \(Format.share(a.volatility30d))"))
            }
            StatTile(title: "Trend") {
                Text(a.trendLabel)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(a.trendScore > 0 ? PiyasaColor.up : a.trendScore < 0 ? PiyasaColor.down : PiyasaColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("7g \(change(a.change7d)) · 30g \(change(a.change30d)) · 90g \(change(a.change90d))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(PiyasaColor.textTertiary)
            }
        }
    }

    private var rsiNote: String {
        guard let rsi = analysis.rsiDaily else { return "-" }
        return rsi < 30 ? String(localized: "Aşırı satım bölgesi")
            : rsi > 70 ? String(localized: "Aşırı alım bölgesi")
            : String(localized: "Nötr bölge")
    }

    private func change(_ value: Double?) -> Text {
        Text(Format.percent(value, 1)).foregroundStyle(PiyasaColor.tone(value))
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(PiyasaColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct StatTile<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(PiyasaColor.textSecondary)
            content
            Spacer(minLength: 0)
        }
        .foregroundStyle(PiyasaColor.textPrimary)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .card()
    }
}

private extension Text {
    func statValue() -> some View {
        font(.title2.weight(.semibold).monospacedDigit())
            .contentTransition(.numericText())
    }
}
