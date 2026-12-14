//
//  LevelsCard.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

struct LevelsCard: View {
    let entry: MarketEntry
    let analysis: Analysis
    let price: Double

    @State private var expanded: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            CardTitle(title: "Destek ve direnç", trailing: "Kaynaklar için dokun")
                .padding(.bottom, 6)
            ForEach(Array(analysis.resistance.enumerated()).reversed(), id: \.offset) { index, level in
                row(level, id: "R\(index + 1)", kind: .resistance)
            }
            HStack {
                Text("Şu an")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PiyasaColor.textSecondary)
                Spacer()
                Text(Format.price(price, entry.asset.decimals))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(PiyasaColor.cardSecondary, in: .rect(cornerRadius: 12))
            .padding(.vertical, 4)
            ForEach(Array(analysis.support.enumerated()), id: \.offset) { index, level in
                row(level, id: "S\(index + 1)", kind: .support)
            }
        }
        .foregroundStyle(PiyasaColor.textPrimary)
        .card()
    }

    private func row(_ level: Level, id: String, kind: LevelKind) -> some View {
        let color = kind == .resistance ? PiyasaColor.down : PiyasaColor.up
        let wall = entry.walls?.wall(near: level, kind: kind)
        let filled = min(max(Int((level.strength / 1.6).rounded()), 1), 5)
        let isExpanded = expanded == id
        return Button {
            withAnimation(.snappy) { expanded = isExpanded ? nil : id }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(id)
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(color)
                    .frame(width: 24, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Format.price(level.price, entry.asset.decimals))
                        .font(.subheadline.weight(.medium).monospacedDigit())
                    if let wall {
                        Text("\(Format.usd(wall.usd)) emir duvarı")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(PiyasaColor.accent)
                    }
                    if isExpanded {
                        Text(level.sources.joined(separator: ", "))
                            .font(.caption)
                            .foregroundStyle(PiyasaColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer()
                Text(Format.percent((level.price / price - 1) * 100, 1))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(PiyasaColor.textSecondary)
                StrengthDots(filled: filled)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 8)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
