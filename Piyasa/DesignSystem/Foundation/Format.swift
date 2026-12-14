//
//  Format.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

/// Turkish number and date formatting, matching the web dashboard.
enum Format {
    static let locale = Locale(identifier: "tr_TR")

    static func number(_ value: Double?, _ decimals: Int) -> String {
        guard let value, value.isFinite else { return "-" }
        return value.formatted(.number.precision(.fractionLength(decimals)).locale(locale))
    }

    static func price(_ value: Double?, _ decimals: Int) -> String {
        number(value, decimals)
    }

    static func percent(_ value: Double?, _ decimals: Int = 2) -> String {
        guard let value, value.isFinite else { return "-" }
        return "\(value >= 0 ? "+" : "−")\(number(abs(value), decimals))%"
    }

    static func usd(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "-" }
        if value >= 1e9 { return "$\(number(value / 1e9, 2)) mr" }
        if value >= 1e6 { return "$\(number(value / 1e6, 1)) mn" }
        return "$\(number(value / 1e3, 0)) bin"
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
        let minutes = Int((now.timeIntervalSince(date) / 60).rounded())
        if minutes < 1 { return "az önce" }
        if minutes < 60 { return "\(minutes) dk önce" }
        if minutes < 24 * 60 { return "\(Int((Double(minutes) / 60).rounded())) sa önce" }
        return date.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(locale))
    }
}
