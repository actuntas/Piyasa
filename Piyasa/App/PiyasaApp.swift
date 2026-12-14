//
//  PiyasaApp.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import SwiftUI

@main
struct PiyasaApp: App {
    @State private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(container)
                .environment(\.locale, Format.locale)
                .tint(PiyasaColor.accent)
        }
    }
}
