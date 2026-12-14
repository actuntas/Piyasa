//
//  PiyasaColor.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI
import UIKit

/// Colour tokens, light and dark. Raw hex lives only here.
enum PiyasaColor {
    static let background = Color(light: 0xF2F3EF, dark: 0x0A0B0D)
    static let card = Color(light: 0xFFFFFF, dark: 0x15171A)
    static let cardSecondary = Color(light: 0xF4F5F2, dark: 0x1D2024)
    static let separator = Color(light: 0xE6E7E2, dark: 0x25282D)
    static let textPrimary = Color(light: 0x15171A, dark: 0xF2F3F5)
    static let textSecondary = Color(light: 0x5D626B, dark: 0xA2A7B0)
    static let textTertiary = Color(light: 0x9A9EA5, dark: 0x6B7079)
    static let up = Color(light: 0x0F9F5A, dark: 0x2FC27A)
    static let down = Color(light: 0xE5484D, dark: 0xFF5F63)
    static let accent = Color(light: 0xFF5B2E, dark: 0xFF5B2E)
    static let info = Color(light: 0x3B82F6, dark: 0x60A5FA)
    static let sma20 = Color(light: 0x3B82F6, dark: 0x60A5FA)
    static let sma50 = Color(light: 0xF59E0B, dark: 0xFBBF24)
    static let grid = Color(light: 0xE9EAE5, dark: 0x1F2226)

    static func tone(_ value: Double?) -> Color {
        guard let value, value.isFinite else { return textSecondary }
        return value >= 0 ? up : down
    }
}

extension Color {
    /// Nonisolated: SwiftUI resolves colours on its async render thread.
    nonisolated init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    nonisolated convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
