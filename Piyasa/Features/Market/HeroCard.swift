//
//  HeroCard.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

struct HeroCard: View {
    let entry: MarketEntry
    @Binding var timeframe: Timeframe

    var body: some View {
        let asset = entry.asset
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(asset.displayName)
                        .font(.headline)
                    TagPill(text: asset.tagLabel)
                }
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(Format.price(entry.price, asset.decimals))
                        .font(.system(size: 38, weight: .semibold).monospacedDigit())
                        .contentTransition(.numericText())
                        .animation(.snappy, value: entry.price)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    ChangePill(value: entry.change24h)
                }
                if let today = entry.candles?.daily.last, let price = entry.price {
                    DayRange(today: today, price: price, decimals: asset.decimals)
                }
            }

            Picker("Zaman dilimi", selection: $timeframe) {
                ForEach(Timeframe.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)

            if let candles = entry.candles, let analysis = entry.analysis, let price = entry.price {
                CandleChart(candles: candles, analysis: analysis, price: price, decimals: asset.decimals, timeframe: timeframe)
                    .frame(height: 300)
                HStack(spacing: 14) {
                    legend("SMA 20", PiyasaColor.sma20)
                    legend("SMA 50", PiyasaColor.sma50)
                    Spacer()
                    Text("Basılı tutup kaydır")
                        .foregroundStyle(PiyasaColor.textTertiary)
                }
                .font(.caption)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 300)
            }
        }
        .foregroundStyle(PiyasaColor.textPrimary)
        .card()
    }

    private func legend(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Capsule().fill(color).frame(width: 12, height: 3)
            Text(title).foregroundStyle(PiyasaColor.textSecondary)
        }
    }
}

private struct DayRange: View {
    let today: Candle
    let price: Double
    let decimals: Int

    var body: some View {
        let span = today.high - today.low
        HStack(spacing: 8) {
            Text(Format.price(today.low, decimals))
            MarkerTrack(position: span > 0 ? (price - today.low) / span : 0.5)
                .frame(maxWidth: 140)
            Text(Format.price(today.high, decimals))
            Text("bugün").foregroundStyle(PiyasaColor.textTertiary)
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(PiyasaColor.textSecondary)
    }
}
