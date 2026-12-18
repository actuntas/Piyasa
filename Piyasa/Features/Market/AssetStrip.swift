//
//  AssetStrip.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

/// The assets as a row of glass cards; the selected one carries the accent tint.
struct AssetStrip: View {
    @Environment(AppContainer.self) private var container

    var body: some View {
        let market = container.market
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                // No GlassEffectContainer: with the cards this close it blends neighbouring
                // glass together, and the selected card's tint bled into the cards beside it.
                HStack(spacing: 10) {
                    ForEach(market.entries) { entry in
                        AssetCard(entry: entry, isSelected: entry.id == market.selectedSymbol) {
                            market.select(entry.id)
                        }
                        .id(entry.id)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .padding(.horizontal, -16)
            .onAppear {
                proxy.scrollTo(market.selectedSymbol, anchor: .center)
            }
            .onChange(of: market.selectedSymbol) { _, symbol in
                withAnimation(.snappy) { proxy.scrollTo(symbol, anchor: .center) }
            }
        }
    }
}

private struct AssetCard: View {
    let entry: MarketEntry
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let closes = entry.candles?.daily.suffix(30).map(\.close) ?? []
        let monthUp = (closes.last ?? 0) >= (closes.first ?? 0)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(entry.asset.code)
                        .font(.subheadline.weight(.bold))
                    Spacer(minLength: 4)
                    Text(Format.percent(entry.change24h))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(PiyasaColor.tone(entry.change24h))
                        .contentTransition(.numericText())
                }
                Text(Format.price(entry.price, entry.asset.decimals))
                    .font(.callout.weight(.semibold).monospacedDigit())
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(entry.asset.name)
                    .font(.caption)
                    .foregroundStyle(PiyasaColor.textSecondary)
                Sparkline(values: closes, color: monthUp ? PiyasaColor.up : PiyasaColor.down)
                    .frame(height: 26)
            }
            .foregroundStyle(PiyasaColor.textPrimary)
            .frame(width: 128, alignment: .leading)
            .padding(12)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(PiyasaColor.accent.opacity(0.22))
                }
            }
            // Not interactive glass: inside a scroll view it kept a pressed card's old look
            // after the touch ended, so a previous selection could stay lit.
            .glassEffect(.regular, in: .rect(cornerRadius: 22))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(PiyasaColor.accent.opacity(0.7), lineWidth: 1)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(CardPressStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Shrinks the card slightly while it's held down.
private struct CardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}
