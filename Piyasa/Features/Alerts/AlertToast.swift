//
//  AlertToast.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

/// A new alert, floating in glass at the top for a few seconds.
struct AlertToast: View {
    @Environment(AppContainer.self) private var container

    var body: some View {
        ZStack {
            if let alert = container.alerts.toast {
                Button {
                    container.show(alert.symbol)
                    container.alerts.toast = nil
                } label: {
                    AlertContent(alert: alert, compact: true)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
                .padding(.horizontal, 12)
                .gesture(DragGesture(minimumDistance: 10).onEnded { value in
                    if value.translation.height < 0 { container.alerts.toast = nil }
                })
                .transition(.move(edge: .top).combined(with: .opacity))
                .id(alert.id)
                .task(id: alert.id) {
                    try? await Task.sleep(for: .seconds(9))
                    if container.alerts.toast?.id == alert.id { container.alerts.toast = nil }
                }
            }
        }
        .animation(.spring(duration: 0.4), value: container.alerts.toast?.id)
    }
}
