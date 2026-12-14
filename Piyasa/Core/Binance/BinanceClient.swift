//
//  BinanceClient.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

/// Binance's public REST endpoints. No key needed.
nonisolated struct BinanceClient: Sendable {
    enum Failure: Error {
        case status(Int)
        case payload
    }

    private static let spot = "https://api.binance.com/api/v3"
    private static let futures = "https://fapi.binance.com"

    private let session: URLSession

    /// Fails fast on a hanging network, so the error state shows up in seconds, not minutes.
    private static let defaultSession: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 15
        return URLSession(configuration: configuration)
    }()

    init(session: URLSession = BinanceClient.defaultSession) {
        self.session = session
    }

    func candles(for asset: Asset) async throws -> CandleSet {
        let base = asset.market == .spot ? "\(Self.spot)/klines" : "\(Self.futures)/fapi/v1/klines"
        async let daily = klines("\(base)?symbol=\(asset.symbol)&interval=1d&limit=400")
        async let intraday = klines("\(base)?symbol=\(asset.symbol)&interval=4h&limit=500")
        return try await CandleSet(daily: daily, intraday: intraday)
    }

    func ticker(for asset: Asset) async throws -> (price: Double, changePct: Double) {
        let url = asset.market == .spot
            ? "\(Self.spot)/ticker/24hr?symbol=\(asset.symbol)"
            : "\(Self.futures)/fapi/v1/ticker/24hr?symbol=\(asset.symbol)"
        let t = try await decode(Ticker.self, url)
        guard let price = Double(t.lastPrice), let change = Double(t.priceChangePercent) else { throw Failure.payload }
        return (price, change)
    }

    /// Funding period per perpetual. Only symbols that differ from the 8-hour default are listed.
    func fundingIntervals() async throws -> [String: Int] {
        try await decode([FundingInfo].self, "\(Self.futures)/fapi/v1/fundingInfo")
            .reduce(into: [:]) { $0[$1.symbol] = $1.fundingIntervalHours }
    }

    /// Perpetual futures positioning. Endpoints a symbol lacks come back nil.
    func derivatives(symbol: String, fundingIntervalHours: Int) async -> Derivatives {
        async let premium = try? decode(Premium.self, "\(Self.futures)/fapi/v1/premiumIndex?symbol=\(symbol)")
        async let interest = try? decode([OpenInterest].self, "\(Self.futures)/futures/data/openInterestHist?symbol=\(symbol)&period=1d&limit=8")
        async let accounts = try? decode([Ratio].self, "\(Self.futures)/futures/data/globalLongShortAccountRatio?symbol=\(symbol)&period=1h&limit=1")
        async let top = try? decode([Ratio].self, "\(Self.futures)/futures/data/topLongShortPositionRatio?symbol=\(symbol)&period=1h&limit=1")

        let history = await interest ?? []
        let now = history.last.flatMap { Double($0.sumOpenInterestValue) }
        let weekAgo = history.count > 1 ? Double(history[0].sumOpenInterestValue) : nil
        return Derivatives(
            fundingPct: await premium.flatMap { Double($0.lastFundingRate) }.map { $0 * 100 },
            fundingIntervalHours: fundingIntervalHours,
            openInterest: now,
            openInterestChangePct: now.flatMap { n in weekAgo.map { (n / $0 - 1) * 100 } },
            longShortAccounts: await accounts?.first.flatMap { Double($0.longShortRatio) },
            longShortTopTraders: await top?.first.flatMap { Double($0.longShortRatio) }
        )
    }

    func depth(for asset: Asset) async throws -> OrderBook {
        let url = asset.market == .spot
            ? "\(Self.spot)/depth?symbol=\(asset.symbol)&limit=5000"
            : "\(Self.futures)/fapi/v1/depth?symbol=\(asset.symbol)&limit=1000"
        let book = try await decode(Depth.self, url)
        func levels(_ rows: [[String]]) -> [BookLevel] {
            rows.compactMap { row in
                guard row.count >= 2, let p = Double(row[0]), let q = Double(row[1]) else { return nil }
                return BookLevel(price: p, quantity: q)
            }
        }
        return OrderBook(bids: levels(book.bids), asks: levels(book.asks))
    }

    // MARK: - Transport

    private func data(_ url: String) async throws -> Data {
        guard let url = URL(string: url) else { throw Failure.payload }
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw Failure.status(http.statusCode)
        }
        return data
    }

    private func decode<T: Decodable>(_ type: T.Type, _ url: String) async throws -> T {
        try JSONDecoder().decode(type, from: try await data(url))
    }

    /// Klines are arrays of mixed numbers and strings, so they skip Codable.
    private func klines(_ url: String) async throws -> [Candle] {
        guard let rows = try JSONSerialization.jsonObject(with: try await data(url)) as? [[Any]] else {
            throw Failure.payload
        }
        return rows.compactMap { row in
            guard row.count > 4,
                  let time = (row[0] as? NSNumber)?.doubleValue,
                  let open = (row[1] as? String).flatMap(Double.init),
                  let high = (row[2] as? String).flatMap(Double.init),
                  let low = (row[3] as? String).flatMap(Double.init),
                  let close = (row[4] as? String).flatMap(Double.init)
            else { return nil }
            return Candle(time: Date(timeIntervalSince1970: time / 1000), open: open, high: high, low: low, close: close)
        }
    }
}

private nonisolated struct Ticker: Decodable {
    let lastPrice: String
    let priceChangePercent: String
}

private nonisolated struct Premium: Decodable {
    let lastFundingRate: String
}

private nonisolated struct FundingInfo: Decodable {
    let symbol: String
    let fundingIntervalHours: Int
}

private nonisolated struct OpenInterest: Decodable {
    let sumOpenInterestValue: String
}

private nonisolated struct Ratio: Decodable {
    let longShortRatio: String
}

private nonisolated struct Depth: Decodable {
    let bids: [[String]]
    let asks: [[String]]
}
