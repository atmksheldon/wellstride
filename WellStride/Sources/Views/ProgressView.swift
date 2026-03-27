import SwiftUI
import Charts

struct WellStrideProgressView: View {
    @EnvironmentObject var recoveryEngine: RecoveryEngine
    @EnvironmentObject var healthService: HealthKitService
    @EnvironmentObject var userProfile: UserProfile
    @EnvironmentObject var workoutStore: WorkoutStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    functionalAgeCard
                    recoveryTrendCard
                    weeklyOverviewCard
                    workoutHistoryCard
                }
                .padding()
            }
            .navigationTitle("Progress")
        }
    }

    // MARK: - Functional Age Card

    private var functionalAgeCard: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Functional Age")
                    .font(.headline)
                Spacer()
            }

            if let fa = recoveryEngine.functionalAge {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(String(format: "%.1f", fa.functionalAge))
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(fa.offset > 0 ? .green : .orange)

                    Text("years")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                let offsetText = fa.offset >= 0
                    ? "\(String(format: "%.1f", fa.offset)) years younger"
                    : "\(String(format: "%.1f", abs(fa.offset))) years older"

                Text("\(offsetText) than your age of \(fa.chronologicalAge)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                VStack(spacing: 8) {
                    componentBar(label: "VO2 Max", percentile: fa.vo2MaxPercentile)
                    componentBar(label: "Resting HR", percentile: fa.restingHRPercentile)
                    componentBar(label: "HRV", percentile: fa.hrvPercentile)
                    componentBar(label: "Walk Speed", percentile: fa.walkingSpeedPercentile)
                    componentBar(label: "Cardio Recovery", percentile: fa.cardioRecoveryPercentile)
                }
                .padding(.top, 8)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "figure.walk.motion")
                        .font(.system(size: 36))
                        .foregroundStyle(.green.opacity(0.5))
                    Text("Needs Apple Watch data to calculate")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Wear your watch and complete a few workouts to see your Functional Age")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 8)
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private func componentBar(label: String, percentile: Double) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .frame(width: 100, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.2))

                    RoundedRectangle(cornerRadius: 4)
                        .fill(percentileColor(percentile))
                        .frame(width: geo.size.width * percentile)
                }
            }
            .frame(height: 8)

            Text("\(Int(percentile * 100))%")
                .font(.caption.monospacedDigit())
                .frame(width: 36, alignment: .trailing)
        }
    }

    private func percentileColor(_ percentile: Double) -> Color {
        if percentile >= 0.7 { return .green }
        if percentile >= 0.4 { return .yellow }
        return .orange
    }

    // MARK: - Recovery Trend

    private var recoveryTrendCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recovery Trend")
                .font(.headline)

            if recoveryEngine.recoveryHistory.count < 2 {
                VStack(spacing: 6) {
                    Text("Check in daily to see your trends")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    // Show what data we have
                    if !recoveryEngine.recoveryHistory.isEmpty {
                        let latest = recoveryEngine.recoveryHistory.last!
                        HStack {
                            Text("Latest: \(latest.recoveryScore)")
                                .font(.caption.weight(.medium))
                            Text(latest.tier.label)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(tierColor(latest.tier).opacity(0.2))
                                .clipShape(Capsule())
                        }
                    }
                }
                .frame(height: 100)
                .frame(maxWidth: .infinity)
            } else {
                Chart(recoveryEngine.recoveryHistory) { recovery in
                    LineMark(
                        x: .value("Date", recovery.date),
                        y: .value("Score", recovery.recoveryScore)
                    )
                    .foregroundStyle(.green)
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Date", recovery.date),
                        y: .value("Score", recovery.recoveryScore)
                    )
                    .foregroundStyle(by: .value("Tier", recovery.tier.label))
                }
                .chartYScale(domain: 0...100)
                .chartForegroundStyleScale([
                    "BUILD": .green,
                    "MAINTAIN": .blue,
                    "RESTORE": .orange,
                    "REST": .purple,
                ])
                .frame(height: 150)
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Weekly Overview

    private var weeklyOverviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This Week")
                .font(.headline)

            let calendar = Calendar.current
            let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date()))!

            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { dayOffset in
                    let date = calendar.date(byAdding: .day, value: dayOffset, to: weekStart)!
                    let dayName = date.formatted(.dateTime.weekday(.narrow))
                    let isToday = calendar.isDateInToday(date)
                    let recovery = recoveryEngine.recoveryHistory.first {
                        calendar.isDate($0.date, inSameDayAs: date)
                    }
                    let hasWorkout = workoutStore.completedWorkouts.contains {
                        calendar.isDate($0.date, inSameDayAs: date)
                    }

                    VStack(spacing: 4) {
                        Text(dayName)
                            .font(.caption2)
                            .foregroundStyle(isToday ? .primary : .secondary)

                        ZStack {
                            Circle()
                                .fill(recovery != nil ? tierColor(recovery!.tier).opacity(0.3) : Color.gray.opacity(0.1))
                                .frame(width: 36, height: 36)

                            if let recovery {
                                Text("\(recovery.recoveryScore)")
                                    .font(.caption2.weight(.bold).monospacedDigit())
                            } else if date > Date() {
                                Text("-")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }

                        if hasWorkout {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(.green)
                        } else {
                            Color.clear.frame(height: 10)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Workout History

    private var workoutHistoryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Workouts")
                .font(.headline)

            if workoutStore.completedWorkouts.isEmpty {
                Text("Complete your first workout to see history")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                ForEach(workoutStore.completedWorkouts.suffix(5).reversed()) { workout in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(workout.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                                .font(.subheadline.weight(.medium))
                            Text("\(Int(workout.duration / 60)) min")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if let rating = workout.userRating {
                            Image(systemName: ratingIcon(rating))
                                .foregroundStyle(ratingColor(rating))
                        }
                    }
                    .padding(.vertical, 4)

                    if workout.id != workoutStore.completedWorkouts.last?.id {
                        Divider()
                    }
                }
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Helpers

    private func tierColor(_ tier: RecoveryTier) -> Color {
        switch tier {
        case .build: .green
        case .maintain: .blue
        case .restore: .orange
        case .rest: .purple
        }
    }

    private func ratingIcon(_ rating: WorkoutRating) -> String {
        switch rating {
        case .tooEasy: "face.smiling"
        case .justRight: "hand.thumbsup.fill"
        case .tooHard: "flame.fill"
        }
    }

    private func ratingColor(_ rating: WorkoutRating) -> Color {
        switch rating {
        case .tooEasy: .blue
        case .justRight: .green
        case .tooHard: .orange
        }
    }
}
