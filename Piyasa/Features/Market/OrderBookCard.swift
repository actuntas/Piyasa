//
//  OrderBookCard.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

struct OrderBookCard: View {
    let entry: MarketEntry
    let price: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            CardTitle(title: "Order book", trailing: entry.walls.map { "Updated \(Format.time($0.updatedAt))" })
            if let w = entry.walls {
                let bid = w.bidShare ?? 0.5
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Orders within ±\(Format.share(0.01)) of the price").foregroundStyle(PiyasaColor.textSecondary)
                        Spacer()
                        Text(Format.usd(w.bidNear + w.askNear)).monospacedDigit()
                    }
                    .font(.footnote)
                    SplitBar(share: bid)
                    HStack {
                        Text("Buy \(Format.share(bid)) · \(Format.usd(w.bidNear))").foregroundStyle(PiyasaColor.up)
                        Spacer()
                        Text("\(Format.usd(w.askNear)) · Sell \(Format.share(1 - bid))").foregroundStyle(PiyasaColor.down)
                    }
                    .font(.caption.weight(.medium).monospacedDigit())
                }
                HStack(alignment: .top, spacing: 12) {
                    walls("Sell walls", w.askWalls, color: PiyasaColor.down)
                    walls("Buy walls", w.bidWalls, color: PiyasaColor.up)
                }
            } else if entry.depthFailed {
                Text("Couldn't load the order book. Trying again shortly.")
                    .font(.footnote)
                    .foregroundStyle(PiyasaColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 80)
            }
        }
        .foregroundStyle(PiyasaColor.textPrimary)
        .card()
    }

    private func walls(_ title: LocalizedStringKey, _ list: [Wall], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(PiyasaColor.textSecondary)
            if list.isEmpty {
                Text("No notable walls")
                    .font(.caption)
                    .foregroundStyle(PiyasaColor.textTertiary)
            }
            ForEach(list, id: \.self) { wall in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Format.price(wall.price, entry.asset.decimals))
                            .font(.footnote.weight(.medium).monospacedDigit())
                        Text(Format.percent((wall.price / price - 1) * 100, 1))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(PiyasaColor.textTertiary)
                    }
                    Spacer()
                    Text(Format.usd(wall.usd))
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(color)
                }
                .padding(10)
                .background(color.opacity(0.08), in: .rect(cornerRadius: 12))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
