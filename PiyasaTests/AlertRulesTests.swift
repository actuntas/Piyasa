//
//  AlertRulesTests.swift
//  PiyasaTests
//
//  ATR is 100 throughout: the break band is ±15, the approach zone 25,
//  and levels within 30 of each other count as the same level.
//

import Foundation
import Testing
@testable import Piyasa

@MainActor
struct BreakTests {
    @Test func slowCrossingFiresOneBreak() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(970, 980, 990, 1000, 1010, 1014, 1016, 1020, 1030)
        #expect(h.count(.break) == 1)
        #expect(h.breaks.first?.id.hasSuffix(":up:\(h.breaks.first!.time.timeIntervalSince1970)") == true)
    }

    @Test func oscillatingInsideTheBandNeverBreaks() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(970, 990, 1010, 990, 1010, 995, 1005, 985)
        #expect(h.count(.break) == 0)
    }

    @Test func gapAcrossTheLevelBreaks() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(950, 1050)
        #expect(h.count(.break) == 1)
    }

    @Test func coldStartPastTheLevelDoesNotBreak() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(1050, 1060)
        #expect(h.count(.break) == 0)
    }

    @Test func failedBreakoutIsReportedButWhipsawsAreNot() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(950, 1050, 950)      // up, then back down: two breaks
        h.tick(1050, 950, 1050)     // same directions again, inside the cooldown
        #expect(h.count(.break) == 2)
    }

    @Test func breakIsDetectedWhileTheLevelIsMissingFromTheAnalysis() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(950)
        // A refresh with the price on the level leaves it out of the analysis.
        h.setLevels(resistance: [1200])
        h.tick(1000, 1050)
        #expect(h.count(.break) == 1)
    }

    @Test func levelIsForgottenAfterItsMemoryRunsOut() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(950)
        h.setLevels(resistance: [1200])
        h.tick(960)
        h.advance(AlertCenter.Rules.levelMemory + 60)
        h.tick(960, 1050)
        #expect(h.count(.break) == 0)
    }

    @Test func driftingLevelKeepsItsSide() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(950)
        h.setLevels(resistance: [1010])   // the next refresh moves the level a little
        h.tick(1040)
        #expect(h.count(.break) == 1)
    }

    @Test func nearbyLevelsDoNotShareState() {
        let h = AlertHarness()
        h.setLevels(resistance: [1010], support: [985])
        h.tick(950, 1040)                 // clears both
        #expect(h.count(.break) == 2)
        #expect(Set(h.breaks.map(\.id)).count == 2)
    }

    @Test func breakReadsByDirectionNotClassification() {
        let h = AlertHarness()
        h.setLevels(support: [1000])      // reclassified as support after a refresh
        h.tick(950, 1050)
        let id = h.breaks.first?.id ?? ""
        #expect(id.contains(":up:"))
    }

    @Test func cooldownSurvivesARelaunch() {
        let first = AlertHarness()
        first.setLevels(resistance: [1000])
        first.tick(950, 1050)
        #expect(first.count(.break) == 1)

        // Same defaults, fresh memory, level drifted slightly.
        let second = AlertHarness(defaults: first.defaults)
        second.setLevels(resistance: [1005])
        second.tick(950, 1050)
        #expect(second.count(.break) == 1, "only the break carried over from the first run")
    }
}

@MainActor
struct ApproachTests {
    @Test func approachFiresFromBelowResistance() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(970, 980)
        #expect(h.count(.approach) == 1)
    }

    @Test func noApproachFromTheFarSide() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(1010, 1020)
        #expect(h.count(.approach) == 0)
    }

    @Test func noApproachOnTheBreakTick() {
        let h = AlertHarness()
        h.setLevels(support: [1000])
        h.tick(1050, 984)                 // breaks down through support, lands 16 below
        #expect(h.count(.break) == 1)
        #expect(h.count(.approach) == 0)
    }

    @Test func approachHonoursItsCooldown() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(980, 970, 980, 970, 980)
        #expect(h.count(.approach) == 1)
    }

    @Test func hoveringNearTheLevelDoesNotRepeat() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        let cooldown = AlertRecord.Kind.approach.cooldown
        for _ in 0..<4 {                  // still near the level well past one cooldown
            h.tick(980)
            h.advance(cooldown / 2)
        }
        h.tick(980)
        #expect(h.count(.approach) == 1)
    }

    @Test func approachRepeatsAfterLeavingForACooldown() {
        let h = AlertHarness()
        h.setLevels(resistance: [1000])
        h.tick(980, 900)
        h.advance(AlertRecord.Kind.approach.cooldown + 60)
        h.tick(980)
        #expect(h.count(.approach) == 2)
    }
}

@MainActor
struct WallTests {
    private func walls(bidAt price: Double) -> BookWalls {
        BookWalls(binSize: 5, bidWalls: [Wall(price: price, usd: 2_000_000, multiple: 6)], askWalls: [],
                  bidShare: nil, bidNear: 0, askNear: 0, updatedAt: .now)
    }

    @Test func standingWallFiresOnce() {
        let h = AlertHarness()
        h.setLevels(support: [1000])
        h.entry.livePrice = 1050
        h.entry.walls = walls(bidAt: 1000)
        let cooldown = AlertRecord.Kind.wall.cooldown
        for _ in 0..<5 {                  // the wall stays for a day and a half
            h.center.onWalls(h.entry)
            h.advance(cooldown / 2)
        }
        #expect(h.count(.wall) == 1)
    }

    @Test func standingWallStaysQuietAcrossARelaunch() {
        let first = AlertHarness()
        first.setLevels(support: [1000])
        first.entry.walls = walls(bidAt: 1000)
        first.center.onWalls(first.entry)
        first.advance(AlertRecord.Kind.wall.cooldown / 2)
        first.center.onWalls(first.entry)

        let second = AlertHarness(defaults: first.defaults)
        second.advance(AlertRecord.Kind.wall.cooldown * 1.2)   // past the first firing's cooldown, not the renewal's
        second.setLevels(support: [1002])
        second.entry.walls = walls(bidAt: 1002)
        second.center.onWalls(second.entry)
        #expect(second.count(.wall) == 1, "only the wall carried over from the first run")
    }

    @Test func wallReturningAfterACooldownFiresAgain() {
        let h = AlertHarness()
        h.setLevels(support: [1000])
        h.entry.walls = walls(bidAt: 1000)
        h.center.onWalls(h.entry)
        h.entry.walls = walls(bidAt: 500)   // gone
        h.center.onWalls(h.entry)
        h.advance(AlertRecord.Kind.wall.cooldown + 60)
        h.entry.walls = walls(bidAt: 1000)
        h.center.onWalls(h.entry)
        #expect(h.count(.wall) == 2)
    }
}

@MainActor
struct WeakLevelTests {
    @Test func weakLevelsAreIgnored() {
        let h = AlertHarness()
        h.entry.analysis = Analysis(
            price: 900, atr: 100, sma20: nil, sma50: nil, sma200: nil, ema21Intraday: nil,
            rsiDaily: 50, rsiIntraday: 50,
            resistance: [Level(price: 1000, strength: 1, sources: ["weak"])], support: [],
            high52w: 2000, low52w: 100, volatility30d: 0.5,
            change7d: nil, change30d: nil, change90d: nil, trendScore: 0
        )
        h.tick(950, 1050, 980)
        #expect(h.center.history.isEmpty)
    }
}
