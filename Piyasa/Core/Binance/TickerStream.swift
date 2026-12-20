//
//  TickerStream.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation
import Synchronization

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
                        let activity = Activity()
                        await withTaskGroup(of: Void.self) { group in
                            group.addTask { await Self.heartbeat(socket, activity) }
                            var announced = false
                            while !Task.isCancelled, let message = try? await socket.receive() {
                                activity.touch()
                                if !announced {
                                    announced = true
                                    delay = 1
                                    continuation.yield(.connected(true))
                                }
                                if let ticker = Self.parse(message) { continuation.yield(.ticker(ticker)) }
                            }
                            group.cancelAll()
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

    /// Binance answers this at once with the stream's subscriptions. Sent on connecting, the
    /// reply is the first message within about a second, so "connected" no longer waits for
    /// the first ticker, which on a quiet market like XAG took 10+ seconds. A ping can't do
    /// this: before the handshake its pong never came, and its handler could fire twice.
    private static let listRequest = #"{"method":"LIST_SUBSCRIPTIONS","id":1}"#

    /// Asks every 20 seconds and drops the socket when nothing at all came back for 30, so a
    /// dead connection is noticed even on a market that is quiet for minutes.
    private static func heartbeat(_ socket: URLSessionWebSocketTask, _ activity: Activity) async {
        while !Task.isCancelled {
            // Not awaited: a send waits for the handshake, and if that hangs the staleness
            // check below must still run.
            socket.send(.string(listRequest)) { _ in }
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled else { return }
            if activity.idle > .seconds(30) {
                socket.cancel(with: .goingAway, reason: nil)
                return
            }
        }
    }

    /// When the socket last received anything, shared by the read loop and the heartbeat.
    nonisolated private final class Activity: Sendable {
        private let last = Mutex(ContinuousClock.now)
        func touch() { last.withLock { $0 = .now } }
        var idle: Duration { ContinuousClock.now - last.withLock { $0 } }
    }

    private static let decoder = JSONDecoder()

    private static func parse(_ message: URLSessionWebSocketTask.Message) -> LiveTicker? {
        let data: Data? = switch message {
        case .string(let text): Data(text.utf8)
        case .data(let data): data
        @unknown default: nil
        }
        guard let data, let envelope = try? decoder.decode(Envelope.self, from: data),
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
