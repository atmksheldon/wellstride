import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var userProfile: UserProfile
    @EnvironmentObject var healthService: HealthKitService

    @State private var currentStep = 0

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                // Progress dots
                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { index in
                        Circle()
                            .fill(index <= currentStep ? Color.green : Color.gray.opacity(0.3))
                            .frame(width: 8, height: 8)
                    }
                }
                .padding(.top, 20)

                TabView(selection: $currentStep) {
                    welcomeStep.tag(0)
                    profileStep.tag(1)
                    jointStep.tag(2)
                    healthKitStep.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: currentStep)
            }
        }
    }

    // MARK: - Step 1: Welcome

    private var welcomeStep: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "figure.walk.motion")
                .font(.system(size: 80))
                .foregroundStyle(.green)

            Text("WellStride")
                .font(.largeTitle.weight(.bold))

            Text("Move Well. Live Long.")
                .font(.title3)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                featureRow(icon: "heart.text.clipboard", text: "Daily Recovery Score from your Apple Watch")
                featureRow(icon: "figure.mixed.cardio", text: "Workouts adapted to how your body feels today")
                featureRow(icon: "chart.line.downtrend.xyaxis", text: "Track your Functional Age over time")
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)

            Spacer()

            nextButton(label: "Get Started") {
                currentStep = 1
            }
        }
    }

    // MARK: - Step 2: Profile

    private var profileStep: some View {
        VStack(spacing: 24) {
            Spacer()

            Text("About You")
                .font(.title.weight(.bold))

            Text("This helps us personalize your experience")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(spacing: 16) {
                TextField("Your Name", text: $userProfile.userName)
                    .textFieldStyle(.roundedBorder)
                    .font(.body)

                VStack(alignment: .leading) {
                    Text("Birth Year")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Picker("Birth Year", selection: $userProfile.birthYear) {
                        ForEach(1940...2000, id: \.self) { year in
                            Text(String(year)).tag(year)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(height: 120)
                }

                Picker("Biological Sex", selection: $userProfile.biologicalSex) {
                    ForEach(BiologicalSex.allCases.filter { $0 != .notSet }, id: \.self) { sex in
                        Text(sex.label).tag(sex)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(.horizontal, 32)

            Spacer()

            nextButton(label: "Continue") {
                currentStep = 2
            }
        }
    }

    // MARK: - Step 3: Joint Concerns

    private var jointStep: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "figure.flexibility")
                .font(.system(size: 50))
                .foregroundStyle(.orange)

            Text("Any Joint Concerns?")
                .font(.title.weight(.bold))

            Text("We'll avoid exercises that stress these areas")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(spacing: 12) {
                ForEach(JointConcern.allCases.filter { $0 != .none }, id: \.self) { concern in
                    Button {
                        if userProfile.jointConcerns.contains(concern) {
                            userProfile.jointConcerns.remove(concern)
                        } else {
                            userProfile.jointConcerns.insert(concern)
                        }
                    } label: {
                        HStack {
                            Text(concern.label)
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: userProfile.jointConcerns.contains(concern) ?
                                  "checkmark.circle.fill" : "circle")
                                .foregroundStyle(userProfile.jointConcerns.contains(concern) ?
                                                 .orange : .gray)
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(userProfile.jointConcerns.contains(concern) ?
                                      Color.orange.opacity(0.1) : Color.gray.opacity(0.1))
                        )
                    }
                }
            }
            .padding(.horizontal, 32)

            Spacer()

            nextButton(label: "Continue") {
                currentStep = 3
            }
        }
    }

    // MARK: - Step 4: HealthKit Permission

    private var healthKitStep: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "heart.text.clipboard")
                .font(.system(size: 50))
                .foregroundStyle(.red)

            Text("Connect Apple Health")
                .font(.title.weight(.bold))

            Text("WellStride reads your heart rate, HRV, sleep, and activity data to personalize your workouts. Your data never leaves your device.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            VStack(alignment: .leading, spacing: 8) {
                dataRow(icon: "waveform.path.ecg", text: "Heart Rate Variability")
                dataRow(icon: "heart.fill", text: "Resting Heart Rate")
                dataRow(icon: "moon.fill", text: "Sleep Analysis")
                dataRow(icon: "lungs.fill", text: "VO2 Max")
                dataRow(icon: "figure.walk", text: "Walking Speed")
                dataRow(icon: "flame.fill", text: "Active Energy")
            }
            .padding(.horizontal, 40)

            Spacer()

            nextButton(label: "Connect & Start") {
                Task {
                    await healthService.requestAuthorization()
                    userProfile.onboardingComplete = true
                    userProfile.save()
                }
            }

            Button("Skip for now") {
                userProfile.onboardingComplete = true
                userProfile.save()
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text("WellStride is not a medical device. Recovery Score, Functional Age, and heart rate measurements are for informational purposes only. Consult your physician before beginning any exercise program.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .padding(.bottom, 12)
        }
    }

    // MARK: - Helpers

    private func featureRow(icon: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 28)
                .foregroundStyle(.green)
            Text(text)
                .font(.subheadline)
        }
    }

    private func dataRow(icon: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 24)
                .foregroundStyle(.red)
            Text(text)
                .font(.subheadline)
        }
    }

    private func nextButton(label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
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
}
