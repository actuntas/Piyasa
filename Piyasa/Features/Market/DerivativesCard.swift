//
//  DerivativesCard.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

struct DerivativesCard: View {
    let derivatives: Derivatives?

    var body: some View {
        let d = derivatives ?? Derivatives()
        let annual = d.fundingPct.map { $0 * 24 / Double(max(d.fundingIntervalHours, 1)) * 365 }
        VStack(alignment: .leading, spacing: 14) {
            CardTitle(title: "Vadeli piyasa")
            HStack(spacing: 12) {
                kpi("Fonlama (\(d.fundingIntervalHours) saat)", Format.percent(d.fundingPct, 4), tone: d.fundingPct) {
                    Text("yıllık \(Format.percent(annual, 1))")
                }
                kpi("Açık pozisyon", Format.usd(d.openInterest), tone: nil) {
                    Text("7g \(Text(Format.percent(d.openInterestChangePct, 1)).foregroundStyle(PiyasaColor.tone(d.openInterestChangePct)))")
                }
            }
            if let ratio = d.longShortAccounts { RatioRow(title: "Long / short, tüm hesaplar", ratio: ratio) }
            if let ratio = d.longShortTopTraders { RatioRow(title: "Long / short, büyük hesaplar", ratio: ratio) }
        }
        .foregroundStyle(PiyasaColor.textPrimary)
        .card()
    }

    private func kpi(_ title: LocalizedStringKey, _ value: String, tone: Double?, @ViewBuilder sub: () -> Text) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(PiyasaColor.textSecondary)
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundStyle(tone == nil ? PiyasaColor.textPrimary : PiyasaColor.tone(tone))
            sub()
                .font(.caption.monospacedDigit())
                .foregroundStyle(PiyasaColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(PiyasaColor.cardSecondary, in: .rect(cornerRadius: 16))
    }
}

private struct RatioRow: View {
    let title: LocalizedStringKey
    let ratio: Double

    var body: some View {
        let long = ratio / (1 + ratio)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).foregroundStyle(PiyasaColor.textSecondary)
                Spacer()
                Text(Format.number(ratio, 2)).monospacedDigit()
            }
            .font(.footnote)
            SplitBar(share: long)
            HStack {
                Text("Long \(Format.share(long))").foregroundStyle(PiyasaColor.up)
                Spacer()
                Text("Short \(Format.share(1 - long))").foregroundStyle(PiyasaColor.down)
            }
            .font(.caption.weight(.medium).monospacedDigit())
        }
    }
}
