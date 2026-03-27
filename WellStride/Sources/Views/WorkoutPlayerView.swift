import SwiftUI

struct WorkoutPlayerView: View {
    let template: WorkoutTemplate
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var workoutStore: WorkoutStore

    @State private var currentBlockIndex = 0
    @State private var currentSet = 1
    @State private var isResting = false
    @State private var timeRemaining: TimeInterval = 0
    @State private var totalElapsed: TimeInterval = 0
    @State private var timerActive = false
    @State private var workoutComplete = false
    @State private var showRating = false
    @State private var averageHR: Double?
    @State private var selectedRating: WorkoutRating?

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var currentBlock: ExerciseBlock? {
        guard currentBlockIndex < template.blocks.count else { return nil }
        return template.blocks[currentBlockIndex]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.opacity(0.95).ignoresSafeArea()

                if workoutComplete {
                    workoutCompleteView
                } else if let block = currentBlock {
                    VStack(spacing: 24) {
                        // Progress bar
                        progressHeader

                        Spacer()

                        // Exercise info
                        exerciseDisplay(block: block)

                        Spacer()

                        // Timer / Rep counter
                        timerDisplay(block: block)

                        // Controls
                        controlButtons(block: block)
                    }
                    .padding()
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("End") {
                        workoutComplete = true
                        showRating = true
                    }
                    .foregroundStyle(.red)
                }
            }
        }
        .onReceive(timer) { _ in
            guard timerActive else { return }
            totalElapsed += 1

            if timeRemaining > 0 {
                timeRemaining -= 1
                if timeRemaining <= 0 {
                    handleTimerComplete()
                }
            }
        }
    }

    // MARK: - Progress Header

    private var progressHeader: some View {
        VStack(spacing: 8) {
            // Block progress
            HStack(spacing: 4) {
                ForEach(0..<template.blocks.count, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(index < currentBlockIndex ? Color.green :
                              index == currentBlockIndex ? Color.white : Color.gray.opacity(0.3))
                        .frame(height: 4)
                }
            }

            HStack {
                Text("Exercise \(currentBlockIndex + 1) of \(template.blocks.count)")
                    .font(.caption)
                    .foregroundStyle(.gray)
                Spacer()
                Text("Set \(currentSet) of \(currentBlock?.sets ?? 0)")
                    .font(.caption)
                    .foregroundStyle(.gray)
            }
        }
    }

    // MARK: - Exercise Display

    private func exerciseDisplay(block: ExerciseBlock) -> some View {
        VStack(spacing: 16) {
            if isResting {
                Text("REST")
                    .font(.title.weight(.bold))
                    .foregroundStyle(.blue)

                Text("Up next: \(block.exercise.name)")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
            } else {
                Text(block.exercise.name)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                Text(block.exercise.instructions)
                    .font(.body)
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                if !block.exercise.isTimeBased, let reps = block.reps {
                    Text("\(reps) reps")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
        }
    }

    // MARK: - Timer Display

    private func timerDisplay(block: ExerciseBlock) -> some View {
        Group {
            if block.exercise.isTimeBased || isResting {
                Text(formatTime(timeRemaining))
                    .font(.system(size: 72, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
            }
        }
    }

    // MARK: - Control Buttons

    private func controlButtons(block: ExerciseBlock) -> some View {
        HStack(spacing: 24) {
            if block.exercise.isTimeBased || isResting {
                // Timer-based: play/pause
                Button {
                    if !timerActive {
                        if timeRemaining <= 0 {
                            timeRemaining = isResting ? block.restBetweenSets :
                                (block.duration ?? 30)
                        }
                        timerActive = true
                    } else {
                        timerActive = false
                    }
                } label: {
                    Image(systemName: timerActive ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(.white)
                }
            } else {
                // Rep-based: "Done" button
                Button {
                    completeCurrentSet(block: block)
                } label: {
                    Text("Done")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.black)
                        .frame(width: 160, height: 56)
                        .background(.white)
                        .clipShape(Capsule())
                }
            }

            // Skip button
            Button {
                advanceToNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title2)
                    .foregroundStyle(.gray)
            }
        }
        .padding(.bottom, 32)
    }

    // MARK: - Workout Complete

    private var workoutCompleteView: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green)

            Text("Workout Complete")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.white)

            Text(formatTime(totalElapsed))
                .font(.title2)
                .foregroundStyle(.gray)

            // Rating
            VStack(spacing: 12) {
                Text("How was it?")
                    .font(.headline)
                    .foregroundStyle(.white)

                HStack(spacing: 16) {
                    ratingButton(rating: .tooEasy, label: "Too Easy", icon: "face.smiling")
                    ratingButton(rating: .justRight, label: "Just Right", icon: "hand.thumbsup.fill")
                    ratingButton(rating: .tooHard, label: "Too Hard", icon: "flame.fill")
                }

                if selectedRating != nil {
                    Text("Logged!")
                        .font(.caption)
                        .foregroundStyle(.green)
                        .transition(.opacity)
                }
            }
            .padding(.top, 20)

            Button {
                // Log without rating if none selected
                if selectedRating == nil {
                    workoutStore.logCompletion(
                        templateID: template.id,
                        duration: totalElapsed,
                        averageHR: averageHR,
                        maxHR: nil,
                        calories: nil,
                        rating: nil
                    )
                }
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(.white)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 40)
            .padding(.top, 20)
        }
    }

    private func ratingButton(rating: WorkoutRating, label: String, icon: String) -> some View {
        let isSelected = selectedRating == rating

        return Button {
            guard selectedRating == nil else { return } // prevent double-tap
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedRating = rating
            }
            workoutStore.logCompletion(
                templateID: template.id,
                duration: totalElapsed,
                averageHR: averageHR,
                maxHR: nil,
                calories: nil,
                rating: rating
            )
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.title2)
                Text(label)
                    .font(.caption)
            }
            .foregroundStyle(isSelected ? .black : .white)
            .frame(width: 90, height: 70)
            .background(isSelected ? Color.green : Color.gray.opacity(selectedRating == nil ? 0.3 : 0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .disabled(selectedRating != nil && !isSelected)
    }

    // MARK: - Logic

    private func handleTimerComplete() {
        timerActive = false

        if isResting {
            isResting = false
            // Start next set or next exercise
        } else {
            guard let block = currentBlock else { return }
            completeCurrentSet(block: block)
        }
    }

    private func completeCurrentSet(block: ExerciseBlock) {
        if currentSet < block.sets {
            // More sets — rest
            currentSet += 1
            isResting = true
            timeRemaining = block.restBetweenSets
            timerActive = true
        } else {
            advanceToNext()
        }
    }

    private func advanceToNext() {
        timerActive = false
        isResting = false
        currentSet = 1

        if currentBlockIndex + 1 < template.blocks.count {
            currentBlockIndex += 1
            // Auto-start timer for time-based exercises
            if let block = currentBlock, block.exercise.isTimeBased {
                timeRemaining = block.duration ?? 30
            }
        } else {
            workoutComplete = true
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
