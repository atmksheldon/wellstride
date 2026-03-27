import SwiftUI

struct FallAlertView: View {
    @EnvironmentObject var fallService: FallDetectionService

    var body: some View {
        ZStack {
            Color.red.opacity(0.95).ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()

                // Pulsing warning icon
                Image(systemName: "figure.fall")
                    .font(.system(size: 80))
                    .foregroundStyle(.white)
                    .symbolEffect(.pulse, isActive: true)

                Text("Fall Detected")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(.white)

                Text("Are you okay?")
                    .font(.title2)
                    .foregroundStyle(.white.opacity(0.9))

                // Countdown ring
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.3), lineWidth: 8)

                    Circle()
                        .trim(from: 0, to: Double(fallService.countdownSeconds) / 15.0)
                        .stroke(Color.white, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: fallService.countdownSeconds)

                    VStack(spacing: 2) {
                        Text("\(fallService.countdownSeconds)")
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())

                        Text("seconds")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .frame(width: 120, height: 120)

                if !fallService.emergencyContactPhone.isEmpty {
                    Text("Calling \(fallService.emergencyContactName.isEmpty ? fallService.emergencyContactPhone : fallService.emergencyContactName) when timer reaches zero")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                } else {
                    Text("No emergency contact configured")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                }

                Spacer()

                // I'm OK button
                Button {
                    fallService.dismissFall()
                } label: {
                    Text("I'm OK")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(.white)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 32)

                // Emergency button
                Button {
                    if let url = URL(string: "tel://911"),
                       UIApplication.shared.canOpenURL(url) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Label("Call 911", systemImage: "phone.fill")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.white.opacity(0.2))
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 32)
            }
        }
    }
}
