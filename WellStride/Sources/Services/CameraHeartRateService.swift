import AVFoundation
import UIKit

@MainActor
final class CameraHeartRateService: NSObject, ObservableObject {
    @Published var currentBPM: Int = 0
    @Published var confidence: Double = 0
    @Published var isCapturing = false
    @Published var progress: Double = 0
    @Published var status: MeasurementStatus = .idle
    @Published var fingerDetected = false

    enum MeasurementStatus: Equatable, Sendable {
        case idle
        case placeFingerPrompt
        case measuring
        case complete(bpm: Int)
        case error(String)
    }

    private var captureSession: AVCaptureSession?
    private var captureDevice: AVCaptureDevice?
    private let processingQueue = DispatchQueue(label: "com.wellstride.ppg", qos: .userInitiated)
    private let processor = PPGProcessor()
    private var _frameDelegate: FrameDelegate?
    private var torchKeepAliveTimer: Timer?

    override init() {
        super.init()
    }

    func startMeasurement() {
        guard !isCapturing else { return }

        processor.reset()
        currentBPM = 0
        confidence = 0
        progress = 0
        fingerDetected = false
        status = .placeFingerPrompt

        setupCaptureSession()
    }

    func stopMeasurement() {
        torchKeepAliveTimer?.invalidate()
        torchKeepAliveTimer = nil

        let session = captureSession
        let device = captureDevice
        captureSession = nil
        captureDevice = nil

        processingQueue.async {
            session?.stopRunning()
            // Turn off torch after session stops
            if let device, device.hasTorch {
                try? device.lockForConfiguration()
                device.torchMode = .off
                device.unlockForConfiguration()
            }
        }

        isCapturing = false
        if case .complete = status {} else {
            status = .idle
        }
    }

    // MARK: - Camera Setup

    private func setupCaptureSession() {
        let session = AVCaptureSession()
        session.sessionPreset = .low

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            status = .error("No rear camera available")
            return
        }

        self.captureDevice = device

        do {
            let input = try AVCaptureDeviceInput(device: device)
            if session.canAddInput(input) {
                session.addInput(input)
            }

            // Configure frame rate ONLY before session starts
            // Do NOT set torch here — session start will kill it
            try device.lockForConfiguration()
            device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30)
            device.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 30)
            device.unlockForConfiguration()
        } catch {
            status = .error("Camera setup failed")
            return
        }

        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]

        let delegate = FrameDelegate(processor: processor) { [weak self] update in
            Task { @MainActor [weak self] in
                self?.handleUpdate(update)
            }
        }
        output.setSampleBufferDelegate(delegate, queue: processingQueue)
        output.alwaysDiscardsLateVideoFrames = true
        _frameDelegate = delegate

        if session.canAddOutput(output) {
            session.addOutput(output)
        }

        captureSession = session
        isCapturing = true

        // Start session, THEN enable torch after it's running
        processingQueue.async { [weak self] in
            session.startRunning()

            // Small delay to let session fully initialize
            Thread.sleep(forTimeInterval: 0.3)

            // Now turn on torch — session is running so it won't be killed
            guard device.hasTorch else { return }
            do {
                try device.lockForConfiguration()
                // Use 0.5 level, not 1.0 — max level causes thermal shutdown on some devices
                try device.setTorchModeOn(level: 0.5)
                // Lock exposure after torch is on
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                }
                device.unlockForConfiguration()
            } catch {
                Task { @MainActor [weak self] in
                    self?.status = .error("Could not enable flash")
                }
                return
            }

            // Lock exposure after auto-exposure adjusts to the torch + finger
            Thread.sleep(forTimeInterval: 1.0)
            do {
                try device.lockForConfiguration()
                if device.isExposureModeSupported(.locked) {
                    device.exposureMode = .locked
                }
                if device.isWhiteBalanceModeSupported(.locked) {
                    device.whiteBalanceMode = .locked
                }
                device.unlockForConfiguration()
            } catch {}
        }

        // Keep-alive timer: torch can auto-shutoff after ~10s on some devices
        // Re-enable it periodically
        torchKeepAliveTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.ensureTorchOn()
            }
        }
    }

    private func ensureTorchOn() {
        guard let device = captureDevice, device.hasTorch, isCapturing else { return }
        processingQueue.async {
            // Check if torch got turned off
            if device.torchMode != .on {
                do {
                    try device.lockForConfiguration()
                    try device.setTorchModeOn(level: 0.5)
                    device.unlockForConfiguration()
                } catch {}
            }
        }
    }

    // MARK: - Handle Updates

    private func handleUpdate(_ update: PPGUpdate) {
        fingerDetected = update.fingerDetected
        progress = update.progress

        switch update.state {
        case .waitingForFinger:
            if status != .placeFingerPrompt {
                status = .placeFingerPrompt
            }
        case .measuring(let bpm):
            if status != .measuring {
                status = .measuring
            }
            if bpm > 0 {
                currentBPM = bpm
            }
        case .complete(let bpm, let conf):
            currentBPM = bpm
            confidence = conf
            status = .complete(bpm: bpm)
            stopMeasurement()
        }
    }
}

// MARK: - PPG Update

struct PPGUpdate: Sendable {
    let fingerDetected: Bool
    let progress: Double
    let state: PPGState

    enum PPGState: Sendable {
        case waitingForFinger
        case measuring(bpm: Int)
        case complete(bpm: Int, confidence: Double)
    }
}

// MARK: - Frame Delegate

final class FrameDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let processor: PPGProcessor
    private let onUpdate: @Sendable (PPGUpdate) -> Void

    init(processor: PPGProcessor, onUpdate: @escaping @Sendable (PPGUpdate) -> Void) {
        self.processor = processor
        self.onUpdate = onUpdate
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let update = processor.processFrame(buffer: pixelBuffer)
        onUpdate(update)
    }
}

// MARK: - PPG Signal Processor

final class PPGProcessor: @unchecked Sendable {
    private var redSamples: [Double] = []
    private var sampleTimes: [TimeInterval] = []
    private var fingerOnTime: TimeInterval = 0
    private var isFingerCurrentlyOn = false
    private var stableFrameCount = 0

    private let measurementDuration: TimeInterval = 20
    private let targetFPS: Double = 30

    // Require several consecutive "finger on" frames before accepting
    private let fingerStabilityThreshold = 15 // ~0.5s at 30fps

    func reset() {
        redSamples.removeAll()
        sampleTimes.removeAll()
        fingerOnTime = 0
        isFingerCurrentlyOn = false
        stableFrameCount = 0
    }

    func processFrame(buffer: CVPixelBuffer) -> PPGUpdate {
        let avgColor = extractAverageColor(buffer: buffer)
        let now = CACurrentMediaTime()

        // Finger detection:
        // With torch on and finger covering lens, the image is uniformly warm/red
        // Red channel >> green >> blue, and overall brightness is moderate-high
        let isFingerLikely = avgColor.red > 30 &&
                             avgColor.red > avgColor.green * 1.05 &&
                             avgColor.red > avgColor.blue * 1.1

        if isFingerLikely {
            stableFrameCount += 1
        } else {
            stableFrameCount = 0
        }

        let isFingerConfirmed = stableFrameCount >= fingerStabilityThreshold

        if !isFingerLikely {
            if isFingerCurrentlyOn {
                // Finger removed — reset
                redSamples.removeAll()
                sampleTimes.removeAll()
                fingerOnTime = 0
                isFingerCurrentlyOn = false
            }
            return PPGUpdate(
                fingerDetected: stableFrameCount > 3, // show partial detection
                progress: 0,
                state: .waitingForFinger
            )
        }

        if !isFingerCurrentlyOn && isFingerConfirmed {
            // Stable finger detected — start recording
            fingerOnTime = now
            isFingerCurrentlyOn = true
            redSamples.removeAll()
            sampleTimes.removeAll()
        }

        guard isFingerCurrentlyOn else {
            // Still waiting for stability
            return PPGUpdate(
                fingerDetected: true,
                progress: 0,
                state: .waitingForFinger
            )
        }

        let elapsed = now - fingerOnTime
        let progress = min(1.0, elapsed / measurementDuration)

        // Record the red channel — this is where the pulse signal lives
        redSamples.append(avgColor.red)
        sampleTimes.append(now)

        // Try to calculate BPM after 4 seconds of stable data
        var bpm = 0
        if elapsed >= 4.0 && redSamples.count >= 90 {
            bpm = calculateBPMAutocorrelation()
        }

        // Time's up
        if elapsed >= measurementDuration {
            let conf = bpm > 0 ? calculateConfidence(bpm: bpm) : 0.0
            return PPGUpdate(fingerDetected: true, progress: 1.0, state: .complete(bpm: bpm, confidence: conf))
        }

        return PPGUpdate(fingerDetected: true, progress: progress, state: .measuring(bpm: bpm))
    }

    // MARK: - Color Extraction

    private struct AvgColor {
        let red: Double
        let green: Double
        let blue: Double
    }

    private func extractAverageColor(buffer: CVPixelBuffer) -> AvgColor {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)

        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer) else {
            return AvgColor(red: 0, green: 0, blue: 0)
        }

        let bytes = baseAddress.assumingMemoryBound(to: UInt8.self)

        var totalR: UInt64 = 0
        var totalG: UInt64 = 0
        var totalB: UInt64 = 0
        var count: UInt64 = 0

        // Sample every 2nd pixel (good balance of speed vs accuracy)
        let step = 2
        for y in stride(from: 0, to: height, by: step) {
            let rowStart = y * bytesPerRow
            for x in stride(from: 0, to: width, by: step) {
                let offset = rowStart + x * 4
                // BGRA format
                totalB &+= UInt64(bytes[offset])
                totalG &+= UInt64(bytes[offset + 1])
                totalR &+= UInt64(bytes[offset + 2])
                count &+= 1
            }
        }

        guard count > 0 else { return AvgColor(red: 0, green: 0, blue: 0) }
        return AvgColor(
            red: Double(totalR) / Double(count),
            green: Double(totalG) / Double(count),
            blue: Double(totalB) / Double(count)
        )
    }

    // MARK: - Autocorrelation BPM

    private func calculateBPMAutocorrelation() -> Int {
        let samples = Array(redSamples)
        guard samples.count >= 90 else { return 0 }

        // 1. Normalize: subtract mean
        let mean = samples.reduce(0, +) / Double(samples.count)
        let centered = samples.map { $0 - mean }

        // 2. Bandpass via removing slow drift (breathing ~12-20 breaths/min = 0.2-0.33 Hz)
        //    Use a shorter moving average to remove DC + very low freq
        let shortWindow = max(3, Int(targetFPS / 3)) // ~0.1s
        let longWindow = Int(targetFPS * 1.5)         // 1.5s — removes breathing
        var filtered = [Double](repeating: 0, count: centered.count)

        for i in 0..<centered.count {
            // Short-term average (keeps pulse signal)
            let sStart = max(0, i - shortWindow / 2)
            let sEnd = min(centered.count, i + shortWindow / 2 + 1)
            let shortAvg = centered[sStart..<sEnd].reduce(0, +) / Double(sEnd - sStart)

            // Long-term average (baseline drift)
            let lStart = max(0, i - longWindow / 2)
            let lEnd = min(centered.count, i + longWindow / 2 + 1)
            let longAvg = centered[lStart..<lEnd].reduce(0, +) / Double(lEnd - lStart)

            filtered[i] = shortAvg - longAvg
        }

        // 3. Calculate actual FPS from timestamps
        let times = Array(sampleTimes)
        let actualFPS: Double
        if times.count >= 2, let lastTime = times.last, let firstTime = times.first, lastTime > firstTime {
            let totalDuration = lastTime - firstTime
            actualFPS = Double(times.count - 1) / totalDuration
        } else {
            actualFPS = targetFPS
        }

        // 4. Autocorrelation over the heart rate range
        //    40-180 BPM = periods of 0.33s to 1.5s
        let minLag = max(2, Int(actualFPS * 60.0 / 180.0)) // 180 BPM
        let maxLag = min(filtered.count / 2, Int(actualFPS * 60.0 / 40.0)) // 40 BPM
        let n = filtered.count

        guard maxLag > minLag && n > maxLag else { return 0 }

        // Autocorrelation at lag 0 (for normalization)
        var energy: Double = 0
        for v in filtered { energy += v * v }
        guard energy > 0 else { return 0 }

        var bestLag = 0
        var bestR: Double = -1

        for lag in minLag...maxLag {
            var r: Double = 0
            for i in 0..<(n - lag) {
                r += filtered[i] * filtered[i + lag]
            }
            r /= energy

            if r > bestR {
                bestR = r
                bestLag = lag
            }
        }

        // Require minimum correlation strength
        guard bestR > 0.05 && bestLag > 0 else { return 0 }

        // Refine: parabolic interpolation around the peak for sub-sample accuracy
        var refinedLag = Double(bestLag)
        if bestLag > minLag && bestLag < maxLag {
            var rMinus: Double = 0
            var rPlus: Double = 0
            for i in 0..<(n - bestLag - 1) {
                rMinus += filtered[i] * filtered[i + bestLag - 1]
                rPlus += filtered[i] * filtered[i + bestLag + 1]
            }
            rMinus /= energy
            rPlus /= energy

            let denom = 2.0 * (2.0 * bestR - rMinus - rPlus)
            if denom > 0 {
                refinedLag = Double(bestLag) + (rMinus - rPlus) / denom
            }
        }

        let periodSeconds = refinedLag / actualFPS
        guard periodSeconds > 0 else { return 0 }

        let bpm = Int(round(60.0 / periodSeconds))
        guard bpm >= 40 && bpm <= 180 else { return 0 }

        return bpm
    }

    // MARK: - Confidence

    private func calculateConfidence(bpm: Int) -> Double {
        guard bpm > 0 else { return 0 }

        // Re-run autocorrelation and check the correlation strength
        let samples = Array(redSamples)
        let mean = samples.reduce(0, +) / Double(samples.count)
        let centered = samples.map { $0 - mean }

        var energy: Double = 0
        for v in centered { energy += v * v }
        guard energy > 0 else { return 0 }

        let times = Array(sampleTimes)
        let actualFPS: Double
        if times.count >= 2, let last = times.last, let first = times.first, last > first {
            actualFPS = Double(times.count - 1) / (last - first)
        } else {
            actualFPS = targetFPS
        }
        let expectedLag = Int(actualFPS * 60.0 / Double(bpm))

        guard expectedLag > 0 && expectedLag < centered.count / 2 else { return 0 }

        var r: Double = 0
        for i in 0..<(centered.count - expectedLag) {
            r += centered[i] * centered[i + expectedLag]
        }
        r /= energy

        // Map correlation to confidence: 0.1 = low, 0.5+ = high
        return max(0, min(1, (r - 0.05) / 0.45))
    }
}
