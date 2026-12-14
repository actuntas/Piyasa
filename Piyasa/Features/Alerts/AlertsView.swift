//
//  AlertsView.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

struct AlertsView: View {
    @Environment(AppContainer.self) private var container

    private var alerts: AlertCenter { container.alerts }
    private var market: MarketStore { container.market }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("While the app is open, it watches \(market.entries.count) assets. When something important happens, it's listed here and a short notification appears at the top of the screen.")
                        .font(.subheadline)
                        .foregroundStyle(PiyasaColor.textSecondary)
                        .listRowBackground(Color.clear)
                }

                assetsSection
                historySection
                proximitySection
                rulesSection
            }
            .scrollContentBackground(.hidden)
            .background { AmbientBackground() }
            .navigationTitle("Alerts")
        }
    }

    // MARK: - Sections

    private var assetsSection: some View {
        Section {
            AssetMuteChips()
                .padding(.vertical, 4)
        } header: {
            HStack {
                Text("For which assets?")
                Spacer()
                Button(onlySelectedIsOn
                       ? String(localized: "Turn all on")
                       : String(localized: "Only \(market.selected.asset.code)")) {
                    if onlySelectedIsOn {
                        alerts.setMuted([])
                    } else {
                        alerts.setMuted(Set(market.entries.map(\.id)).subtracting([market.selectedSymbol]))
                    }
                }
                .font(.subheadline.weight(.medium))
            }
            .textCase(nil)
        } footer: {
            Text("Assets you turn off send no alerts and are hidden from the list. The widget and CarPlay also show only the ones that are on.")
        }
    }

    private var onlySelectedIsOn: Bool {
        market.entries.allSatisfy { alerts.isMuted($0.id) == ($0.id != market.selectedSymbol) }
    }

    private var historySection: some View {
        Section {
            let items = alerts.visibleHistory
            if items.isEmpty {
                Text("No alerts yet. They'll show up here when something happens.")
                    .font(.subheadline)
                    .foregroundStyle(PiyasaColor.textTertiary)
            } else {
                ForEach(items) { alert in
                    Button {
                        container.show(alert.symbol)
                    } label: {
                        AlertContent(alert: alert)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            HStack {
                Text("Recent alerts")
                Spacer()
                if !alerts.visibleHistory.isEmpty {
                    Button("Clear", role: .destructive) { alerts.clearHistory() }
                        .font(.subheadline.weight(.medium))
                }
            }
            .textCase(nil)
        }
    }

    private var proximitySection: some View {
        Section {
            let items = alerts.watchlist(market.entries.filter { !alerts.isMuted($0.id) })
            if items.isEmpty {
                Text("No assets have alerts on. You can pick them above.")
                    .font(.subheadline)
                    .foregroundStyle(PiyasaColor.textTertiary)
            }
            ForEach(items) { item in
                Button {
                    container.show(item.entry.id)
                } label: {
                    WatchRow(item: item)
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("How close is the price to its levels?")
                .textCase(nil)
        } footer: {
            Text("The bar shows where the price sits between the nearest strong support (left) and resistance (right). Orange ones are very close to a level.")
        }
    }

    private var rulesSection: some View {
        Section {
            DisclosureGroup("When do alerts fire?") {
                VStack(alignment: .leading, spacing: 10) {
                    rule("Nearing a level", "When the price gets very close to a strong support or resistance.")
                    rule("Breakout", "When the price crosses one of these levels.")
                    rule("Sharp move", "When the price rises or falls faster than usual within 15 minutes.")
                    rule("Futures", "When funding changes direction, meaning futures sentiment flips from bullish to bearish or back.")
                    rule("RSI", "When a quick rise or fall pushes the price into an extreme zone.")
                    rule("Large order", "When an unusually large buy or sell order builds up at a support or resistance level.")
                    Text("The same alert won't repeat for a while. Alerts are not investment advice.")
                        .foregroundStyle(PiyasaColor.textTertiary)
                }
                .font(.footnote)
                .padding(.vertical, 6)
            }
        }
    }

    private func rule(_ title: LocalizedStringKey, _ text: LocalizedStringKey) -> some View {
        Text("\(Text(title).bold()): \(Text(text))")
            .foregroundStyle(PiyasaColor.textSecondary)
    }
}

/// One glass chip per asset; on means its alerts come through.
private struct AssetMuteChips: View {
    @Environment(AppContainer.self) private var container

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            FlowLayout(spacing: 8) {
                ForEach(container.market.entries) { entry in
                    let isOn = !container.alerts.isMuted(entry.id)
                    if isOn {
                        chip(entry).buttonStyle(.glassProminent)
                    } else {
                        chip(entry).buttonStyle(.glass)
                    }
                }
            }
        }
    }

    private func chip(_ entry: MarketEntry) -> some View {
        let isOn = !container.alerts.isMuted(entry.id)
        return Button {
            withAnimation(.snappy) { container.alerts.toggleMute(entry.id) }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isOn ? "bell.fill" : "bell.slash")
                    .font(.caption)
                Text(entry.asset.code)
            }
            .font(.subheadline.weight(.semibold))
        }
        .accessibilityValue(isOn ? Text("On") : Text("Off"))
    }
}

private struct WatchRow: View {
    let item: WatchItem

    var body: some View {
        let decimals = item.entry.asset.decimals
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(item.entry.asset.code).font(.subheadline.weight(.semibold))
                Spacer()
                Text(Format.price(item.price, decimals))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(PiyasaColor.textSecondary)
            }
            MarkerTrack(position: position)
            HStack(alignment: .top) {
                end(item.support, atr: item.supportAtr, kind: .support, decimals: decimals)
                Spacer()
                end(item.resistance, atr: item.resistanceAtr, kind: .resistance, decimals: decimals)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }

    private var position: Double {
        guard let res = item.resistance, let sup = item.support, res.price > sup.price else { return 0.5 }
        return (item.price - sup.price) / (res.price - sup.price)
    }

    @ViewBuilder
    private func end(_ level: Level?, atr: Double?, kind: LevelKind, decimals: Int) -> some View {
        if let level {
            let isNear = (atr ?? .infinity) <= AlertCenter.Rules.approachAtr * 2
            let gap = Format.share(abs(level.price / item.price - 1), 1)
            VStack(alignment: kind == .support ? .leading : .trailing, spacing: 1) {
                Text(kind == .support ? "Support \(gap) below" : "Resistance \(gap) above")
                    .font(.caption)
                    .fontWeight(isNear ? .semibold : .regular)
                    .foregroundStyle(isNear ? PiyasaColor.accent : PiyasaColor.textTertiary)
                Text(Format.price(level.price, decimals))
                    .font(.footnote.weight(.medium).monospacedDigit())
                    .foregroundStyle(isNear ? PiyasaColor.accent : PiyasaColor.textPrimary)
            }
        } else {
            Text(kind == .support ? "No support" : "No resistance")
                .font(.caption)
                .foregroundStyle(PiyasaColor.textTertiary)
        }
    }
}
