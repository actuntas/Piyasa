//
//  Card.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

/// Content panels stay solid; glass is kept for controls that float above them.
private struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PiyasaColor.card.opacity(0.82), in: .rect(cornerRadius: 26))
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(PiyasaColor.separator.opacity(0.7), lineWidth: 0.5)
            }
    }
}

extension View {
    func card() -> some View {
        modifier(CardModifier())
    }
}

struct CardTitle: View {
    let title: LocalizedStringKey
    var trailing: LocalizedStringKey?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.headline)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption)
                    .foregroundStyle(PiyasaColor.textTertiary)
            }
        }
        .foregroundStyle(PiyasaColor.textPrimary)
    }
}

struct ChangePill: View {
    let value: Double?

    var body: some View {
        Text(Format.percent(value))
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(PiyasaColor.tone(value))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(PiyasaColor.tone(value).opacity(0.12), in: .capsule)
            .contentTransition(.numericText())
    }
}

struct TagPill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .textCase(.uppercase)
            .foregroundStyle(PiyasaColor.textSecondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(PiyasaColor.cardSecondary, in: .capsule)
    }
}
