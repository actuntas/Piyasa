//
//  AmbientBackground.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

/// The page background. Its soft glows give the glass controls something to refract.
struct AmbientBackground: View {
    var body: some View {
        PiyasaColor.background
            .overlay {
                GeometryReader { proxy in
                    let size = proxy.size
                    ZStack {
                        glow(PiyasaColor.accent, opacity: 0.22, radius: size.width * 0.9)
                            .position(x: size.width * 0.95, y: -size.height * 0.02)
                        glow(PiyasaColor.info, opacity: 0.14, radius: size.width * 0.8)
                            .position(x: -size.width * 0.1, y: size.height * 0.5)
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }

    private func glow(_ color: Color, opacity: Double, radius: CGFloat) -> some View {
        RadialGradient(colors: [color.opacity(opacity), color.opacity(0)], center: .center, startRadius: 0, endRadius: radius)
            .frame(width: radius * 2, height: radius * 2)
    }
}
