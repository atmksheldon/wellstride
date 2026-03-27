import SwiftUI

@main
struct WellStrideApp: App {
    @StateObject private var healthService = HealthKitService()
    @StateObject private var recoveryEngine = RecoveryEngine()
    @StateObject private var workoutStore = WorkoutStore()
    @StateObject private var userProfile = UserProfile()
    @StateObject private var fallService = FallDetectionService()
    @StateObject private var storeService = StoreService()

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                    .environmentObject(healthService)
                    .environmentObject(recoveryEngine)
                    .environmentObject(workoutStore)
                    .environmentObject(userProfile)
                    .environmentObject(fallService)
                    .environmentObject(storeService)
                    .task {
                        await healthService.requestAuthorization()
                        if fallService.fallDetectionEnabled {
                            fallService.startMonitoring()
                        }
                    }

                if fallService.fallDetected {
                    FallAlertView()
                        .environmentObject(fallService)
                        .transition(.opacity)
                        .zIndex(999)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: fallService.fallDetected)
        }
    }
}
