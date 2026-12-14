//
//  AppGroup.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

/// Storage the app and its widget share.
nonisolated enum AppGroup {
    static let id = "group.com.actuntas.piyasa"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: id) ?? .standard
    }
}

/// Assets whose alerts are off. The widget lists every other asset.
nonisolated enum MutedAssets {
    private static let key = "alerts.muted.v1"

    static func load() -> Set<String> {
        if let symbols = AppGroup.defaults.stringArray(forKey: key) { return Set(symbols) }
        // Before the widget, the list lived in the app's own defaults.
        return Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
    }

    static func save(_ symbols: Set<String>) {
        AppGroup.defaults.set(symbols.sorted(), forKey: key)
    }
}
