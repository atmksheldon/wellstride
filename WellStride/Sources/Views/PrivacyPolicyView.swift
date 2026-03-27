import SwiftUI

struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Privacy Policy")
                    .font(.largeTitle.weight(.bold))

                Text("Last updated: March 26, 2026")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                highlightBox("Your health data never leaves your device. We do not collect, store, transmit, or sell your personal information.")

                section("Information We Collect",
                    "We collect no personal information. WellStride does not have user accounts, servers, or cloud storage. All data stays on your iPhone.")

                section("Health Data",
                    "WellStride reads data from Apple Health (heart rate variability, resting heart rate, sleep analysis, VO2 Max, walking speed, step count, active energy, and more) with your explicit permission.\n\nThis data is processed entirely on your device to calculate your Recovery Score, Functional Age, and personalized workout recommendations. It is never transmitted to any server, third party, or external service.\n\nWellStride may write heart rate measurements and completed workout data back to Apple Health with your permission.")

                section("Camera",
                    "WellStride uses your iPhone's rear camera and flash solely for the optional heart rate measurement feature. No photos, video, or images are ever captured, stored, or transmitted. Camera data exists only in temporary memory during the measurement and is immediately discarded.")

                section("Motion Sensors",
                    "WellStride uses your iPhone's accelerometer for the optional fall detection feature. Accelerometer data is processed in real-time on your device and is never stored or transmitted.")

                section("Data Storage",
                    "Your preferences, workout history, and health scores are stored locally on your device using iOS standard storage. This data is included in your iCloud backup if you have iCloud Backup enabled, subject to Apple's iCloud privacy practices.")

                section("Third-Party Services",
                    "WellStride does not use any third-party analytics, advertising, tracking, or data collection services. There are no SDKs, pixels, or trackers of any kind in the app.")

                section("In-App Purchases",
                    "WellStride offers a one-time premium purchase processed entirely through Apple's App Store. We do not collect or have access to your payment information.")

                section("Children's Privacy",
                    "WellStride is designed for adults and is not directed at children under 13.")

                section("Changes to This Policy",
                    "If we update this privacy policy, we will post the revised version here with a new date. Continued use of the app constitutes acceptance of the updated policy.")

                section("Contact",
                    "If you have questions about this privacy policy, contact us at:\n\nCowboy State Development LLC\nstark@cowboystateops.com")

                Text("© 2026 Cowboy State Development LLC. All rights reserved.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 12)
            }
            .padding()
        }
        .navigationTitle("Privacy Policy")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func section(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            Text(body)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func highlightBox(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.green.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
