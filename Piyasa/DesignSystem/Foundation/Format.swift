//
//  Format.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

/// Number and date formatting in the language the app is running in.
enum Format {
    /// The app's resolved localization with the user's region, so numbers never
    /// come out in a different language than the surrounding text.
    static let locale: Locale = {
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale(components: .init(
            languageCode: Locale.LanguageCode(language),
            script: nil,
            languageRegion: Locale.current.region
        ))
    }()

    static func number(_ value: Double?, _ decimals: Int) -> String {
        guard let value, value.isFinite else { return "-" }
        return value.formatted(.number.precision(.fractionLength(decimals)).locale(locale))
    }

    static func price(_ value: Double?, _ decimals: Int) -> String {
        number(value, decimals)
    }

    /// A signed change given in percent, e.g. `1.5` → "+1,5%" / "+%1,5".
    static func percent(_ value: Double?, _ decimals: Int = 2) -> String {
        guard let value, value.isFinite else { return "-" }
        return (value / 100).formatted(
            .percent.sign(strategy: .always()).precision(.fractionLength(decimals)).locale(locale)
        )
    }

    /// An unsigned share given as a fraction, e.g. `0.42` → "42%" / "%42".
    static func share(_ fraction: Double?, _ decimals: Int = 0) -> String {
        guard let fraction, fraction.isFinite else { return "-" }
        return fraction.formatted(.percent.precision(.fractionLength(decimals)).locale(locale))
    }

    static func usd(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "-" }
        let decimals = value >= 1e9 ? 2 : value >= 1e6 ? 1 : 0
        return value.formatted(
            .currency(code: "USD").notation(.compactName).precision(.fractionLength(0...decimals)).locale(locale)
        )
    }

    /// Axis labels drop decimals the price doesn't need.
    static func axis(_ value: Double) -> String {
        number(value, value >= 1000 ? 0 : value >= 10 ? 1 : value >= 1 ? 2 : 4)
    }

    static func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(locale))
    }

    static func day(_ date: Date, withHour: Bool) -> String {
        let style = Date.FormatStyle.dateTime.day().month(.abbreviated).locale(locale)
        return withHour ? date.formatted(style.hour(.twoDigits(amPM: .omitted)).minute()) : date.formatted(style)
    }

    static func ago(_ date: Date, now: Date = .now) -> String {
        let elapsed = now.timeIntervalSince(date)
        if elapsed < 60 { return String(localized: "just now") }
        if elapsed < 24 * 3600 {
            return date.formatted(.relative(presentation: .numeric, unitsStyle: .abbreviated).locale(locale))
        }
        return date.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(locale))
    }
}
