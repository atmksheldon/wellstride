import SwiftUI

struct HeartRateMeasureView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var healthService: HealthKitService
    @StateObject private var hrService = CameraHeartRateService()

    @State private var savedToHealth = false
    @State private var pulseAnimation = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 32) {
                    Spacer()

                    // Heart rate display
                    heartRateDisplay

                    // Status message
                    statusMessage

                    // Progress ring
                    if hrService.isCapturing {
                        progressRing
                    }

                    Spacer()

                    // Action button
                    actionButton

                    // Disclaimer
                    Text("For informational purposes only. Not a medical device.")
                        .font(.caption2)
                        .foregroundStyle(.gray)
                        .padding(.bottom, 8)
                }
                .padding()
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        hrService.stopMeasurement()
                        dismiss()
                    }
                    .foregroundStyle(.white)
                }
            }
        }
    }

    // MARK: - Heart Rate Display

    private var heartRateDisplay: some View {
        VStack(spacing: 8) {
            ZStack {
                // Pulsing heart background
                Image(systemName: "heart.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(.red.opacity(0.3))
                    .scaleEffect(pulseAnimation ? 1.15 : 1.0)
                    .animation(
                        hrService.currentBPM > 0
                            ? .easeInOut(duration: 60.0 / Double(max(hrService.currentBPM, 40))).repeatForever(autoreverses: true)
                            : .default,
                        value: pulseAnimation
                    )

                Image(systemName: "heart.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(.red)
            }
            .onChange(of: hrService.currentBPM) { _, newValue in
                if newValue > 0 { pulseAnimation = true }
            }

            if hrService.currentBPM > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(hrService.currentBPM)")
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())

                    Text("BPM")
                        .font(.title3)
                        .foregroundStyle(.gray)
                }
            }
        }
    }

    // MARK: - Status Message

    private var statusMessage: some View {
        Group {
            switch hrService.status {
            case .idle:
                VStack(spacing: 8) {
                    Text("Measure Your Heart Rate")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Place your fingertip gently over the rear camera and flash")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                }

            case .placeFingerPrompt:
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: hrService.fingerDetected ? "checkmark.circle.fill" : "hand.point.up.fill")
                            .foregroundStyle(hrService.fingerDetected ? .green : .orange)
                        Text(hrService.fingerDetected ? "Finger detected" : "Place finger on camera")
                            .font(.headline)
                            .foregroundStyle(hrService.fingerDetected ? .green : .orange)
                    }

                    Text("Cover the camera lens and flash completely with your fingertip. Press firmly but don't squeeze.")
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }

            case .measuring:
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(.red)
                            .frame(width: 8, height: 8)
                            .opacity(pulseAnimation ? 1 : 0.3)
                        Text("Measuring... hold still")
                            .font(.headline)
                            .foregroundStyle(.white)
                    }

                    Text("Keep your finger steady. Breathe normally.")
                        .font(.caption)
                        .foregroundStyle(.gray)
                }

            case .complete(let bpm):
                VStack(spacing: 8) {
                    if bpm > 0 {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title)
                            .foregroundStyle(.green)

                        Text("Measurement Complete")
                            .font(.headline)
                            .foregroundStyle(.green)

                        if hrService.confidence > 0.5 {
                            Text("High confidence reading")
                                .font(.caption)
                                .foregroundStyle(.gray)
                        } else {
                            Text("Try again for a more accurate reading")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    } else {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.title)
                            .foregroundStyle(.orange)

                        Text("Couldn't detect pulse")
                            .font(.headline)
                            .foregroundStyle(.orange)

                        Text("Press your fingertip firmly over both the camera and flash. Hold completely still.")
                            .font(.caption)
                            .foregroundStyle(.gray)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }

                    if savedToHealth {
                        Label("Saved to Apple Health", systemImage: "heart.text.clipboard")
                            .font(.caption)
                            .foregroundStyle(.green)
                            .padding(.top, 4)
                    }
                }

            case .error(let message):
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title)
                        .foregroundStyle(.yellow)
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.yellow)
                }
            }
        }
    }

    // MARK: - Progress Ring

    private var progressRing: some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.3), lineWidth: 4)

            Circle()
                .trim(from: 0, to: hrService.progress)
                .stroke(Color.red, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.5), value: hrService.progress)

            Text("\(Int(hrService.progress * 100))%")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.gray)
        }
        .frame(width: 60, height: 60)
    }

    // MARK: - Action Button

    private var actionButton: some View {
        Group {
            switch hrService.status {
            case .idle:
                Button {
                    hrService.startMeasurement()
                } label: {
                    Label("Start Measurement", systemImage: "camera.fill")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(.white)
                        .clipShape(Capsule())
                }

            case .placeFingerPrompt, .measuring:
                Button {
                    hrService.stopMeasurement()
                } label: {
                    Text("Cancel")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.red.opacity(0.3))
                        .clipShape(Capsule())
                }

            case .complete(let bpm):
                VStack(spacing: 12) {
                    if bpm > 0 && !savedToHealth {
                        Button {
                            Task {
                                await healthService.saveHeartRate(bpm: Double(bpm))
                                savedToHealth = true
                            }
                        } label: {
                            Label("Save to Apple Health", systemImage: "heart.text.clipboard")
                                .font(.headline)
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(.white)
                                .clipShape(Capsule())
                        }
                    }

                    Button {
                        savedToHealth = false
                        pulseAnimation = false
                        hrService.startMeasurement()
                    } label: {
                        Text(bpm > 0 ? "Measure Again" : "Try Again")
                            .font(bpm > 0 ? .subheadline : .headline)
                            .foregroundStyle(bpm > 0 ? .white.opacity(0.8) : .black)
                            .frame(maxWidth: bpm > 0 ? nil : .infinity)
                            .frame(height: bpm > 0 ? nil : 50)
                            .background(bpm > 0 ? Color.clear : Color.white)
                            .clipShape(Capsule())
                    }
                }

            case .error:
                Button {
                    hrService.startMeasurement()
                } label: {
                    Text("Try Again")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(.white)
                        .clipShape(Capsule())
                }
            }
        }
        .padding(.horizontal, 32)
    }
}
