//
//  Gauges.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

/// A thin track with a round marker at `position` (0...1).
struct MarkerTrack: View {
    let position: Double
    var fill: AnyShapeStyle = AnyShapeStyle(PiyasaColor.cardSecondary)
    var filled = false

    var body: some View {
        GeometryReader { proxy in
            let x = proxy.size.width * min(max(position, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(fill)
                if filled {
                    Capsule().fill(PiyasaColor.textTertiary.opacity(0.35)).frame(width: x)
                }
                Circle()
                    .fill(PiyasaColor.textPrimary)
                    .overlay { Circle().strokeBorder(PiyasaColor.card, lineWidth: 2) }
                    .frame(width: 12, height: 12)
                    .offset(x: x - 6)
            }
        }
        .frame(height: 12)
        .padding(.vertical, 2)
    }
}

/// Long against short, as a two-colour bar.
struct SplitBar: View {
    let share: Double

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 2) {
                Capsule().fill(PiyasaColor.up).frame(width: max(proxy.size.width * share - 1, 0))
                Capsule().fill(PiyasaColor.down)
            }
        }
        .frame(height: 6)
    }
}

/// Five dots for a level's strength.
struct StrengthDots: View {
    let filled: Int

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...5, id: \.self) { index in
                Circle()
                    .fill(index <= filled ? PiyasaColor.textPrimary : PiyasaColor.separator)
                    .frame(width: 5, height: 5)
            }
        }
        .accessibilityLabel("Strength \(filled) of 5")
    }
}
