import Foundation

@MainActor
final class WorkoutStore: ObservableObject {
    @Published var todayWorkout: WorkoutTemplate?
    @Published var completedWorkouts: [CompletedWorkout] = []

    private let exerciseLibrary = ExerciseLibrary()

    // MARK: - Workout Selection Algorithm

    func selectWorkout(
        for tier: RecoveryTier,
        profile: UserProfile,
        recentHistory: [CompletedWorkout] = []
    ) -> WorkoutTemplate? {
        let allTemplates = WorkoutTemplateLibrary.templates

        // 1. Filter by recovery tier
        var candidates = allTemplates.filter { $0.tier == tier }

        // 2. Exclude contraindicated workouts
        if !profile.jointConcerns.isEmpty {
            candidates = candidates.filter { template in
                template.contraindications.allSatisfy { concern in
                    !profile.jointConcerns.contains(concern)
                }
            }
        }

        // 3. Filter by available equipment
        candidates = candidates.filter { template in
            template.equipment.allSatisfy { equip in
                equip == .none || profile.availableEquipment.contains(equip)
            }
        }

        // 4. Prefer different focus areas than recent workouts
        let recentFocusAreas = Set(recentHistory.suffix(3).compactMap { completed in
            allTemplates.first(where: { $0.id == completed.templateID })?.focusArea
        })

        let preferred = candidates.filter { !recentFocusAreas.contains($0.focusArea) }
        let pool = preferred.isEmpty ? candidates : preferred

        // 5. Filter by preferred duration (±10 min tolerance)
        let durationFiltered = pool.filter {
            abs($0.estimatedMinutes - profile.preferredDuration) <= 10
        }

        let finalPool = durationFiltered.isEmpty ? pool : durationFiltered

        // 6. Pick one
        let selected = finalPool.randomElement()
        todayWorkout = selected
        return selected
    }

    // MARK: - Log Completed Workout

    func logCompletion(
        templateID: UUID,
        duration: TimeInterval,
        averageHR: Double?,
        maxHR: Double?,
        calories: Double?,
        rating: WorkoutRating?
    ) {
        let completed = CompletedWorkout(
            id: UUID(),
            templateID: templateID,
            date: Date(),
            duration: duration,
            averageHR: averageHR,
            maxHR: maxHR,
            caloriesBurned: calories,
            userRating: rating
        )
        completedWorkouts.append(completed)
        save()
    }

    // MARK: - Persistence

    private static let storageKey = "completedWorkouts"

    func save() {
        if let data = try? JSONEncoder().encode(completedWorkouts) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    func load() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([CompletedWorkout].self, from: data) {
            completedWorkouts = decoded
        }
    }
}

// MARK: - Exercise Library

struct ExerciseLibrary {

    // BUILD exercises
    static let gobletSquat = Exercise(
        name: "Goblet Squat",
        instructions: "Hold weight at chest. Sit hips back and down. Keep chest tall. Drive through heels to stand.",
        focusArea: .lower,
        equipment: .dumbbells,
        contraindications: [.knees]
    )

    static let wallSit = Exercise(
        name: "Wall Sit",
        instructions: "Back flat against wall. Slide down until thighs parallel to floor. Hold position.",
        focusArea: .lower,
        contraindications: []
    )

    static let pushUp = Exercise(
        name: "Push-Up",
        instructions: "Hands shoulder-width. Lower chest to floor. Press up. Modify on knees if needed.",
        focusArea: .upper,
        contraindications: [.shoulders]
    )

    static let wallPushUp = Exercise(
        name: "Wall Push-Up",
        instructions: "Hands on wall at chest height. Lean in, bend elbows. Push back. Great shoulder-safe option.",
        focusArea: .upper
    )

    static let bentOverRow = Exercise(
        name: "Bent-Over Row",
        instructions: "Hinge at hips 45°. Pull weights to ribcage. Squeeze shoulder blades. Lower with control.",
        focusArea: .upper,
        equipment: .dumbbells,
        contraindications: [.back]
    )

    static let bandPullApart = Exercise(
        name: "Band Pull-Apart",
        instructions: "Hold band at shoulder height. Pull hands apart stretching band. Squeeze upper back. Return slowly.",
        focusArea: .upper,
        equipment: .resistanceBands
    )

    static let deadBug = Exercise(
        name: "Dead Bug",
        instructions: "Lie on back, arms up, knees at 90°. Extend opposite arm and leg. Keep lower back pressed to floor.",
        focusArea: .core,
        isTimeBased: true
    )

    static let birdDog = Exercise(
        name: "Bird Dog",
        instructions: "On all fours. Extend opposite arm and leg. Hold 2 seconds. Return. Alternate sides.",
        focusArea: .core,
        contraindications: []
    )

    static let farmerCarry = Exercise(
        name: "Farmer Carry",
        instructions: "Hold weights at sides. Walk with tall posture. Keep shoulders packed. Grip tight.",
        focusArea: .fullBody,
        equipment: .dumbbells,
        isTimeBased: true
    )

    static let chairSquat = Exercise(
        name: "Chair Squat",
        instructions: "Stand in front of chair. Sit down slowly with control. Stand back up. Use arms for balance only.",
        focusArea: .lower,
        equipment: .chair
    )

    static let stepUp = Exercise(
        name: "Step-Up",
        instructions: "Step onto sturdy surface. Drive through heel. Stand tall at top. Step down with control.",
        focusArea: .lower,
        contraindications: [.knees]
    )

    static let floorPress = Exercise(
        name: "Floor Press",
        instructions: "Lie on floor with weights. Press up. Elbows touch floor at bottom. Shoulder-safe alternative to bench.",
        focusArea: .upper,
        equipment: .dumbbells
    )

    // RESTORE exercises
    static let catCow = Exercise(
        name: "Cat-Cow Stretch",
        instructions: "On all fours. Arch back up (cat). Then drop belly down (cow). Flow with breath.",
        focusArea: .mobility,
        isTimeBased: true
    )

    static let hipCircles = Exercise(
        name: "Hip Circles",
        instructions: "Stand on one leg (hold wall). Circle other leg in large circles. Both directions.",
        focusArea: .mobility,
        isTimeBased: true
    )

    static let shoulderCARs = Exercise(
        name: "Shoulder CARs",
        instructions: "Controlled articular rotations. Slowly circle arm in full range of motion. Keep core tight.",
        focusArea: .mobility,
        isTimeBased: true
    )

    static let seatedTwist = Exercise(
        name: "Seated Spinal Twist",
        instructions: "Sit tall. Cross one leg over the other. Twist toward crossed knee. Hold and breathe.",
        focusArea: .mobility,
        isTimeBased: true
    )

    static let ankleCircles = Exercise(
        name: "Ankle Circles",
        instructions: "Seated or standing. Circle ankle slowly in both directions. 10 each way per foot.",
        focusArea: .mobility,
        isTimeBased: true
    )

    static let standingHamstring = Exercise(
        name: "Standing Hamstring Stretch",
        instructions: "Place heel on low surface. Hinge at hips keeping back flat. Feel stretch behind thigh.",
        focusArea: .mobility,
        isTimeBased: true
    )

    // REST exercises
    static let boxBreathing = Exercise(
        name: "Box Breathing",
        instructions: "Inhale 4 counts. Hold 4 counts. Exhale 4 counts. Hold 4 counts. Repeat.",
        focusArea: .mobility,
        isTimeBased: true
    )

    static let gentleNeckStretch = Exercise(
        name: "Gentle Neck Stretch",
        instructions: "Tilt ear to shoulder. Hold 20 seconds. Other side. Then chin to chest. Gentle only.",
        focusArea: .mobility,
        isTimeBased: true
    )

    static let legUpWall = Exercise(
        name: "Legs Up the Wall",
        instructions: "Lie on back. Rest legs up against wall. Arms relaxed at sides. Breathe deeply.",
        focusArea: .mobility,
        isTimeBased: true
    )
}

// MARK: - Workout Template Library

enum WorkoutTemplateLibrary {
    static let templates: [WorkoutTemplate] = buildTemplates + maintainTemplates + restoreTemplates + restTemplates

    // MARK: BUILD Templates

    static let buildTemplates: [WorkoutTemplate] = [
        WorkoutTemplate(
            name: "Full Body Strength",
            tier: .build,
            focusArea: .fullBody,
            equipment: [.dumbbells],
            estimatedMinutes: 35,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.gobletSquat, sets: 3, reps: 10, restBetweenSets: 45),
                ExerciseBlock(exercise: ExerciseLibrary.floorPress, sets: 3, reps: 10, restBetweenSets: 45),
                ExerciseBlock(exercise: ExerciseLibrary.bentOverRow, sets: 3, reps: 10, restBetweenSets: 45),
                ExerciseBlock(exercise: ExerciseLibrary.deadBug, sets: 3, duration: 30, restBetweenSets: 20),
                ExerciseBlock(exercise: ExerciseLibrary.farmerCarry, sets: 3, duration: 30, restBetweenSets: 30),
            ]
        ),
        WorkoutTemplate(
            name: "Lower Body Power",
            tier: .build,
            focusArea: .lower,
            equipment: [.dumbbells, .chair],
            estimatedMinutes: 30,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.gobletSquat, sets: 4, reps: 8, restBetweenSets: 60),
                ExerciseBlock(exercise: ExerciseLibrary.stepUp, sets: 3, reps: 10, restBetweenSets: 45),
                ExerciseBlock(exercise: ExerciseLibrary.wallSit, sets: 3, duration: 30, restBetweenSets: 30),
                ExerciseBlock(exercise: ExerciseLibrary.deadBug, sets: 3, duration: 30, restBetweenSets: 20),
            ],
            contraindications: [.knees]
        ),
        WorkoutTemplate(
            name: "Upper Body Builder",
            tier: .build,
            focusArea: .upper,
            equipment: [.dumbbells],
            estimatedMinutes: 30,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.pushUp, sets: 3, reps: 12, restBetweenSets: 45),
                ExerciseBlock(exercise: ExerciseLibrary.bentOverRow, sets: 3, reps: 10, restBetweenSets: 45),
                ExerciseBlock(exercise: ExerciseLibrary.floorPress, sets: 3, reps: 10, restBetweenSets: 45),
                ExerciseBlock(exercise: ExerciseLibrary.farmerCarry, sets: 3, duration: 40, restBetweenSets: 30),
            ]
        ),
        WorkoutTemplate(
            name: "Bodyweight Strength",
            tier: .build,
            focusArea: .fullBody,
            estimatedMinutes: 30,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.chairSquat, sets: 4, reps: 12, restBetweenSets: 45),
                ExerciseBlock(exercise: ExerciseLibrary.pushUp, sets: 3, reps: 10, restBetweenSets: 45),
                ExerciseBlock(exercise: ExerciseLibrary.birdDog, sets: 3, reps: 10, restBetweenSets: 30),
                ExerciseBlock(exercise: ExerciseLibrary.deadBug, sets: 3, duration: 30, restBetweenSets: 20),
                ExerciseBlock(exercise: ExerciseLibrary.wallSit, sets: 3, duration: 30, restBetweenSets: 30),
            ]
        ),
    ]

    // MARK: MAINTAIN Templates

    static let maintainTemplates: [WorkoutTemplate] = [
        WorkoutTemplate(
            name: "Moderate Full Body",
            tier: .maintain,
            focusArea: .fullBody,
            equipment: [.resistanceBands],
            estimatedMinutes: 28,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.chairSquat, sets: 3, reps: 10, restBetweenSets: 40),
                ExerciseBlock(exercise: ExerciseLibrary.bandPullApart, sets: 3, reps: 12, restBetweenSets: 30),
                ExerciseBlock(exercise: ExerciseLibrary.wallPushUp, sets: 3, reps: 12, restBetweenSets: 30),
                ExerciseBlock(exercise: ExerciseLibrary.birdDog, sets: 3, reps: 8, restBetweenSets: 20),
            ]
        ),
        WorkoutTemplate(
            name: "Core & Stability",
            tier: .maintain,
            focusArea: .core,
            estimatedMinutes: 25,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.deadBug, sets: 3, duration: 30, restBetweenSets: 20),
                ExerciseBlock(exercise: ExerciseLibrary.birdDog, sets: 3, reps: 10, restBetweenSets: 20),
                ExerciseBlock(exercise: ExerciseLibrary.catCow, sets: 2, duration: 45, restBetweenSets: 15),
                ExerciseBlock(exercise: ExerciseLibrary.seatedTwist, sets: 2, duration: 30, restBetweenSets: 15),
            ]
        ),
        WorkoutTemplate(
            name: "Light Lower Body",
            tier: .maintain,
            focusArea: .lower,
            equipment: [.chair],
            estimatedMinutes: 25,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.chairSquat, sets: 3, reps: 10, restBetweenSets: 40),
                ExerciseBlock(exercise: ExerciseLibrary.wallSit, sets: 2, duration: 20, restBetweenSets: 30),
                ExerciseBlock(exercise: ExerciseLibrary.hipCircles, sets: 2, duration: 30, restBetweenSets: 15),
                ExerciseBlock(exercise: ExerciseLibrary.standingHamstring, sets: 2, duration: 30, restBetweenSets: 15),
            ]
        ),
    ]

    // MARK: RESTORE Templates

    static let restoreTemplates: [WorkoutTemplate] = [
        WorkoutTemplate(
            name: "Gentle Mobility Flow",
            tier: .restore,
            focusArea: .mobility,
            estimatedMinutes: 20,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.catCow, sets: 2, duration: 60, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.hipCircles, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.shoulderCARs, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.ankleCircles, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.seatedTwist, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.standingHamstring, sets: 2, duration: 30, restBetweenSets: 10),
            ]
        ),
        WorkoutTemplate(
            name: "Recovery Stretch",
            tier: .restore,
            focusArea: .mobility,
            estimatedMinutes: 22,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.gentleNeckStretch, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.shoulderCARs, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.catCow, sets: 2, duration: 45, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.hipCircles, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.standingHamstring, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.legUpWall, sets: 1, duration: 120, restBetweenSets: 0),
            ]
        ),
    ]

    // MARK: REST Templates

    static let restTemplates: [WorkoutTemplate] = [
        WorkoutTemplate(
            name: "Breathe & Restore",
            tier: .rest,
            focusArea: .mobility,
            estimatedMinutes: 12,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.boxBreathing, sets: 4, duration: 60, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.gentleNeckStretch, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.legUpWall, sets: 1, duration: 180, restBetweenSets: 0),
            ]
        ),
        WorkoutTemplate(
            name: "Rest Day Reset",
            tier: .rest,
            focusArea: .mobility,
            estimatedMinutes: 15,
            blocks: [
                ExerciseBlock(exercise: ExerciseLibrary.boxBreathing, sets: 3, duration: 60, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.catCow, sets: 2, duration: 45, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.gentleNeckStretch, sets: 2, duration: 30, restBetweenSets: 10),
                ExerciseBlock(exercise: ExerciseLibrary.ankleCircles, sets: 2, duration: 20, restBetweenSets: 10),
            ]
        ),
    ]
}
