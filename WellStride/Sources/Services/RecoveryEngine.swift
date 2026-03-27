import Foundation
import SwiftUI

// MARK: - Recovery Score Calculator (Pure Math, No AI)

enum RecoveryScoreCalculator {

    /// Calculate recovery score from component metrics.
    /// All weights based on sports science literature (Plews et al., Buchheit 2014).
    static func calculate(
        hrvDelta: Double,
        restingHRDelta: Double,
        sleepDuration: TimeInterval,
        deepSleepPct: Double,
        remSleepPct: Double,
        sleepConsistency: Double,
        acuteChronicRatio: Double
    ) -> Int {

        // --- HRV Component (40% weight) ---
        let hrvScore: Double
        if hrvDelta >= 15 {
            hrvScore = 100
        } else if hrvDelta >= 0 {
            hrvScore = 70 + (hrvDelta / 15.0) * 30
        } else if hrvDelta >= -20 {
            hrvScore = 70 + (hrvDelta / 20.0) * 50
        } else {
            hrvScore = max(0, 20 + (hrvDelta + 20) * 1.0)
        }

        // --- Resting HR Component (25% weight) ---
        let rhrScore: Double
        if restingHRDelta <= 0 {
            rhrScore = 100
        } else if restingHRDelta <= 5 {
            rhrScore = 100 - (restingHRDelta / 5.0) * 50
        } else if restingHRDelta <= 10 {
            rhrScore = 50 - ((restingHRDelta - 5) / 5.0) * 35
        } else {
            rhrScore = max(0, 15 - (restingHRDelta - 10) * 3)
        }

        // --- Sleep Component (25% weight) ---
        let sleepHours = sleepDuration / 3600.0

        let durationScore: Double
        if sleepHours >= 7 && sleepHours <= 9 {
            durationScore = 100
        } else if sleepHours >= 6 {
            durationScore = 50 + (sleepHours - 6) * 50
        } else if sleepHours >= 5 {
            durationScore = (sleepHours - 5) * 50
        } else {
            durationScore = 0
        }

        let combinedQuality = deepSleepPct + remSleepPct
        let qualityScore: Double
        if combinedQuality >= 0.40 {
            qualityScore = 100
        } else if combinedQuality >= 0.20 {
            qualityScore = (combinedQuality - 0.20) / 0.20 * 100
        } else {
            qualityScore = combinedQuality / 0.20 * 50
        }

        let sleepScore = durationScore * 0.60 + qualityScore * 0.30 + sleepConsistency * 100 * 0.10

        // --- Training Load Component (10% weight) ---
        let loadScore: Double
        if acuteChronicRatio >= 0.8 && acuteChronicRatio <= 1.3 {
            loadScore = 100
        } else if acuteChronicRatio < 0.8 {
            loadScore = max(60, 100 - (0.8 - acuteChronicRatio) * 100)
        } else {
            loadScore = max(0, 100 - (acuteChronicRatio - 1.3) * 150)
        }

        // --- Weighted composite ---
        let composite = hrvScore * 0.40
            + rhrScore * 0.25
            + sleepScore * 0.25
            + loadScore * 0.10

        return Int(min(100, max(0, composite.rounded())))
    }
}

// MARK: - Functional Age Calculator

enum FunctionalAgeCalculator {

    static func calculateOffset(
        vo2MaxPercentile: Double,
        restingHRPercentile: Double,
        hrvPercentile: Double,
        walkingSpeedPercentile: Double,
        cardioRecoveryPercentile: Double,
        consistencyBonus: Double
    ) -> Double {
        func percentileToOffset(_ percentile: Double) -> Double {
            if percentile >= 0.5 {
                let normalized = (percentile - 0.5) / 0.4
                return min(normalized, 1.0) * -8.0
            } else {
                let normalized = (0.5 - percentile) / 0.4
                return min(normalized, 1.0) * 5.0
            }
        }

        let vo2Offset = percentileToOffset(vo2MaxPercentile) * 0.35
        let rhrOffset = percentileToOffset(restingHRPercentile) * 0.20
        let hrvOffset = percentileToOffset(hrvPercentile) * 0.15
        let walkOffset = percentileToOffset(walkingSpeedPercentile) * 0.15
        let cardioOffset = percentileToOffset(cardioRecoveryPercentile) * 0.10
        let consistencyOffset = consistencyBonus * -1.0 * 0.05

        let totalOffset = vo2Offset + rhrOffset + hrvOffset + walkOffset + cardioOffset + consistencyOffset
        return -totalOffset
    }
}

// MARK: - Age/Sex Normative Tables (ACSM, Nunan et al., NIA)

enum NormativeTables {

    /// VO2 Max percentile for age/sex (ACSM Guidelines, 8th edition)
    /// Returns 0-1 percentile
    static func vo2MaxPercentile(vo2Max: Double, age: Int, sex: BiologicalSex) -> Double {
        // Simplified percentile brackets by age group
        // These are interpolated from ACSM normative data
        let benchmarks: (p10: Double, p25: Double, p50: Double, p75: Double, p90: Double)

        switch (sex, age) {
        case (.male, ..<50):
            benchmarks = (28, 32, 36, 42, 48)
        case (.male, 50..<60):
            benchmarks = (22, 26, 31, 36, 41)
        case (.male, 60..<70):
            benchmarks = (18, 22, 27, 32, 36)
        case (.male, _):
            benchmarks = (15, 19, 23, 28, 32)
        case (.female, ..<50):
            benchmarks = (22, 26, 30, 35, 40)
        case (.female, 50..<60):
            benchmarks = (18, 22, 26, 31, 35)
        case (.female, 60..<70):
            benchmarks = (15, 18, 22, 27, 31)
        case (.female, _):
            benchmarks = (13, 16, 19, 24, 28)
        case (.notSet, _):
            benchmarks = (20, 24, 29, 34, 39)
        }

        return valueToPercentile(vo2Max, benchmarks: benchmarks)
    }

    /// Resting HR percentile (AHA ranges). Lower HR = higher percentile (better).
    static func restingHRPercentile(rhr: Double, age: Int) -> Double {
        // Lower is better — invert the scale
        // p10 = worst (high HR), p90 = best (low HR)
        let benchmarks: (p10: Double, p25: Double, p50: Double, p75: Double, p90: Double)

        switch age {
        case ..<50:  benchmarks = (84, 76, 70, 64, 56)
        case 50..<60: benchmarks = (82, 74, 68, 62, 56)
        case 60..<70: benchmarks = (80, 73, 67, 61, 55)
        default:      benchmarks = (78, 72, 66, 60, 54)
        }

        // Inverted: lower RHR = higher percentile
        return 1.0 - valueToPercentile(rhr, benchmarks: benchmarks)
    }

    /// HRV (SDNN) percentile by age (Nunan et al. 2010)
    static func hrvPercentile(sdnn: Double, age: Int) -> Double {
        let benchmarks: (p10: Double, p25: Double, p50: Double, p75: Double, p90: Double)

        switch age {
        case ..<50:  benchmarks = (20, 30, 42, 58, 80)
        case 50..<60: benchmarks = (15, 24, 35, 50, 68)
        case 60..<70: benchmarks = (12, 20, 30, 42, 58)
        default:      benchmarks = (10, 16, 25, 36, 50)
        }

        return valueToPercentile(sdnn, benchmarks: benchmarks)
    }

    /// Walking speed percentile (NIA gait speed norms)
    static func walkingSpeedPercentile(speedMS: Double, age: Int, sex: BiologicalSex) -> Double {
        // Speed in m/s. Normal gait speed for older adults: 1.0-1.4 m/s
        let benchmarks: (p10: Double, p25: Double, p50: Double, p75: Double, p90: Double)

        switch (sex, age) {
        case (.male, ..<60):   benchmarks = (0.9, 1.1, 1.3, 1.45, 1.6)
        case (.male, 60..<70): benchmarks = (0.8, 1.0, 1.2, 1.35, 1.5)
        case (.male, _):       benchmarks = (0.6, 0.85, 1.05, 1.2, 1.35)
        case (.female, ..<60):   benchmarks = (0.8, 1.0, 1.2, 1.35, 1.5)
        case (.female, 60..<70): benchmarks = (0.7, 0.9, 1.1, 1.25, 1.4)
        case (.female, _):       benchmarks = (0.5, 0.75, 0.95, 1.1, 1.25)
        case (.notSet, _):       benchmarks = (0.7, 0.95, 1.15, 1.3, 1.45)
        }

        return valueToPercentile(speedMS, benchmarks: benchmarks)
    }

    /// Map a value to a 0-1 percentile given 5 benchmark points
    private static func valueToPercentile(
        _ value: Double,
        benchmarks: (p10: Double, p25: Double, p50: Double, p75: Double, p90: Double)
    ) -> Double {
        if value <= benchmarks.p10 { return 0.05 }
        if value <= benchmarks.p25 {
            return 0.10 + (value - benchmarks.p10) / (benchmarks.p25 - benchmarks.p10) * 0.15
        }
        if value <= benchmarks.p50 {
            return 0.25 + (value - benchmarks.p25) / (benchmarks.p50 - benchmarks.p25) * 0.25
        }
        if value <= benchmarks.p75 {
            return 0.50 + (value - benchmarks.p50) / (benchmarks.p75 - benchmarks.p50) * 0.25
        }
        if value <= benchmarks.p90 {
            return 0.75 + (value - benchmarks.p75) / (benchmarks.p90 - benchmarks.p75) * 0.15
        }
        return 0.95
    }
}

// MARK: - Recovery Engine (Orchestrator)

@MainActor
final class RecoveryEngine: ObservableObject {
    @Published var todayRecovery: DailyRecovery?
    @Published var recoveryHistory: [DailyRecovery] = []
    @Published var functionalAge: FunctionalAge?
    @Published var isLoading = false
    @Published var hasRealData = false

    private static let historyKey = "recoveryHistory"
    private static let functionalAgeKey = "functionalAge"

    init() {
        loadHistory()
    }

    // MARK: - Calculate Today's Recovery + Functional Age

    func calculateToday(from healthService: HealthKitService, profile: UserProfile) async {
        isLoading = true
        defer { isLoading = false }

        await healthService.refreshAll()

        // Check if we have real data
        let hasHealthData = healthService.latestHRV > 0 || healthService.latestRestingHR > 0 || healthService.latestSleepDuration > 0

        if !hasHealthData {
            // No Apple Watch data — use manual fallback or demo
            hasRealData = false
            return
        }

        hasRealData = true

        // Fetch baselines
        let hrvBaseline = await healthService.fetchRollingAverage(
            identifier: .heartRateVariabilitySDNN,
            unit: .secondUnit(with: .milli),
            days: 30
        ) ?? healthService.latestHRV

        let rhrBaseline = await healthService.fetchRollingAverage(
            identifier: .restingHeartRate,
            unit: .count().unitDivided(by: .minute()),
            days: 30
        ) ?? healthService.latestRestingHR

        // Training load (acute:chronic)
        let energyData = await healthService.fetchActiveEnergy(days: 28)
        let acuteChronicRatio = calculateACRatio(energyData: energyData)

        // Yesterday's load
        guard let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date()) else { return }
        let yesterdayKey = Calendar.current.startOfDay(for: yesterday)
        let priorDayLoad = energyData[yesterdayKey] ?? 0

        // Sleep consistency from bedtime regularity
        let sleepConsistency = await healthService.fetchSleepConsistency(days: 7)

        let recovery = DailyRecovery(
            date: Date(),
            hrvValue: healthService.latestHRV,
            hrvBaseline: hrvBaseline,
            restingHR: healthService.latestRestingHR,
            restingHRBaseline: rhrBaseline,
            sleepDuration: healthService.latestSleepDuration,
            deepSleepPct: healthService.latestDeepSleepPct,
            remSleepPct: healthService.latestRemSleepPct,
            sleepConsistency: sleepConsistency,
            priorDayLoad: priorDayLoad,
            acuteChronicRatio: acuteChronicRatio
        )

        todayRecovery = recovery
        appendToHistory(recovery)

        // Calculate Functional Age
        await calculateFunctionalAge(from: healthService, profile: profile)
    }

    // MARK: - Manual Recovery (No Apple Watch fallback)

    func calculateFromManualInput(
        sleepHours: Double,
        feelingScore: Int, // 1-5 subjective
        profile: UserProfile
    ) {
        // Map subjective feeling to approximate HRV/RHR deltas
        let hrvDelta: Double = Double(feelingScore - 3) * 8.0 // -16 to +16
        let rhrDelta: Double = Double(3 - feelingScore) * 3.0 // -6 to +6

        let recovery = DailyRecovery(
            date: Date(),
            hrvValue: 0,
            hrvBaseline: 0,
            restingHR: 0,
            restingHRBaseline: 0,
            sleepDuration: sleepHours * 3600,
            deepSleepPct: 0.20, // assume average
            remSleepPct: 0.20,
            sleepConsistency: 0.7,
            priorDayLoad: 0,
            acuteChronicRatio: 1.0
        )

        // Override with manual-derived score
        let manualScore = RecoveryScoreCalculator.calculate(
            hrvDelta: hrvDelta,
            restingHRDelta: rhrDelta,
            sleepDuration: sleepHours * 3600,
            deepSleepPct: 0.20,
            remSleepPct: 0.20,
            sleepConsistency: 0.7,
            acuteChronicRatio: 1.0
        )

        let manualRecovery = DailyRecovery(
            date: Date(),
            hrvValue: 0,
            hrvBaseline: 0,
            restingHR: 0,
            restingHRBaseline: 0,
            sleepDuration: sleepHours * 3600,
            deepSleepPct: 0.20,
            remSleepPct: 0.20,
            sleepConsistency: 0.7,
            priorDayLoad: 0,
            acuteChronicRatio: 1.0
        )

        todayRecovery = manualRecovery
        hasRealData = true
        appendToHistory(manualRecovery)
    }

    // MARK: - Functional Age Calculation

    private func calculateFunctionalAge(from healthService: HealthKitService, profile: UserProfile) async {
        let age = profile.chronologicalAge
        let sex = profile.biologicalSex

        let vo2Pct = healthService.latestVO2Max > 0
            ? NormativeTables.vo2MaxPercentile(vo2Max: healthService.latestVO2Max, age: age, sex: sex)
            : 0.5

        let rhrPct = healthService.latestRestingHR > 0
            ? NormativeTables.restingHRPercentile(rhr: healthService.latestRestingHR, age: age)
            : 0.5

        let hrvPct = healthService.latestHRV > 0
            ? NormativeTables.hrvPercentile(sdnn: healthService.latestHRV, age: age)
            : 0.5

        let walkPct = healthService.latestWalkingSpeed > 0
            ? NormativeTables.walkingSpeedPercentile(speedMS: healthService.latestWalkingSpeed, age: age, sex: sex)
            : 0.5

        // Cardio recovery — would need post-workout HR drop data
        // For now use RHR as proxy (correlates strongly)
        let cardioPct = rhrPct

        // Consistency: workouts completed in last 28 days
        let recentWorkouts = recoveryHistory.filter {
            $0.date > (Calendar.current.date(byAdding: .day, value: -28, to: Date()) ?? Date())
        }.count
        let consistencyBonus = min(1.0, Double(recentWorkouts) / 16.0) // 4/week * 4 weeks = 16

        let fa = FunctionalAge(
            date: Date(),
            chronologicalAge: age,
            vo2MaxPercentile: vo2Pct,
            restingHRPercentile: rhrPct,
            hrvPercentile: hrvPct,
            walkingSpeedPercentile: walkPct,
            cardioRecoveryPercentile: cardioPct,
            consistencyBonus: consistencyBonus
        )

        functionalAge = fa
        saveFunctionalAge(fa)
    }

    // MARK: - Acute:Chronic Ratio

    private func calculateACRatio(energyData: [Date: Double]) -> Double {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        var acute7d: Double = 0
        var chronic28d: Double = 0

        for dayOffset in 1...28 {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let dayKey = calendar.startOfDay(for: date)
            let energy = energyData[dayKey] ?? 0

            if dayOffset <= 7 {
                acute7d += energy
            }
            chronic28d += energy
        }

        let acuteAvg = acute7d / 7.0
        let chronicAvg = chronic28d / 28.0

        guard chronicAvg > 0 else { return 1.0 }
        return acuteAvg / chronicAvg
    }

    // MARK: - History Persistence

    private func appendToHistory(_ recovery: DailyRecovery) {
        // Replace if same day exists
        let calendar = Calendar.current
        recoveryHistory.removeAll {
            calendar.isDate($0.date, inSameDayAs: recovery.date)
        }
        recoveryHistory.append(recovery)

        // Keep last 90 days
        guard let cutoff = calendar.date(byAdding: .day, value: -90, to: Date()) else { return }
        recoveryHistory.removeAll { $0.date < cutoff }

        saveHistory()
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(recoveryHistory) {
            UserDefaults.standard.set(data, forKey: Self.historyKey)
        }
    }

    private func loadHistory() {
        if let data = UserDefaults.standard.data(forKey: Self.historyKey),
           let decoded = try? JSONDecoder().decode([DailyRecovery].self, from: data) {
            recoveryHistory = decoded
        }
        if let data = UserDefaults.standard.data(forKey: Self.functionalAgeKey),
           let decoded = try? JSONDecoder().decode(FunctionalAge.self, from: data) {
            functionalAge = decoded
        }
    }

    private func saveFunctionalAge(_ fa: FunctionalAge) {
        if let data = try? JSONEncoder().encode(fa) {
            UserDefaults.standard.set(data, forKey: Self.functionalAgeKey)
        }
    }
}
