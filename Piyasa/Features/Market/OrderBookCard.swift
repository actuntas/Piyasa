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
            CardTitle(title: "Emir defteri", trailing: entry.walls.map { "\(Format.time($0.updatedAt)) güncellendi" })
            if let w = entry.walls {
                let bid = w.bidShare ?? 0.5
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Fiyatın ±\(Format.share(0.01)) yakınındaki emirler").foregroundStyle(PiyasaColor.textSecondary)
                        Spacer()
                        Text(Format.usd(w.bidNear + w.askNear)).monospacedDigit()
                    }
                    .font(.footnote)
                    SplitBar(share: bid)
                    HStack {
                        Text("Alış \(Format.share(bid)) · \(Format.usd(w.bidNear))").foregroundStyle(PiyasaColor.up)
                        Spacer()
                        Text("\(Format.usd(w.askNear)) · Satış \(Format.share(1 - bid))").foregroundStyle(PiyasaColor.down)
                    }
                    .font(.caption.weight(.medium).monospacedDigit())
                }
                HStack(alignment: .top, spacing: 12) {
                    walls("Satış duvarları", w.askWalls, color: PiyasaColor.down)
                    walls("Alış duvarları", w.bidWalls, color: PiyasaColor.up)
                }
            } else if entry.depthFailed {
                Text("Emir defteri alınamadı. Birazdan tekrar denenecek.")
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
                Text("Belirgin duvar yok")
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
