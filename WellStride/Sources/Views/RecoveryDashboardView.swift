import SwiftUI

struct RecoveryDashboardView: View {
    @EnvironmentObject var healthService: HealthKitService
    @EnvironmentObject var recoveryEngine: RecoveryEngine
    @EnvironmentObject var workoutStore: WorkoutStore
    @EnvironmentObject var userProfile: UserProfile
    @EnvironmentObject var storeService: StoreService

    @State private var showWorkoutPlayer = false
    @State private var showManualInput = false
    @State private var showHeartRateMeasure = false
    @State private var showPaywall = false

    // Manual fallback inputs
    @State private var manualSleepHours: Double = 7.0
    @State private var manualFeeling: Int = 3

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Recovery Score Ring
                    recoveryScoreCard

                    // Watch metrics (HRV, RHR, Sleep, VO2)
                    if recoveryEngine.hasRealData && healthService.latestHRV > 0 {
                        healthMetricsGrid
                    }

                    // Phone metrics (Steps, Distance, Flights — always available)
                    phoneMetricsRow

                    // Measure HR button
                    heartRateMeasureButton

                    // Today's Workout
                    todayWorkoutCard

                    // Quick Stats
                    quickStatsRow

                    // Premium upsell for free users
                    if !storeService.isPremium {
                        premiumBanner
                    }
                }
                .padding()
            }
            .navigationTitle("WellStride")
            .task {
                await loadData()
            }
            .refreshable {
                await loadData()
            }
            .fullScreenCover(isPresented: $showHeartRateMeasure) {
                HeartRateMeasureView()
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
            .sheet(isPresented: $showManualInput) {
                manualInputSheet
            }
        }
    }

    private func loadData() async {
        await recoveryEngine.calculateToday(
            from: healthService,
            profile: userProfile
        )

        // If no health data, prompt manual input
        if !recoveryEngine.hasRealData && recoveryEngine.todayRecovery == nil {
            showManualInput = true
            return
        }

        if let tier = recoveryEngine.todayRecovery?.tier {
            _ = workoutStore.selectWorkout(
                for: tier,
                profile: userProfile,
                recentHistory: workoutStore.completedWorkouts
            )
        }
    }

    // MARK: - Recovery Score Card

    private var recoveryScoreCard: some View {
        VStack(spacing: 12) {
            if recoveryEngine.isLoading {
                SwiftUI.ProgressView("Reading your health data...")
                    .frame(height: 200)
            } else if let recovery = recoveryEngine.todayRecovery {
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.2), lineWidth: 16)

                    Circle()
                        .trim(from: 0, to: Double(recovery.recoveryScore) / 100.0)
                        .stroke(
                            tierColor(recovery.tier),
                            style: StrokeStyle(lineWidth: 16, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 1.0), value: recovery.recoveryScore)

                    VStack(spacing: 4) {
                        Text("\(recovery.recoveryScore)")
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .foregroundStyle(tierColor(recovery.tier))

                        Text(recovery.tier.label)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 180, height: 180)

                Text(recovery.tier.description)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                if !recoveryEngine.hasRealData {
                    Button("Update with Apple Watch data") {
                        Task { await loadData() }
                    }
                    .font(.caption)
                    .foregroundStyle(.blue)
                }
            } else {
                // No data at all — first launch state
                VStack(spacing: 12) {
                    Image(systemName: "heart.text.clipboard")
                        .font(.system(size: 44))
                        .foregroundStyle(.green)

                    Text("Good morning\(userProfile.userName.isEmpty ? "" : ", \(userProfile.userName)")")
                        .font(.title3.weight(.semibold))

                    Text("How are you feeling today?")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Button {
                        showManualInput = true
                    } label: {
                        Text("Check In")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 180, height: 44)
                            .background(Color.green)
                            .clipShape(Capsule())
                    }
                    .padding(.top, 4)
                }
                .frame(height: 220)
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Manual Input Sheet

    private var manualInputSheet: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                // Sleep slider
                VStack(spacing: 8) {
                    Text("How much did you sleep?")
                        .font(.headline)

                    Text("\(String(format: "%.1f", manualSleepHours)) hours")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.blue)

                    Slider(value: $manualSleepHours, in: 3...12, step: 0.5)
                        .tint(.blue)
                        .padding(.horizontal, 32)
                }

                // Feeling selector
                VStack(spacing: 12) {
                    Text("How does your body feel?")
                        .font(.headline)

                    HStack(spacing: 16) {
                        feelingButton(score: 1, label: "Rough", icon: "cloud.rain.fill", color: .red)
                        feelingButton(score: 2, label: "Tired", icon: "cloud.fill", color: .orange)
                        feelingButton(score: 3, label: "OK", icon: "cloud.sun.fill", color: .yellow)
                        feelingButton(score: 4, label: "Good", icon: "sun.max.fill", color: .green)
                        feelingButton(score: 5, label: "Great", icon: "sparkles", color: .green)
                    }
                }

                Spacer()

                Button {
                    recoveryEngine.calculateFromManualInput(
                        sleepHours: manualSleepHours,
                        feelingScore: manualFeeling,
                        profile: userProfile
                    )
                    if let tier = recoveryEngine.todayRecovery?.tier {
                        _ = workoutStore.selectWorkout(
                            for: tier,
                            profile: userProfile,
                            recentHistory: workoutStore.completedWorkouts
                        )
                    }
                    showManualInput = false
                } label: {
                    Text("Get My Workout")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.green)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 16)
            }
            .navigationTitle("Morning Check-In")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Skip") {
                        showManualInput = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func feelingButton(score: Int, label: String, icon: String, color: Color) -> some View {
        Button {
            manualFeeling = score
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.title2)
                Text(label)
                    .font(.caption2)
            }
            .frame(width: 52, height: 56)
            .foregroundStyle(manualFeeling == score ? .white : color)
            .background(manualFeeling == score ? color : color.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: - Health Metrics Grid

    private var healthMetricsGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible()),
        ], spacing: 12) {
            metricCard(
                title: "HRV",
                value: String(format: "%.0f", healthService.latestHRV),
                unit: "ms",
                icon: "waveform.path.ecg",
                trend: recoveryEngine.todayRecovery?.hrvDelta
            )

            metricCard(
                title: "Resting HR",
                value: String(format: "%.0f", healthService.latestRestingHR),
                unit: "bpm",
                icon: "heart.fill",
                trend: recoveryEngine.todayRecovery.map { -$0.restingHRDelta }
            )

            metricCard(
                title: "Sleep",
                value: formatSleep(healthService.latestSleepDuration),
                unit: "",
                icon: "moon.fill",
                trend: nil
            )

            metricCard(
                title: "VO2 Max",
                value: String(format: "%.1f", healthService.latestVO2Max),
                unit: "mL/kg/min",
                icon: "lungs.fill",
                trend: nil
            )
        }
    }

    private func metricCard(title: String, value: String, unit: String, icon: String, trend: Double?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.title2.weight(.bold).monospacedDigit())
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if let trend {
                HStack(spacing: 2) {
                    Image(systemName: trend >= 0 ? "arrow.up.right" : "arrow.down.right")
                    Text(String(format: "%+.1f%%", trend))
                }
                .font(.caption2)
                .foregroundStyle(trend >= 0 ? .green : .orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Today's Workout Card

    private var todayWorkoutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let workout = workoutStore.todayWorkout {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Today's Workout")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text(workout.name)
                            .font(.title3.weight(.semibold))

                        HStack(spacing: 12) {
                            Label("\(workout.estimatedMinutes) min", systemImage: "clock")
                            Label(workout.focusArea.label, systemImage: workout.focusArea.icon)
                            if let tier = recoveryEngine.todayRecovery?.tier {
                                Text(tier.label)
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(tierColor(tier).opacity(0.2))
                                    .clipShape(Capsule())
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        let completedThisWeek = workoutStore.completedWorkouts.filter {
                            Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear)
                        }.count
                        if storeService.canDoFreeWorkout(completedThisWeek: completedThisWeek) {
                            showWorkoutPlayer = true
                        } else {
                            showPaywall = true
                        }
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.title2)
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .background(tierColor(recoveryEngine.todayRecovery?.tier ?? .maintain))
                            .clipShape(Circle())
                    }
                }

                // Exercise preview
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(workout.blocks.prefix(3)) { block in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color.green.opacity(0.5))
                                .frame(width: 6, height: 6)
                            Text(block.exercise.name)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            if block.exercise.isTimeBased, let dur = block.duration {
                                Text("\(block.sets)x\(Int(dur))s")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            } else if let reps = block.reps {
                                Text("\(block.sets)x\(reps)")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    if workout.blocks.count > 3 {
                        Text("+\(workout.blocks.count - 3) more")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.top, 4)
            } else if recoveryEngine.todayRecovery != nil {
                HStack {
                    Text("No matching workout for your profile")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .fullScreenCover(isPresented: $showWorkoutPlayer) {
            if let workout = workoutStore.todayWorkout {
                WorkoutPlayerView(template: workout)
            }
        }
    }

    // MARK: - Phone Metrics Row (iPhone motion coprocessor — no Watch needed)

    private var phoneMetricsRow: some View {
        HStack(spacing: 12) {
            if healthService.latestStepCount > 0 {
                phoneStat(
                    icon: "shoeprints.fill",
                    value: formatNumber(healthService.latestStepCount),
                    label: "Steps"
                )
            }

            if healthService.latestDistanceWalking > 0 {
                phoneStat(
                    icon: "map",
                    value: String(format: "%.1f mi", healthService.latestDistanceWalking / 1609.34),
                    label: "Distance"
                )
            }

            if healthService.latestFlightsClimbed > 0 {
                phoneStat(
                    icon: "figure.stairs",
                    value: "\(Int(healthService.latestFlightsClimbed))",
                    label: "Flights"
                )
            }

            if healthService.latestWalkingSpeed > 0 {
                phoneStat(
                    icon: "figure.walk",
                    value: String(format: "%.1f", healthService.latestWalkingSpeed * 2.237),
                    label: "mph"
                )
            }
        }
    }

    private func phoneStat(icon: String, value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(.green)
            Text(value)
                .font(.subheadline.weight(.semibold).monospacedDigit())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func formatNumber(_ value: Double) -> String {
        if value >= 1000 {
            return String(format: "%.1fK", value / 1000)
        }
        return "\(Int(value))"
    }

    // MARK: - Heart Rate Measure Button

    private var heartRateMeasureButton: some View {
        Button {
            showHeartRateMeasure = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "camera.fill")
                    .font(.title3)
                    .foregroundStyle(.red)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Measure Heart Rate")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Use your camera + fingertip")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Quick Stats

    private var quickStatsRow: some View {
        HStack(spacing: 12) {
            let completedThisWeek = workoutStore.completedWorkouts.filter {
                Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear)
            }.count

            statPill(label: "This Week", value: "\(completedThisWeek)", icon: "flame.fill")

            if healthService.latestWalkingSpeed > 0 {
                statPill(label: "Walk Speed", value: String(format: "%.1f mph", healthService.latestWalkingSpeed * 2.237), icon: "figure.walk")
            } else {
                let streak = recoveryEngine.recoveryHistory.suffix(30).filter { $0.recoveryScore > 0 }.count
                statPill(label: "Day Streak", value: "\(streak)", icon: "calendar")
            }

            let totalWorkouts = workoutStore.completedWorkouts.count
            statPill(label: "Total", value: "\(totalWorkouts)", icon: "checkmark.circle.fill")
        }
    }

    private func statPill(label: String, value: String, icon: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Premium Banner

    private var premiumBanner: some View {
        Button {
            showPaywall = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "star.fill")
                    .font(.title3)
                    .foregroundStyle(.yellow)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Unlock WellStride Premium")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)

                    let completedThisWeek = workoutStore.completedWorkouts.filter {
                        Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear)
                    }.count
                    let remaining = max(0, StoreService.freeWorkoutsPerWeek - completedThisWeek)
                    Text("\(remaining) free workouts left this week")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                }

                Spacer()

                Text("$4.99")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.2))
                    .clipShape(Capsule())
            }
            .padding()
            .background(
                LinearGradient(
                    colors: [Color(red: 0.17, green: 0.42, blue: 0.29), Color(red: 0.13, green: 0.35, blue: 0.22)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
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

    private func formatSleep(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60
        return "\(hours)h \(minutes)m"
    }
}
