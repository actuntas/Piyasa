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
                    Text("Uygulama açık olduğu sürece \(market.entries.count) varlığı izler. Önemli bir şey olunca burada listelenir ve ekranın üstünde kısa bir bildirim çıkar.")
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
            .navigationTitle("Alarmlar")
        }
    }

    // MARK: - Sections

    private var assetsSection: some View {
        Section {
            AssetMuteChips()
                .padding(.vertical, 4)
        } header: {
            HStack {
                Text("Hangi varlıklar için?")
                Spacer()
                Button(onlySelectedIsOn
                       ? String(localized: "Hepsini aç")
                       : String(localized: "Sadece \(market.selected.asset.code)")) {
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
            Text("Kapattığın varlıklardan alarm gelmez, listede de görünmez. Widget ve CarPlay de sadece açık olanları gösterir.")
        }
    }

    private var onlySelectedIsOn: Bool {
        market.entries.allSatisfy { alerts.isMuted($0.id) == ($0.id != market.selectedSymbol) }
    }

    private var historySection: some View {
        Section {
            let items = alerts.visibleHistory
            if items.isEmpty {
                Text("Henüz alarm yok. Bir şey olduğunda burada görünecek.")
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
                Text("Son alarmlar")
                Spacer()
                if !alerts.visibleHistory.isEmpty {
                    Button("Temizle", role: .destructive) { alerts.clearHistory() }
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
                Text("Alarmı açık varlık yok. Yukarıdan seçebilirsin.")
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
            Text("Fiyat seviyelere ne kadar yakın?")
                .textCase(nil)
        } footer: {
            Text("Çizgi, fiyatın en yakın güçlü destek (solda) ile direnç (sağda) arasındaki yerini gösterir. Turuncu olanlar seviyeye çok yakın.")
        }
    }

    private var rulesSection: some View {
        Section {
            DisclosureGroup("Hangi durumlarda alarm gelir?") {
                VStack(alignment: .leading, spacing: 10) {
                    rule("Seviyeye yaklaşma", "Fiyat güçlü bir destek ya da dirence çok yaklaştığında.")
                    rule("Kırılım", "Fiyat bu seviyelerden birini geçtiğinde.")
                    rule("Sert hareket", "15 dakika içinde normalden hızlı yükseliş ya da düşüş olduğunda.")
                    rule("Vadeli", "Fonlama yön değiştirdiğinde, yani vadelide beklenti yükselişten düşüşe ya da tersine döndüğünde.")
                    rule("RSI", "Fiyat kısa sürede çok yükselip ya da düşüp aşırı bölgeye girdiğinde.")
                    rule("Büyük emir", "Bir destek ya da direncin üzerinde normalden çok büyük alış ya da satış emri biriktiğinde.")
                    Text("Aynı alarm kısa sürede tekrar gelmez. Alarmlar yatırım tavsiyesi değildir.")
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
        .accessibilityValue(isOn ? Text("Açık") : Text("Kapalı"))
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
                Text(kind == .support ? "Destek \(gap) aşağıda" : "Direnç \(gap) yukarıda")
                    .font(.caption)
                    .fontWeight(isNear ? .semibold : .regular)
                    .foregroundStyle(isNear ? PiyasaColor.accent : PiyasaColor.textTertiary)
                Text(Format.price(level.price, decimals))
                    .font(.footnote.weight(.medium).monospacedDigit())
                    .foregroundStyle(isNear ? PiyasaColor.accent : PiyasaColor.textPrimary)
            }
        } else {
            Text(kind == .support ? "Destek yok" : "Direnç yok")
                .font(.caption)
                .foregroundStyle(PiyasaColor.textTertiary)
        }
    }
}
