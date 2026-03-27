import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var userProfile: UserProfile
    @EnvironmentObject var fallService: FallDetectionService

    var body: some View {
        NavigationStack {
            Form {
                Section("Profile") {
                    HStack {
                        Text("Name")
                        Spacer()
                        TextField("Name", text: $userProfile.userName)
                            .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text("Age")
                        Spacer()
                        Text("\(userProfile.chronologicalAge)")
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Est. Max HR")
                        Spacer()
                        Text("\(userProfile.estimatedMaxHR) bpm")
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Joint Concerns") {
                    ForEach(JointConcern.allCases.filter { $0 != .none }, id: \.self) { concern in
                        Toggle(concern.label, isOn: Binding(
                            get: { userProfile.jointConcerns.contains(concern) },
                            set: { isOn in
                                if isOn {
                                    userProfile.jointConcerns.insert(concern)
                                } else {
                                    userProfile.jointConcerns.remove(concern)
                                }
                                userProfile.save()
                            }
                        ))
                    }
                }

                Section("Equipment Available") {
                    ForEach(Equipment.allCases.filter { $0 != .none }, id: \.self) { equip in
                        Toggle(equip.label, isOn: Binding(
                            get: { userProfile.availableEquipment.contains(equip) },
                            set: { isOn in
                                if isOn {
                                    userProfile.availableEquipment.insert(equip)
                                } else {
                                    userProfile.availableEquipment.remove(equip)
                                }
                                userProfile.save()
                            }
                        ))
                    }
                }

                Section("Workout Preferences") {
                    Stepper(
                        "Duration: \(userProfile.preferredDuration) min",
                        value: $userProfile.preferredDuration,
                        in: 10...60,
                        step: 5
                    )

                    Picker("Sleep Target", selection: $userProfile.sleepTargetHours) {
                        ForEach(Array(12...20), id: \.self) { halfHours in
                            let hours = Double(halfHours) / 2.0
                            Text("\(String(format: "%.1f", hours)) hours").tag(hours)
                        }
                    }
                }

                Section {
                    Toggle("Fall Detection", isOn: $fallService.fallDetectionEnabled)
                        .onChange(of: fallService.fallDetectionEnabled) { _, enabled in
                            if enabled {
                                fallService.startMonitoring()
                            } else {
                                fallService.stopMonitoring()
                            }
                        }

                    if fallService.fallDetectionEnabled {
                        HStack {
                            Text("Status")
                            Spacer()
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(fallService.isMonitoring ? .green : .red)
                                    .frame(width: 8, height: 8)
                                Text(fallService.isMonitoring ? "Active" : "Inactive")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Fall Detection")
                } footer: {
                    Text("Uses your iPhone's accelerometer to detect falls. If a fall is detected and you don't respond within 15 seconds, your emergency contact will be called.")
                }

                if fallService.fallDetectionEnabled {
                    Section("Emergency Contact") {
                        HStack {
                            Text("Name")
                            Spacer()
                            TextField("Contact Name", text: $fallService.emergencyContactName)
                                .multilineTextAlignment(.trailing)
                        }

                        HStack {
                            Text("Phone")
                            Spacer()
                            TextField("Phone Number", text: $fallService.emergencyContactPhone)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.phonePad)
                        }

                        if !fallService.fallEventLog.isEmpty {
                            NavigationLink {
                                fallEventLogView
                            } label: {
                                HStack {
                                    Text("Fall History")
                                    Spacer()
                                    Text("\(fallService.fallEventLog.count) events")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(.secondary)
                    }

                    NavigationLink("Privacy Policy") {
                        PrivacyPolicyView()
                    }

                    HStack {
                        Text("Your data never leaves your device")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }

    // MARK: - Fall Event Log

    private var fallEventLogView: some View {
        List(fallService.fallEventLog.reversed()) { event in
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.date.formatted(.dateTime.month(.abbreviated).day().hour().minute()))
                        .font(.subheadline.weight(.medium))

                    if event.wasEmergency {
                        Text("Emergency contact called")
                            .font(.caption)
                            .foregroundStyle(.red)
                    } else if event.wasDismissed {
                        Text("Dismissed — false alarm")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }

                Spacer()

                Image(systemName: event.wasEmergency ? "phone.fill" : "checkmark.circle")
                    .foregroundStyle(event.wasEmergency ? .red : .green)
            }
        }
        .navigationTitle("Fall History")
    }
}
