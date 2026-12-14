//
//  WallFinder.swift
//  Piyasa
//
//  Created by Can Tuntaş on 14.12.2026.
//

import Foundation

/// Large resting orders in the book, measured against the book itself.
nonisolated enum WallFinder {
    private static let binsPerSide = 16
    /// Liquidity always clusters at the touch, so the first bins are skipped.
    private static let innerBinsSkipped = 2

    private struct Bucket {
        var usd = 0.0
        var low = Double.infinity
        var high = -Double.infinity
        var price: Double { (low + high) / 2 }
    }

    /// Buckets the book within min(3 ATR, visible depth) into equal bins per side;
    /// a wall is an outer bin holding at least 3× the median bin.
    static func find(in book: OrderBook, price: Double, atr: Double, at date: Date = .now) -> BookWalls {
        let coverage = min(
            abs(price - (book.bids.last?.price ?? price)),
            abs((book.asks.last?.price ?? price) - price)
        )
        let range = min(atr * 3, coverage)
        let bin = max(range / Double(binsPerSide), price * 0.0005)

        func bucketize(_ levels: [BookLevel]) -> [Bucket] {
            var buckets: [Int: Bucket] = [:]
            for level in levels {
                let distance = abs(level.price - price)
                guard distance <= range else { continue }
                let index = Int(distance / bin)
                guard index >= innerBinsSkipped else { continue }
                var b = buckets[index, default: Bucket()]
                b.usd += level.price * level.quantity
                b.low = min(b.low, level.price)
                b.high = max(b.high, level.price)
                buckets[index] = b
            }
            return Array(buckets.values)
        }

        let bids = bucketize(book.bids)
        let asks = bucketize(book.asks)
        let all = (bids + asks).map(\.usd).sorted()
        let median = all.isEmpty ? 0 : all[all.count / 2]
        func walls(_ list: [Bucket]) -> [Wall] {
            list.filter { $0.usd >= median * 3 }
                .sorted { $0.usd > $1.usd }
                .prefix(3)
                .map { Wall(price: $0.price, usd: $0.usd, multiple: median > 0 ? $0.usd / median : nil) }
        }

        func near(_ levels: [BookLevel]) -> Double {
            levels.filter { abs($0.price / price - 1) <= 0.01 }.reduce(0) { $0 + $1.price * $1.quantity }
        }
        let bidNear = near(book.bids)
        let askNear = near(book.asks)

        return BookWalls(
            binSize: bin,
            bidWalls: walls(bids),
            askWalls: walls(asks),
            bidShare: bidNear + askNear > 0 ? bidNear / (bidNear + askNear) : nil,
            bidNear: bidNear,
            askNear: askNear,
            updatedAt: date
        )
    }
}
