import SwiftUI

struct PaywallView: View {
    @EnvironmentObject var storeService: StoreService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.17, green: 0.42, blue: 0.29), Color(red: 0.10, green: 0.25, blue: 0.18)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 28) {
                        // Header
                        VStack(spacing: 12) {
                            Image(systemName: "figure.walk.motion")
                                .font(.system(size: 56))
                                .foregroundStyle(.white)

                            Text("Unlock WellStride")
                                .font(.largeTitle.weight(.bold))
                                .foregroundStyle(.white)

                            Text("One-time purchase. Yours forever.")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.8))
                        }
                        .padding(.top, 40)

                        // Feature comparison
                        VStack(spacing: 0) {
                            featureRow("Daily Recovery Score", free: false, premium: true)
                            Divider().padding(.horizontal)
                            featureRow("Functional Age Tracking", free: false, premium: true)
                            Divider().padding(.horizontal)
                            featureRow("Unlimited Workouts", free: false, premium: true)
                            Divider().padding(.horizontal)
                            featureRow("Camera Heart Rate", free: false, premium: true)
                            Divider().padding(.horizontal)
                            featureRow("Fall Detection", free: false, premium: true)
                            Divider().padding(.horizontal)
                            featureRow("Health Metrics Dashboard", free: false, premium: true)
                            Divider().padding(.horizontal)
                            featureRow("3 Workouts / Week", free: true, premium: true)
                            Divider().padding(.horizontal)
                            featureRow("Morning Check-In", free: true, premium: true)
                        }
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, 20)

                        // Price + Purchase
                        VStack(spacing: 16) {
                            if let product = storeService.product {
                                Text(product.displayPrice)
                                    .font(.system(size: 44, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)

                                Text("One-time purchase — no subscription")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.7))

                                Button {
                                    Task { await storeService.purchase() }
                                } label: {
                                    Group {
                                        if storeService.purchaseState == .purchasing {
                                            ProgressView()
                                                .tint(.green)
                                        } else {
                                            Text("Get WellStride Premium")
                                                .font(.headline)
                                        }
                                    }
                                    .foregroundStyle(Color(red: 0.13, green: 0.35, blue: 0.22))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 54)
                                    .background(.white)
                                    .clipShape(Capsule())
                                }
                                .disabled(storeService.purchaseState == .purchasing)
                                .padding(.horizontal, 32)
                            } else {
                                ProgressView("Loading...")
                                    .tint(.white)
                            }

                            // Status messages
                            switch storeService.purchaseState {
                            case .purchased:
                                Label("Purchase complete!", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .font(.subheadline)
                            case .restored:
                                Label("Purchase restored!", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .font(.subheadline)
                            case .failed(let msg):
                                Text(msg)
                                    .foregroundStyle(.red)
                                    .font(.caption)
                            default:
                                EmptyView()
                            }

                            Button {
                                Task { await storeService.restore() }
                            } label: {
                                Text("Restore Purchase")
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.7))
                            }
                        }

                        // Disclaimer
                        Text("WellStride is not a medical device. For informational and fitness purposes only. Consult your physician before beginning any exercise program.")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.4))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                            .padding(.bottom, 32)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
            .onChange(of: storeService.purchaseState) { _, newValue in
                if newValue == .purchased || newValue == .restored {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func featureRow(_ name: String, free: Bool, premium: Bool) -> some View {
        HStack {
            Text(name)
                .font(.subheadline)
                .foregroundStyle(.primary)

            Spacer()

            Image(systemName: free ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(free ? .green : .gray.opacity(0.4))
                .frame(width: 50)

            Image(systemName: premium ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(.green)
                .frame(width: 50)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
