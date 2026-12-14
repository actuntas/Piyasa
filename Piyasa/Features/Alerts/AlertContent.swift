//
//  AlertContent.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

struct AlertContent: View {
    let alert: AlertRecord
    var compact = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Capsule()
                .fill(severityColor)
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(alert.kind.label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(severityColor)
                    Text(Format.ago(alert.time))
                        .font(.caption)
                        .foregroundStyle(PiyasaColor.textTertiary)
                }
                Text(alert.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PiyasaColor.textPrimary)
                Text(alert.body)
                    .font(.footnote)
                    .foregroundStyle(PiyasaColor.textSecondary)
                    .lineLimit(compact ? 2 : nil)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var severityColor: Color {
        switch alert.severity {
        case .high: PiyasaColor.down
        case .medium: PiyasaColor.accent
        case .info: PiyasaColor.info
        }
    }
}
