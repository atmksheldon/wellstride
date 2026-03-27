import Foundation
import HealthKit

@MainActor
final class HealthKitService: ObservableObject {
    private let store = HKHealthStore()

    @Published var isAuthorized = false
    // Watch-sourced
    @Published var latestHRV: Double = 0
    @Published var latestRestingHR: Double = 0
    @Published var latestVO2Max: Double = 0
    @Published var latestSleepDuration: TimeInterval = 0
    @Published var latestDeepSleepPct: Double = 0
    @Published var latestRemSleepPct: Double = 0
    // Phone-sourced (motion coprocessor + barometer)
    @Published var latestWalkingSpeed: Double = 0 // m/s
    @Published var latestStepCount: Double = 0     // today's steps
    @Published var latestFlightsClimbed: Double = 0
    @Published var latestWalkingSteadiness: Double = 0 // 0-1
    @Published var latestWalkingAsymmetry: Double = 0  // percentage
    @Published var latestDistanceWalking: Double = 0   // meters today

    // MARK: - HealthKit Types We Read

    private static let readTypes: Set<HKObjectType> = {
        let quantities: [HKQuantityTypeIdentifier] = [
            // Watch-sourced
            .heartRateVariabilitySDNN,
            .restingHeartRate,
            .heartRate,
            .vo2Max,
            .walkingHeartRateAverage,
            // Phone-sourced (iPhone motion coprocessor + barometer)
            .stepCount,
            .distanceWalkingRunning,
            .flightsClimbed,
            .walkingSpeed,
            .walkingDoubleSupportPercentage,
            .walkingStepLength,
            .walkingAsymmetryPercentage,
            .stairAscentSpeed,
            .activeEnergyBurned,
            .appleExerciseTime,
            .appleWalkingSteadiness,
        ]
        let categories: [HKCategoryTypeIdentifier] = [
            .sleepAnalysis,
        ]

        var types = Set<HKObjectType>()
        for id in quantities {
            if let t = HKQuantityType.quantityType(forIdentifier: id) {
                types.insert(t)
            }
        }
        for id in categories {
            if let t = HKCategoryType.categoryType(forIdentifier: id) {
                types.insert(t)
            }
        }
        return types
    }()

    // We write workout data back
    private static let writeTypes: Set<HKSampleType> = {
        var types = Set<HKSampleType>()
        if let t = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) {
            types.insert(t)
        }
        types.insert(HKObjectType.workoutType())
        return types
    }()

    // MARK: - Authorization

    func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }

        do {
            try await store.requestAuthorization(
                toShare: Self.writeTypes,
                read: Self.readTypes
            )
            isAuthorized = true
        } catch {
            #if DEBUG
            print("HealthKit authorization failed: \(error.localizedDescription)")
            #endif
        }
    }

    // MARK: - Query Latest Value

    func fetchLatestQuantity(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit
    ) async -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else {
            return nil
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: Calendar.current.date(byAdding: .day, value: -1, to: Date()),
            end: Date(),
            options: .strictEndDate
        )

        let sortDescriptor = NSSortDescriptor(
            key: HKSampleSortIdentifierStartDate,
            ascending: false
        )

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: 1,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, _ in
                guard let sample = samples?.first as? HKQuantitySample else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: sample.quantity.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    // MARK: - Rolling Average (for baselines)

    func fetchRollingAverage(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        days: Int = 30
    ) async -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else {
            return nil
        }

        guard let startDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) else { return nil }
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: Date(),
            options: .strictEndDate
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate
            ) { _, statistics, _ in
                guard let avg = statistics?.averageQuantity() else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: avg.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    // MARK: - Sleep Analysis

    func fetchLastNightSleep() async -> (duration: TimeInterval, deepPct: Double, remPct: Double)? {
        guard let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else {
            return nil
        }

        // Look at the last 24 hours
        guard let startDate = Calendar.current.date(byAdding: .hour, value: -24, to: Date()) else { return nil }
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: Date(),
            options: .strictEndDate
        )

        let sortDescriptor = NSSortDescriptor(
            key: HKSampleSortIdentifierStartDate,
            ascending: true
        )

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, _ in
                guard let samples = samples as? [HKCategorySample], !samples.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }

                var totalSleep: TimeInterval = 0
                var deepSleep: TimeInterval = 0
                var remSleep: TimeInterval = 0

                for sample in samples {
                    let duration = sample.endDate.timeIntervalSince(sample.startDate)

                    switch sample.value {
                    case HKCategoryValueSleepAnalysis.asleepDeep.rawValue:
                        deepSleep += duration
                        totalSleep += duration
                    case HKCategoryValueSleepAnalysis.asleepREM.rawValue:
                        remSleep += duration
                        totalSleep += duration
                    case HKCategoryValueSleepAnalysis.asleepCore.rawValue:
                        totalSleep += duration
                    case HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue:
                        totalSleep += duration
                    default:
                        break // inBed, awake
                    }
                }

                guard totalSleep > 0 else {
                    continuation.resume(returning: nil)
                    return
                }

                let deepPct = deepSleep / totalSleep
                let remPct = remSleep / totalSleep

                continuation.resume(returning: (totalSleep, deepPct, remPct))
            }
            store.execute(query)
        }
    }

    // MARK: - Active Energy for Training Load

    func fetchActiveEnergy(days: Int) async -> [Date: Double] {
        guard let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else {
            return [:]
        }

        let calendar = Calendar.current
        guard let startDate = calendar.date(byAdding: .day, value: -days, to: Date()) else { return [:] }
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: Date(),
            options: .strictEndDate
        )

        let interval = DateComponents(day: 1)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                anchorDate: calendar.startOfDay(for: startDate),
                intervalComponents: interval
            )

            query.initialResultsHandler = { _, collection, _ in
                var results: [Date: Double] = [:]
                collection?.enumerateStatistics(from: startDate, to: Date()) { stats, _ in
                    if let sum = stats.sumQuantity() {
                        let day = calendar.startOfDay(for: stats.startDate)
                        results[day] = sum.doubleValue(for: .kilocalorie())
                    }
                }
                continuation.resume(returning: results)
            }
            store.execute(query)
        }
    }

    // MARK: - Sleep Consistency (Bedtime Regularity)

    func fetchSleepConsistency(days: Int = 7) async -> Double {
        guard let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else {
            return 0.5
        }

        let calendar = Calendar.current
        guard let startDate = calendar.date(byAdding: .day, value: -days, to: Date()) else { return 0.5 }
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: Date(),
            options: .strictEndDate
        )

        let sortDescriptor = NSSortDescriptor(
            key: HKSampleSortIdentifierStartDate,
            ascending: true
        )

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, _ in
                guard let samples = samples as? [HKCategorySample], !samples.isEmpty else {
                    continuation.resume(returning: 0.5)
                    return
                }

                // Find the first sleep sample per night (bedtime)
                var bedtimes: [Date] = []
                var lastDate: Date?

                for sample in samples {
                    let sampleDay = calendar.startOfDay(for: sample.startDate)
                    if lastDate.map({ calendar.isDate(sampleDay, inSameDayAs: $0) }) != true {
                        bedtimes.append(sample.startDate)
                        lastDate = sampleDay
                    }
                }

                guard bedtimes.count >= 2 else {
                    continuation.resume(returning: 0.5)
                    return
                }

                // Calculate standard deviation of bedtime (hour of day)
                let bedtimeHours = bedtimes.map { date -> Double in
                    let comps = calendar.dateComponents([.hour, .minute], from: date)
                    var hour = Double(comps.hour ?? 22) + Double(comps.minute ?? 0) / 60.0
                    // Normalize around midnight (e.g., 23:00 = -1, 01:00 = 1)
                    if hour > 12 { hour -= 24 }
                    return hour
                }

                let mean = bedtimeHours.reduce(0, +) / Double(bedtimeHours.count)
                let variance = bedtimeHours.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(bedtimeHours.count)
                let stdDev = sqrt(variance)

                // Map stdDev to 0-1 score: 0 hours stdDev = 1.0, 2+ hours = 0.0
                let consistency = max(0, min(1, 1.0 - stdDev / 2.0))
                continuation.resume(returning: consistency)
            }
            store.execute(query)
        }
    }

    // MARK: - Refresh All Latest Data

    func refreshAll() async {
        // Watch-sourced
        async let hrv = fetchLatestQuantity(
            identifier: .heartRateVariabilitySDNN,
            unit: .secondUnit(with: .milli)
        )
        async let rhr = fetchLatestQuantity(
            identifier: .restingHeartRate,
            unit: .count().unitDivided(by: .minute())
        )
        async let vo2 = fetchLatestQuantity(
            identifier: .vo2Max,
            unit: HKUnit(from: "mL/kg*min")
        )
        async let sleep = fetchLastNightSleep()

        // Phone-sourced (these work without Apple Watch)
        async let walkSpeed = fetchLatestQuantity(
            identifier: .walkingSpeed,
            unit: HKUnit.meter().unitDivided(by: .second())
        )
        async let steps = fetchTodaySum(identifier: .stepCount, unit: .count())
        async let flights = fetchTodaySum(identifier: .flightsClimbed, unit: .count())
        async let distance = fetchTodaySum(identifier: .distanceWalkingRunning, unit: .meter())
        async let steadiness = fetchLatestQuantity(
            identifier: .appleWalkingSteadiness,
            unit: .percent()
        )
        async let asymmetry = fetchLatestQuantity(
            identifier: .walkingAsymmetryPercentage,
            unit: .percent()
        )

        if let h = await hrv { latestHRV = h }
        if let r = await rhr { latestRestingHR = r }
        if let v = await vo2 { latestVO2Max = v }
        if let w = await walkSpeed { latestWalkingSpeed = w }
        if let s = await sleep {
            latestSleepDuration = s.duration
            latestDeepSleepPct = s.deepPct
            latestRemSleepPct = s.remPct
        }

        // Phone metrics
        latestStepCount = await steps ?? 0
        latestFlightsClimbed = await flights ?? 0
        latestDistanceWalking = await distance ?? 0
        if let st = await steadiness { latestWalkingSteadiness = st }
        if let as_ = await asymmetry { latestWalkingAsymmetry = as_ }
    }

    // MARK: - Today's Cumulative Sum (Steps, Flights, Distance)

    func fetchTodaySum(identifier: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else {
            return nil
        }

        let startOfDay = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: Date(),
            options: .strictEndDate
        )

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate
            ) { _, statistics, _ in
                guard let sum = statistics?.sumQuantity() else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: sum.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    // MARK: - Save Heart Rate to HealthKit (from camera measurement)

    func saveHeartRate(bpm: Double) async {
        guard let type = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return }

        let quantity = HKQuantity(
            unit: HKUnit.count().unitDivided(by: .minute()),
            doubleValue: bpm
        )
        let sample = HKQuantitySample(
            type: type,
            quantity: quantity,
            start: Date(),
            end: Date()
        )

        do {
            try await store.save(sample)
        } catch {
            #if DEBUG
            print("Failed to save heart rate: \(error.localizedDescription)")
            #endif
        }
    }
}
