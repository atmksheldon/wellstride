import Foundation

// MARK: - Recovery Tier

enum RecoveryTier: String, Codable, CaseIterable {
    case build    // 80-100: high intensity ok
    case maintain // 50-79: moderate intensity
    case restore  // 20-49: gentle movement
    case rest     // 0-19: stretching & breathing only

    var label: String {
        switch self {
        case .build: "BUILD"
        case .maintain: "MAINTAIN"
        case .restore: "RESTORE"
        case .rest: "REST"
        }
    }

    var description: String {
        switch self {
        case .build: "Your body is recovered. Time to push."
        case .maintain: "Solid recovery. Stay consistent."
        case .restore: "Your body needs gentle movement today."
        case .rest: "Rest is training. Breathe and stretch."
        }
    }

    var color: String {
        switch self {
        case .build: "tierBuild"
        case .maintain: "tierMaintain"
        case .restore: "tierRestore"
        case .rest: "tierRest"
        }
    }

    var durationRange: ClosedRange<Int> {
        switch self {
        case .build: 30...45
        case .maintain: 25...35
        case .restore: 20...30
        case .rest: 10...15
        }
    }

    var targetHRPercent: ClosedRange<Double> {
        switch self {
        case .build: 0.65...0.80
        case .maintain: 0.60...0.70
        case .restore: 0.50...0.60
        case .rest: 0.0...0.50
        }
    }
}

// MARK: - Daily Recovery Snapshot

struct DailyRecovery: Codable, Identifiable {
    let id: UUID
    let date: Date

    // HRV
    let hrvValue: Double          // SDNN in ms
    let hrvBaseline: Double       // 30-day rolling avg
    let hrvDelta: Double          // % deviation from baseline

    // Resting Heart Rate
    let restingHR: Double
    let restingHRBaseline: Double
    let restingHRDelta: Double    // bpm above/below baseline

    // Sleep
    let sleepDuration: TimeInterval  // seconds
    let deepSleepPct: Double
    let remSleepPct: Double
    let sleepConsistency: Double     // 0-1 bedtime regularity

    // Training Load
    let priorDayLoad: Double         // training impulse
    let acuteChronicRatio: Double    // 7d avg / 28d avg

    // Computed
    let recoveryScore: Int           // 0-100
    let tier: RecoveryTier

    init(
        date: Date,
        hrvValue: Double,
        hrvBaseline: Double,
        restingHR: Double,
        restingHRBaseline: Double,
        sleepDuration: TimeInterval,
        deepSleepPct: Double,
        remSleepPct: Double,
        sleepConsistency: Double,
        priorDayLoad: Double,
        acuteChronicRatio: Double
    ) {
        self.id = UUID()
        self.date = date
        self.hrvValue = hrvValue
        self.hrvBaseline = hrvBaseline
        self.hrvDelta = hrvBaseline > 0 ? ((hrvValue - hrvBaseline) / hrvBaseline) * 100 : 0
        self.restingHR = restingHR
        self.restingHRBaseline = restingHRBaseline
        self.restingHRDelta = restingHR - restingHRBaseline
        self.sleepDuration = sleepDuration
        self.deepSleepPct = deepSleepPct
        self.remSleepPct = remSleepPct
        self.sleepConsistency = sleepConsistency
        self.priorDayLoad = priorDayLoad
        self.acuteChronicRatio = acuteChronicRatio

        let score = RecoveryScoreCalculator.calculate(
            hrvDelta: hrvBaseline > 0 ? ((hrvValue - hrvBaseline) / hrvBaseline) * 100 : 0,
            restingHRDelta: restingHR - restingHRBaseline,
            sleepDuration: sleepDuration,
            deepSleepPct: deepSleepPct,
            remSleepPct: remSleepPct,
            sleepConsistency: sleepConsistency,
            acuteChronicRatio: acuteChronicRatio
        )
        self.recoveryScore = score
        self.tier = RecoveryTier.from(score: score)
    }
}

extension RecoveryTier {
    static func from(score: Int) -> RecoveryTier {
        switch score {
        case 80...100: .build
        case 50..<80:  .maintain
        case 20..<50:  .restore
        default:       .rest
        }
    }
}

// MARK: - Functional Age

struct FunctionalAge: Codable, Identifiable {
    let id: UUID
    let date: Date
    let chronologicalAge: Int
    let functionalAge: Double
    let offset: Double

    let vo2MaxPercentile: Double
    let restingHRPercentile: Double
    let hrvPercentile: Double
    let walkingSpeedPercentile: Double
    let cardioRecoveryPercentile: Double
    let consistencyBonus: Double

    init(
        date: Date,
        chronologicalAge: Int,
        vo2MaxPercentile: Double,
        restingHRPercentile: Double,
        hrvPercentile: Double,
        walkingSpeedPercentile: Double,
        cardioRecoveryPercentile: Double,
        consistencyBonus: Double
    ) {
        self.id = UUID()
        self.date = date
        self.chronologicalAge = chronologicalAge
        self.vo2MaxPercentile = vo2MaxPercentile
        self.restingHRPercentile = restingHRPercentile
        self.hrvPercentile = hrvPercentile
        self.walkingSpeedPercentile = walkingSpeedPercentile
        self.cardioRecoveryPercentile = cardioRecoveryPercentile
        self.consistencyBonus = consistencyBonus

        self.offset = FunctionalAgeCalculator.calculateOffset(
            vo2MaxPercentile: vo2MaxPercentile,
            restingHRPercentile: restingHRPercentile,
            hrvPercentile: hrvPercentile,
            walkingSpeedPercentile: walkingSpeedPercentile,
            cardioRecoveryPercentile: cardioRecoveryPercentile,
            consistencyBonus: consistencyBonus
        )
        self.functionalAge = Double(chronologicalAge) - self.offset
    }
}
