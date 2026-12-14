//
//  TickerStream.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

nonisolated struct LiveTicker: Sendable {
    let symbol: String
    let price: Double
    let changePct: Double
}

/// Binance's combined ticker stream for one market, reconnecting with backoff.
nonisolated struct TickerStream: Sendable {
    private static let bases: [Asset.Market: String] = [
        .spot: "wss://stream.binance.com:9443/stream?streams=",
        .futures: "wss://fstream.binance.com/market/stream?streams=",
    ]

    let market: Asset.Market
    let symbols: [String]

    enum Event: Sendable {
        case connected(Bool)
        case ticker(LiveTicker)
    }

    func events() -> AsyncStream<Event> {
        let names = symbols.map { "\($0.lowercased())@ticker" }.joined(separator: "/")
        let url = URL(string: (Self.bases[market] ?? "") + names)
        return AsyncStream { continuation in
            let task = Task {
                guard let url else { return continuation.finish() }
                var delay = 1.0
                while !Task.isCancelled {
                    let socket = URLSession.shared.webSocketTask(with: url)
                    socket.resume()
                    await withTaskCancellationHandler {
                        var announced = false
                        while !Task.isCancelled, let message = try? await socket.receive() {
                            if !announced {
                                announced = true
                                delay = 1
                                continuation.yield(.connected(true))
                            }
                            if let ticker = Self.parse(message) { continuation.yield(.ticker(ticker)) }
                        }
                    } onCancel: {
                        socket.cancel(with: .goingAway, reason: nil)
                    }
                    socket.cancel(with: .goingAway, reason: nil)
                    continuation.yield(.connected(false))
                    try? await Task.sleep(for: .seconds(delay))
                    delay = min(delay * 2, 30)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func parse(_ message: URLSessionWebSocketTask.Message) -> LiveTicker? {
        let data: Data? = switch message {
        case .string(let text): Data(text.utf8)
        case .data(let data): data
        @unknown default: nil
        }
        guard let data, let envelope = try? JSONDecoder().decode(Envelope.self, from: data),
              let t = envelope.data, let price = Double(t.c), let change = Double(t.P) else { return nil }
        return LiveTicker(symbol: t.s, price: price, changePct: change)
    }

    nonisolated private struct Envelope: Decodable {
        let data: Payload?
    }

    nonisolated private struct Payload: Decodable {
        let s: String
        let c: String
        let P: String
    }
}
