import Foundation

// MARK: - Body Focus

enum BodyFocus: String, Codable, CaseIterable {
    case fullBody
    case upper
    case lower
    case core
    case mobility

    var label: String {
        switch self {
        case .fullBody: "Full Body"
        case .upper: "Upper Body"
        case .lower: "Lower Body"
        case .core: "Core"
        case .mobility: "Mobility"
        }
    }

    var icon: String {
        switch self {
        case .fullBody: "figure.mixed.cardio"
        case .upper: "figure.arms.open"
        case .lower: "figure.walk"
        case .core: "figure.core.training"
        case .mobility: "figure.flexibility"
        }
    }
}

// MARK: - Joint Concern

enum JointConcern: String, Codable, CaseIterable {
    case knees
    case shoulders
    case back
    case hips
    case none

    var label: String {
        switch self {
        case .knees: "Knees"
        case .shoulders: "Shoulders"
        case .back: "Back"
        case .hips: "Hips"
        case .none: "None"
        }
    }
}

// MARK: - Equipment

enum Equipment: String, Codable, CaseIterable {
    case none
    case dumbbells
    case resistanceBands
    case chair

    var label: String {
        switch self {
        case .none: "No Equipment"
        case .dumbbells: "Dumbbells"
        case .resistanceBands: "Resistance Bands"
        case .chair: "Chair / Counter"
        }
    }
}

// MARK: - Exercise

struct Exercise: Codable, Identifiable, Hashable {
    let id: UUID
    let name: String
    let instructions: String
    let focusArea: BodyFocus
    let equipment: Equipment
    let contraindications: [JointConcern]
    let safeAlternativeID: UUID?
    let videoFileName: String?
    let isTimeBased: Bool // true = duration, false = reps

    init(
        id: UUID = UUID(),
        name: String,
        instructions: String,
        focusArea: BodyFocus,
        equipment: Equipment = .none,
        contraindications: [JointConcern] = [],
        safeAlternativeID: UUID? = nil,
        videoFileName: String? = nil,
        isTimeBased: Bool = false
    ) {
        self.id = id
        self.name = name
        self.instructions = instructions
        self.focusArea = focusArea
        self.equipment = equipment
        self.contraindications = contraindications
        self.safeAlternativeID = safeAlternativeID
        self.videoFileName = videoFileName
        self.isTimeBased = isTimeBased
    }
}

// MARK: - Exercise Block (within a workout)

struct ExerciseBlock: Codable, Identifiable {
    let id: UUID
    let exercise: Exercise
    let sets: Int
    let reps: Int?            // nil if time-based
    let duration: TimeInterval? // nil if rep-based
    let restBetweenSets: TimeInterval

    init(
        id: UUID = UUID(),
        exercise: Exercise,
        sets: Int,
        reps: Int? = nil,
        duration: TimeInterval? = nil,
        restBetweenSets: TimeInterval = 30
    ) {
        self.id = id
        self.exercise = exercise
        self.sets = sets
        self.reps = reps
        self.duration = duration
        self.restBetweenSets = restBetweenSets
    }

    var totalTime: TimeInterval {
        let workTime: TimeInterval
        if let duration {
            workTime = duration * Double(sets)
        } else {
            // Estimate ~4 seconds per rep
            workTime = Double(sets) * Double(reps ?? 10) * 4.0
        }
        let restTime = restBetweenSets * Double(max(sets - 1, 0))
        return workTime + restTime
    }
}

// MARK: - Workout Template

struct WorkoutTemplate: Codable, Identifiable {
    let id: UUID
    let name: String
    let tier: RecoveryTier
    let focusArea: BodyFocus
    let equipment: [Equipment]
    let estimatedMinutes: Int
    let blocks: [ExerciseBlock]
    let contraindications: [JointConcern]

    init(
        id: UUID = UUID(),
        name: String,
        tier: RecoveryTier,
        focusArea: BodyFocus,
        equipment: [Equipment] = [.none],
        estimatedMinutes: Int,
        blocks: [ExerciseBlock],
        contraindications: [JointConcern] = []
    ) {
        self.id = id
        self.name = name
        self.tier = tier
        self.focusArea = focusArea
        self.equipment = equipment
        self.estimatedMinutes = estimatedMinutes
        self.blocks = blocks
        self.contraindications = contraindications
    }
}

// MARK: - Completed Workout Log

struct CompletedWorkout: Codable, Identifiable {
    let id: UUID
    let templateID: UUID
    let date: Date
    let duration: TimeInterval
    let averageHR: Double?
    let maxHR: Double?
    let caloriesBurned: Double?
    let userRating: WorkoutRating?
}

enum WorkoutRating: Int, Codable {
    case tooEasy = 1
    case justRight = 2
    case tooHard = 3
}
