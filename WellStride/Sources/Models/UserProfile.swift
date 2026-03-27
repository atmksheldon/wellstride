import Foundation
import SwiftUI

@MainActor
final class UserProfile: ObservableObject {
    @AppStorage("onboardingComplete") var onboardingComplete = false
    @AppStorage("userName") var userName = ""
    @AppStorage("birthYear") var birthYear = 1970
    @AppStorage("biologicalSex") var biologicalSex = BiologicalSex.notSet
    @AppStorage("sleepTarget") var sleepTargetHours: Double = 7.5
    @AppStorage("maxHR") var maxHR: Int = 0
    @AppStorage("hasAppleWatch") var hasAppleWatch = false

    @Published var jointConcerns: Set<JointConcern> = []
    @Published var availableEquipment: Set<Equipment> = [.none]
    @Published var preferredDuration: Int = 30 // minutes

    var chronologicalAge: Int {
        let currentYear = Calendar.current.component(.year, from: Date())
        return currentYear - birthYear
    }

    /// Estimated max HR using Tanaka formula (more accurate for older adults than 220-age)
    var estimatedMaxHR: Int {
        if maxHR > 0 { return maxHR }
        // Tanaka et al. 2001: 208 - (0.7 × age)
        return Int(208.0 - (0.7 * Double(chronologicalAge)))
    }

    // MARK: - Persistence for sets

    private static let jointConcernsKey = "jointConcerns"
    private static let equipmentKey = "availableEquipment"

    func save() {
        let jointData = jointConcerns.map(\.rawValue)
        UserDefaults.standard.set(jointData, forKey: Self.jointConcernsKey)

        let equipData = availableEquipment.map(\.rawValue)
        UserDefaults.standard.set(equipData, forKey: Self.equipmentKey)
    }

    func load() {
        if let jointData = UserDefaults.standard.stringArray(forKey: Self.jointConcernsKey) {
            jointConcerns = Set(jointData.compactMap { JointConcern(rawValue: $0) })
        }
        if let equipData = UserDefaults.standard.stringArray(forKey: Self.equipmentKey) {
            availableEquipment = Set(equipData.compactMap { Equipment(rawValue: $0) })
        }
    }
}

enum BiologicalSex: String, CaseIterable {
    case male
    case female
    case notSet

    var label: String {
        switch self {
        case .male: "Male"
        case .female: "Female"
        case .notSet: "Not Set"
        }
    }
}

// Make BiologicalSex work with AppStorage
extension BiologicalSex: RawRepresentable {
    // Already RawRepresentable via String enum
}
