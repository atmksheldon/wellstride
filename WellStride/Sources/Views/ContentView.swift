import SwiftUI

struct ContentView: View {
    @EnvironmentObject var userProfile: UserProfile

    var body: some View {
        if userProfile.onboardingComplete {
            MainTabView()
        } else {
            OnboardingView()
        }
    }
}
