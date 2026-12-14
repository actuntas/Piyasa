//
//  WatchlistWidget.swift
//  PiyasaWidget
//
//  Created by Can Tuntaş on 14.12.2026.
//

import AppIntents
import SwiftUI
import WidgetKit

struct WatchlistWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Watchlist", provider: WatchlistProvider()) { entry in
            WatchlistWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [PiyasaColor.card, PiyasaColor.background], startPoint: .top, endPoint: .bottom)
                }
        }
        .configurationDisplayName("Takip listesi")
        .description("Alarmı açık varlıkların fiyatı ve en yakın seviyeleri. CarPlay'de de görünür.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct WatchlistWidgetView: View {
    let entry: WatchlistEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        if entry.rows.isEmpty {
            empty
        } else {
            switch family {
            case .systemMedium: medium
            case .accessoryRectangular: rectangular
            default: small
            }
        }
    }

    // MARK: - Small, also what CarPlay shows

    private var small: some View {
        let rows = entry.rows.prefix(3)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(rows) { row in
                HStack(alignment: .firstTextBaseline) {
                    Text(row.asset.code)
                        .font(.subheadline.weight(.bold))
                        .widgetAccentable()
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(Format.price(row.price, row.asset.decimals))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .invalidatableContent()
                        Text(Format.percent(row.change, 1))
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(PiyasaColor.tone(row.change))
                    }
                }
                if row.id != rows.last?.id { Spacer(minLength: 2) }
            }
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                if entry.rows.count > rows.count {
                    Text("+\(entry.rows.count - rows.count)")
                }
                Spacer(minLength: 0)
                updated
                refreshButton
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(URL(string: "piyasa://market"))
    }

    // MARK: - Medium

    private var medium: some View {
        let rows = entry.rows.prefix(4)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Takip listesi").font(.caption.weight(.semibold))
                Spacer()
                HStack(spacing: 4) {
                    updated
                    refreshButton
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            ForEach(rows) { row in
                Link(destination: URL(string: "piyasa://asset/\(row.asset.symbol)")!) {
                    HStack(spacing: 8) {
                        Text(row.asset.code)
                            .font(.subheadline.weight(.bold))
                            .widgetAccentable()
                            .frame(width: 46, alignment: .leading)
                        Text(Format.price(row.price, row.asset.decimals))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                            .invalidatableContent()
                        Text(Format.percent(row.change, 1))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(PiyasaColor.tone(row.change))
                        Spacer(minLength: 4)
                        levels(row)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    /// When the prices were fetched, so a stale widget reads as stale.
    private var updated: some View {
        Text(entry.date, style: .time)
            .monospacedDigit()
    }

    private var refreshButton: some View {
        Button(intent: RefreshWatchlistIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.caption2.weight(.semibold))
                .padding(4)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Fiyatları yenile")
    }

    /// Distance to the nearest strong support and resistance.
    private func levels(_ row: WatchlistEntry.Row) -> some View {
        HStack(spacing: 6) {
            if let price = row.price {
                if let support = row.support {
                    Text("S %\(Format.number(abs(support / price - 1) * 100, 1))").foregroundStyle(PiyasaColor.up)
                }
                if let resistance = row.resistance {
                    Text("R %\(Format.number(abs(resistance / price - 1) * 100, 1))").foregroundStyle(PiyasaColor.down)
                }
            }
        }
        .font(.caption2.weight(.medium).monospacedDigit())
    }

    // MARK: - Lock screen

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(entry.rows.prefix(3)) { row in
                HStack(spacing: 4) {
                    Text(row.asset.code).fontWeight(.bold).widgetAccentable()
                    Text(Format.price(row.price, row.asset.decimals)).monospacedDigit()
                    Spacer(minLength: 2)
                    Text(Format.percent(row.change, 1)).monospacedDigit()
                }
                .font(.caption)
                .lineLimit(1)
            }
        }
        .widgetURL(URL(string: "piyasa://market"))
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "bell.slash")
            Text("Alarmlar sekmesinden takip etmek istediğin varlıkları aç.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(URL(string: "piyasa://market"))
    }
}

#Preview(as: .systemSmall) {
    WatchlistWidget()
} timeline: {
    WatchlistEntry.sample
}

#Preview(as: .systemMedium) {
    WatchlistWidget()
} timeline: {
    WatchlistEntry.sample
}
