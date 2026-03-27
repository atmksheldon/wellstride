@preconcurrency import CoreMotion
import SwiftUI

@MainActor
final class FallDetectionService: ObservableObject {
    @Published var isMonitoring = false
    @Published var fallDetected = false
    @Published var countdownSeconds = 15
    @Published var lastFallDate: Date?
    @Published var fallEventLog: [FallEvent] = []

    private let motionHelper = MotionHelper()
    private var countdownTimer: Timer?

    @AppStorage("emergencyContactName") var emergencyContactName = ""
    @AppStorage("emergencyContactPhone") var emergencyContactPhone = ""
    @AppStorage("fallDetectionEnabled") var fallDetectionEnabled = false

    init() {
        loadLog()
    }

    // MARK: - Start/Stop Monitoring

    func startMonitoring() {
        guard !isMonitoring else { return }

        motionHelper.start { [weak self] in
            Task { @MainActor [weak self] in
                self?.handleFallDetected()
            }
        }

        isMonitoring = true
    }

    func stopMonitoring() {
        motionHelper.stop()
        isMonitoring = false
        cancelCountdown()
    }

    // MARK: - Fall Response

    private func handleFallDetected() {
        guard !fallDetected else { return }

        fallDetected = true
        countdownSeconds = 15
        lastFallDate = Date()

        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)

        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.countdownSeconds -= 1

                let tick = UIImpactFeedbackGenerator(style: .heavy)
                tick.impactOccurred()

                if self.countdownSeconds <= 0 {
                    self.triggerEmergency()
                }
            }
        }
    }

    func dismissFall() {
        fallDetected = false
        cancelCountdown()
        motionHelper.resetDetector()

        let event = FallEvent(date: Date(), wasEmergency: false, wasDismissed: true)
        fallEventLog.append(event)
        saveLog()
    }

    private func triggerEmergency() {
        cancelCountdown()

        let event = FallEvent(date: Date(), wasEmergency: true, wasDismissed: false)
        fallEventLog.append(event)
        saveLog()

        if !emergencyContactPhone.isEmpty {
            let cleaned = emergencyContactPhone.filter { $0.isNumber || $0 == "+" }
            if let url = URL(string: "tel://\(cleaned)") {
                UIApplication.shared.open(url)
            }
        }
    }

    func cancelCountdown() {
        countdownTimer?.invalidate()
        countdownTimer = nil
    }

    // MARK: - Persistence

    private static let logKey = "fallEventLog"

    private func saveLog() {
        if let data = try? JSONEncoder().encode(fallEventLog) {
            UserDefaults.standard.set(data, forKey: Self.logKey)
        }
    }

    private func loadLog() {
        if let data = UserDefaults.standard.data(forKey: Self.logKey),
           let decoded = try? JSONDecoder().decode([FallEvent].self, from: data) {
            fallEventLog = decoded
        }
    }
}

// MARK: - Fall Event

struct FallEvent: Codable, Identifiable {
    let id: UUID
    let date: Date
    let wasEmergency: Bool
    let wasDismissed: Bool

    init(date: Date, wasEmergency: Bool, wasDismissed: Bool) {
        self.id = UUID()
        self.date = date
        self.wasEmergency = wasEmergency
        self.wasDismissed = wasDismissed
    }
}

// MARK: - Motion Helper (owns CMMotionManager outside MainActor)

final class MotionHelper: @unchecked Sendable {
    private let motionManager = CMMotionManager()
    private let queue = OperationQueue()
    private let detector = FallDetector()

    init() {
        queue.name = "com.wellstride.falldetection"
        queue.maxConcurrentOperationCount = 1
    }

    func start(onFall: @escaping @Sendable () -> Void) {
        guard motionManager.isAccelerometerAvailable else { return }

        motionManager.accelerometerUpdateInterval = 1.0 / 100.0

        let det = detector
        motionManager.startAccelerometerUpdates(to: queue) { data, _ in
            guard let data else { return }

            let result = det.processSample(
                x: data.acceleration.x,
                y: data.acceleration.y,
                z: data.acceleration.z,
                timestamp: data.timestamp
            )

            if result == .fallDetected {
                onFall()
            }
        }
    }

    func stop() {
        motionManager.stopAccelerometerUpdates()
        detector.reset()
    }

    func resetDetector() {
        detector.reset()
    }
}

// MARK: - Fall Detector

final class FallDetector: @unchecked Sendable {
    private enum Phase {
        case watching
        case freeFallDetected
        case impactDetected
    }

    private var phase: Phase = .watching
    private var freeFallStartTime: TimeInterval = 0
    private var impactTime: TimeInterval = 0
    private var postImpactSamples: [Double] = []

    private let freeFallThreshold: Double = 0.4
    private let impactThreshold: Double = 2.5
    private let freeFallToImpactWindow: TimeInterval = 1.0
    private let stillnessThreshold: Double = 0.3
    private let stillnessDuration: Int = 200
    private let impactToStillnessWindow: TimeInterval = 5.0

    enum DetectionResult {
        case noFall
        case fallDetected
    }

    func reset() {
        phase = .watching
        freeFallStartTime = 0
        impactTime = 0
        postImpactSamples.removeAll()
    }

    func processSample(x: Double, y: Double, z: Double, timestamp: TimeInterval) -> DetectionResult {
        let totalG = sqrt(x * x + y * y + z * z)

        switch phase {
        case .watching:
            if totalG < freeFallThreshold {
                phase = .freeFallDetected
                freeFallStartTime = timestamp
            }
            return .noFall

        case .freeFallDetected:
            let timeSinceFreeFall = timestamp - freeFallStartTime

            if timeSinceFreeFall > freeFallToImpactWindow {
                phase = .watching
                return .noFall
            }

            if totalG > impactThreshold {
                phase = .impactDetected
                impactTime = timestamp
                postImpactSamples.removeAll()
            }
            return .noFall

        case .impactDetected:
            let timeSinceImpact = timestamp - impactTime

            if timeSinceImpact > impactToStillnessWindow {
                phase = .watching
                postImpactSamples.removeAll()
                return .noFall
            }

            let deviation = abs(totalG - 1.0)
            postImpactSamples.append(deviation)

            if postImpactSamples.count > stillnessDuration {
                postImpactSamples.removeFirst()
            }

            if postImpactSamples.count >= stillnessDuration {
                let avgDeviation = postImpactSamples.reduce(0, +) / Double(postImpactSamples.count)
                if avgDeviation < stillnessThreshold {
                    phase = .watching
                    postImpactSamples.removeAll()
                    return .fallDetected
                }
            }
            return .noFall
        }
    }
}
