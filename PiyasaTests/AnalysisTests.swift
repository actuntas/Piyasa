//
//  AnalysisTests.swift
//  PiyasaTests
//

import Foundation
import Testing
@testable import Piyasa

struct IndicatorTests {
    @Test func smaAveragesTheWindow() {
        let sma = Indicators.sma([1, 2, 3, 4, 5], period: 3)
        #expect(sma == [nil, nil, 2, 3, 4])
    }

    @Test func emaOfAConstantIsThatConstant() {
        let ema = Indicators.ema(Array(repeating: 42, count: 30), period: 10)
        #expect(ema.compactMap { $0 }.allSatisfy { abs($0 - 42) < 1e-9 })
    }

    @Test func rsiHitsItsBounds() {
        let rising = (0..<30).map(Double.init)
        #expect(Indicators.last(Indicators.rsi(rising)) == 100)
        let falling = rising.reversed().map { $0 }
        #expect(Indicators.last(Indicators.rsi(falling)) == 0)
    }

    @Test func rsiIsEmptyWithTooFewCloses() {
        #expect(Indicators.rsi([1, 2, 3]).allSatisfy { $0 == nil })
    }

    @Test func atrOfConstantRangeCandlesIsTheRange() {
        let candles = Fixtures.candles(Array(repeating: 100, count: 40), range: 8)
        let atr = Indicators.last(Indicators.atr(candles))
        #expect(atr.map { abs($0 - 8) < 1e-9 } == true)
    }
}

struct AnalyzerTests {
    /// A wave around 1000 with amplitude 100 and a slow drift, 400 days long.
    private var wave: [Double] {
        (0..<400).map { 1000 + 100 * sin(Double($0) / 9) + Double($0) * 0.2 }
    }

    @Test func needsAMonthOfData() {
        #expect(Analyzer.analyze(daily: Fixtures.candles(Array(repeating: 1, count: 20)), intraday: nil, price: 1) == nil)
    }

    @Test func levelsSitOnTheRightSideInOrder() throws {
        let closes = wave
        let price = closes.last!
        let a = try #require(Analyzer.analyze(daily: Fixtures.candles(closes), intraday: nil, price: price))

        #expect(!a.resistance.isEmpty && !a.support.isEmpty)
        #expect(a.resistance.allSatisfy { $0.price > price })
        #expect(a.support.allSatisfy { $0.price < price })
        #expect(a.resistance.map(\.price) == a.resistance.map(\.price).sorted())
        #expect(a.support.map(\.price) == a.support.map(\.price).sorted(by: >))
        #expect(a.resistance.count <= 4 && a.support.count <= 4)
    }

    @Test func levelsOnOneSideAreSpacedApart() throws {
        let closes = wave
        let a = try #require(Analyzer.analyze(daily: Fixtures.candles(closes), intraday: nil, price: closes.last!))
        for side in [a.resistance, a.support] {
            for (x, y) in zip(side, side.dropFirst()) {
                #expect(abs(x.price - y.price) >= a.atr * 0.4 - 1e-9)
            }
        }
    }

    @Test func steadyRiseReadsAsAnUptrend() throws {
        let closes = (0..<250).map { 100 + Double($0) }
        let a = try #require(Analyzer.analyze(daily: Fixtures.candles(closes), intraday: nil, price: closes.last!))
        #expect(a.trendScore >= 3)
        #expect(a.change7d.map { $0 > 0 } == true)
    }
}

struct WallFinderTests {
    private func book(price: Double, wallAt: Double?, wallQty: Double = 400) -> OrderBook {
        let step = 1.0
        let bids = (1...300).map { BookLevel(price: price - Double($0) * step, quantity: 1) }
        var asks = (1...300).map { BookLevel(price: price + Double($0) * step, quantity: 1) }
        if let wallAt, let i = asks.firstIndex(where: { $0.price == wallAt }) {
            asks[i] = BookLevel(price: wallAt, quantity: wallQty)
        }
        return OrderBook(bids: bids, asks: asks)
    }

    @Test func findsALargeAskWall() throws {
        let walls = WallFinder.find(in: book(price: 1000, wallAt: 1150), price: 1000, atr: 100)
        let wall = try #require(walls.askWalls.first)
        #expect(abs(wall.price - 1150) <= walls.binSize)
        #expect(walls.bidWalls.isEmpty)
        #expect((wall.multiple ?? 0) >= 3)
    }

    @Test func uniformBookHasNoWalls() {
        let walls = WallFinder.find(in: book(price: 1000, wallAt: nil), price: 1000, atr: 100)
        #expect(walls.askWalls.isEmpty && walls.bidWalls.isEmpty)
        #expect(walls.bidShare.map { abs($0 - 0.5) < 0.01 } == true)
    }

    @Test func emptyBookIsHarmless() {
        let walls = WallFinder.find(in: OrderBook(bids: [], asks: []), price: 1000, atr: 100)
        #expect(walls.askWalls.isEmpty && walls.bidWalls.isEmpty && walls.bidShare == nil)
    }

    @Test func wallIsMatchedToALevelOnItsOwnSide() throws {
        let walls = WallFinder.find(in: book(price: 1000, wallAt: 1150), price: 1000, atr: 100)
        let level = Level(price: 1150, strength: 3, sources: [])
        #expect(walls.wall(near: level, kind: .resistance) != nil)
        #expect(walls.wall(near: level, kind: .support) == nil)
    }
}

struct LoadErrorTests {
    @Test func onlyHTTP451MeansRegionBlocked() {
        #expect(LoadError(BinanceClient.Failure.status(451)) == .regionBlocked)
        #expect(LoadError(BinanceClient.Failure.status(403)) == .failed)
        #expect(LoadError(BinanceClient.Failure.status(429)) == .failed)
    }

    @Test func networkErrorsMeanOffline() {
        #expect(LoadError(URLError(.notConnectedToInternet)) == .offline)
        #expect(LoadError(URLError(.timedOut)) == .offline)
        #expect(LoadError(URLError(.badServerResponse)) == .failed)
    }
}

struct CandleSetTests {
    @Test func livePriceUpdatesTheFormingCandle() {
        var set = CandleSet(daily: Fixtures.candles([100, 110]), intraday: Fixtures.candles([100, 110]))
        set.apply(livePrice: 130)
        #expect(set.daily.last?.close == 130)
        #expect(set.daily.last?.high == 130)
        set.apply(livePrice: 90)
        #expect(set.daily.last?.low == 90)
        #expect(set.daily.last?.high == 130)
    }
}
