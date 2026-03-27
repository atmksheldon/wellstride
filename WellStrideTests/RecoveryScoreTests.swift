import XCTest
@testable import WellStride

final class RecoveryScoreTests: XCTestCase {

    // MARK: - Perfect Recovery

    func testPerfectRecovery() {
        let score = RecoveryScoreCalculator.calculate(
            hrvDelta: 15,           // HRV 15% above baseline
            restingHRDelta: -2,     // RHR 2 below baseline
            sleepDuration: 8 * 3600,
            deepSleepPct: 0.22,
            remSleepPct: 0.23,
            sleepConsistency: 0.9,
            acuteChronicRatio: 1.0
        )
        XCTAssertGreaterThanOrEqual(score, 90, "Perfect conditions should yield BUILD tier")
        XCTAssertEqual(RecoveryTier.from(score: score), .build)
    }

    // MARK: - Poor Recovery

    func testPoorRecovery() {
        let score = RecoveryScoreCalculator.calculate(
            hrvDelta: -25,          // HRV way below baseline
            restingHRDelta: 12,     // RHR elevated
            sleepDuration: 4 * 3600,
            deepSleepPct: 0.08,
            remSleepPct: 0.10,
            sleepConsistency: 0.3,
            acuteChronicRatio: 1.8  // Overreaching
        )
        XCTAssertLessThan(score, 30, "Poor conditions should yield REST or RESTORE tier")
    }

    // MARK: - Average Recovery

    func testAverageRecovery() {
        let score = RecoveryScoreCalculator.calculate(
            hrvDelta: 0,            // At baseline
            restingHRDelta: 0,      // At baseline
            sleepDuration: 7 * 3600,
            deepSleepPct: 0.18,
            remSleepPct: 0.20,
            sleepConsistency: 0.7,
            acuteChronicRatio: 1.0
        )
        XCTAssertGreaterThanOrEqual(score, 50)
        XCTAssertLessThanOrEqual(score, 80)
    }

    // MARK: - Score Bounds

    func testScoreNeverExceeds100() {
        let score = RecoveryScoreCalculator.calculate(
            hrvDelta: 50,
            restingHRDelta: -10,
            sleepDuration: 10 * 3600,
            deepSleepPct: 0.50,
            remSleepPct: 0.50,
            sleepConsistency: 1.0,
            acuteChronicRatio: 1.0
        )
        XCTAssertLessThanOrEqual(score, 100)
    }

    func testScoreNeverBelowZero() {
        let score = RecoveryScoreCalculator.calculate(
            hrvDelta: -50,
            restingHRDelta: 20,
            sleepDuration: 0,
            deepSleepPct: 0,
            remSleepPct: 0,
            sleepConsistency: 0,
            acuteChronicRatio: 3.0
        )
        XCTAssertGreaterThanOrEqual(score, 0)
    }

    // MARK: - Tier Mapping

    func testTierMapping() {
        XCTAssertEqual(RecoveryTier.from(score: 100), .build)
        XCTAssertEqual(RecoveryTier.from(score: 80), .build)
        XCTAssertEqual(RecoveryTier.from(score: 79), .maintain)
        XCTAssertEqual(RecoveryTier.from(score: 50), .maintain)
        XCTAssertEqual(RecoveryTier.from(score: 49), .restore)
        XCTAssertEqual(RecoveryTier.from(score: 20), .restore)
        XCTAssertEqual(RecoveryTier.from(score: 19), .rest)
        XCTAssertEqual(RecoveryTier.from(score: 0), .rest)
    }

    // MARK: - Functional Age

    func testFunctionalAgeYounger() {
        let offset = FunctionalAgeCalculator.calculateOffset(
            vo2MaxPercentile: 0.85,
            restingHRPercentile: 0.80,
            hrvPercentile: 0.75,
            walkingSpeedPercentile: 0.80,
            cardioRecoveryPercentile: 0.70,
            consistencyBonus: 0.8
        )
        XCTAssertGreaterThan(offset, 0, "High percentiles should yield younger functional age")
    }

    func testFunctionalAgeOlder() {
        let offset = FunctionalAgeCalculator.calculateOffset(
            vo2MaxPercentile: 0.15,
            restingHRPercentile: 0.20,
            hrvPercentile: 0.10,
            walkingSpeedPercentile: 0.15,
            cardioRecoveryPercentile: 0.20,
            consistencyBonus: 0
        )
        XCTAssertLessThan(offset, 0, "Low percentiles should yield older functional age")
    }
}
