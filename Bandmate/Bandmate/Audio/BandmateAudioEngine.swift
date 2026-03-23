import AVFoundation
import Accelerate
import Foundation
import QuartzCore

final class BandmateAudioEngine {
    var onMetrics: ((LiveMetrics) -> Void)?
    var onStep: ((Int, String) -> Void)?

    var style: AccompanimentStyle = .ambient {
        didSet { accompaniment.style = style }
    }
    var intensity: Double = 0.55 {
        didSet { accompaniment.intensity = intensity }
    }
    var density: Double = 0.5 {
        didSet { accompaniment.density = density }
    }
    var swingEnabled = false
    var songStructure: SongStructure = .staticModal {
        didSet { accompaniment.songStructure = songStructure }
    }
    var onsetFloor: Double = 0.015
    var onsetSensitivity: Double = 1.35
    var frozenModality: FrozenModality? {
        didSet {
            accompaniment.frozenModality = frozenModality
            latestMetrics.activeModality = frozenModality?.displayName ?? "Adaptive"
            latestMetrics.activeStructure = frozenModality == nil ? "Adaptive" : songStructure.displayName
            onMetrics?(latestMetrics)
        }
    }
    var kickLevel: Double = 0.9 {
        didSet { applyLevels() }
    }
    var snareLevel: Double = 0.72 {
        didSet { applyLevels() }
    }
    var hatLevel: Double = 0.42 {
        didSet { applyLevels() }
    }
    var bassLevel: Double = 0.78 {
        didSet { applyLevels() }
    }
    var keysLevel: Double = 0.58 {
        didSet { applyLevels() }
    }
    var kickMuted = false {
        didSet { applyLevels() }
    }
    var snareMuted = false {
        didSet { applyLevels() }
    }
    var hatMuted = false {
        didSet { applyLevels() }
    }
    var bassMuted = false {
        didSet { applyLevels() }
    }
    var keysMuted = false {
        didSet { applyLevels() }
    }

    private let engine = AVAudioEngine()
    private let kickNode = AVAudioPlayerNode()
    private let snareNode = AVAudioPlayerNode()
    private let hatNode = AVAudioPlayerNode()
    private let openHatNode = AVAudioPlayerNode()
    private let bassNode = AVAudioPlayerNode()
    private let keysNode = AVAudioPlayerNode()

    private let analysisQueue = DispatchQueue(label: "Bandmate.analysis")
    private let transport = TransportClock()
    private let accompaniment = AccompanimentEngine()
    private let pitchDetector = PitchDetector()

    private var sampleRate: Double = 44_100
    private var latestMetrics = LiveMetrics()
    private var recentMIDINotes: [Int] = []
    private var lastEnergy = 0.0
    private var lastOnsetTime = CACurrentMediaTime()
    private var onsetTimes: [CFTimeInterval] = []
    private var isConfigured = false
    private var isRunning = false
    private var kickBuffer: AVAudioPCMBuffer?
    private var snareBuffer: AVAudioPCMBuffer?
    private var hatBuffer: AVAudioPCMBuffer?
    private var openHatBuffer: AVAudioPCMBuffer?
    private var bassBufferCache: [String: AVAudioPCMBuffer] = [:]
    private var keysBufferCache: [String: AVAudioPCMBuffer] = [:]
    private var routeObserver: NSObjectProtocol?

    func start(_ completion: @escaping (Bool) -> Void) {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            configureAndStartIfNeeded(completion)
        case .denied:
            completion(false)
        case .undetermined:
            AVAudioApplication.requestRecordPermission { [weak self] granted in
                if granted {
                    self?.configureAndStartIfNeeded(completion)
                } else {
                    completion(false)
                }
            }
        @unknown default:
            completion(false)
        }
    }

    func stop() {
        guard isRunning else { return }
        transport.stop()
        accompaniment.resetVoicingState()
        [kickNode, snareNode, hatNode, openHatNode, bassNode, keysNode].forEach {
            $0.stop()
            $0.reset()
        }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isConfigured = false
        isRunning = false
        latestMetrics = LiveMetrics()
        onsetTimes.removeAll()
        recentMIDINotes.removeAll()
        bassBufferCache.removeAll()
        keysBufferCache.removeAll()
        unregisterRouteObserver()
    }

    private func configureAndStartIfNeeded(_ completion: @escaping (Bool) -> Void) {
        analysisQueue.async { [weak self] in
            guard let self else { return }
            do {
                try self.configureSession()
                try self.configureEngine()
                self.transport.start(
                    bpmProvider: { [weak self] in self?.latestMetrics.bpm ?? 96 },
                    stepHandler: { [weak self] step, barIndex, interval in
                        self?.handleStep(step, barIndex: barIndex, interval: interval)
                    }
                )
                self.isRunning = true
                completion(true)
            } catch {
                print("Bandmate engine failed to start: \(error)")
                completion(false)
            }
        }
    }

    private func configureSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .mixWithOthers, .allowBluetoothHFP])
        try session.setPreferredSampleRate(44_100)
        try session.setPreferredIOBufferDuration(0.0116)
        try session.setActive(true)
        sampleRate = session.sampleRate
        latestMetrics.sampleRate = sampleRate
        latestMetrics.ioBufferDuration = session.ioBufferDuration
        latestMetrics.inputRoute = session.currentRoute.inputs.first?.portName ?? "No input"
        latestMetrics.activeModality = frozenModality?.displayName ?? "Adaptive"
        latestMetrics.activeStructure = frozenModality == nil ? "Adaptive" : songStructure.displayName
        latestMetrics.activeRhythmFeel = swingEnabled ? "Swing" : "Straight"
        registerRouteObserver()
    }

    private func configureEngine() throws {
        guard !isConfigured else { return }

        engine.attach(kickNode)
        engine.attach(snareNode)
        engine.attach(hatNode)
        engine.attach(openHatNode)
        engine.attach(bassNode)
        engine.attach(keysNode)

        let inputFormat = engine.inputNode.inputFormat(forBus: 0)
        let mixerFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) ?? inputFormat

        engine.connect(kickNode, to: engine.mainMixerNode, format: mixerFormat)
        engine.connect(snareNode, to: engine.mainMixerNode, format: mixerFormat)
        engine.connect(hatNode, to: engine.mainMixerNode, format: mixerFormat)
        engine.connect(openHatNode, to: engine.mainMixerNode, format: mixerFormat)
        engine.connect(bassNode, to: engine.mainMixerNode, format: mixerFormat)
        engine.connect(keysNode, to: engine.mainMixerNode, format: mixerFormat)

        installTap(format: inputFormat)
        prepareBuffers()
        applyLevels()

        try engine.start()
        accompaniment.resetVoicingState()
        [kickNode, snareNode, hatNode, openHatNode, bassNode, keysNode].forEach { $0.play() }

        isConfigured = true
    }

    private func installTap(format: AVAudioFormat) {
        engine.inputNode.removeTap(onBus: 0)
        engine.inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.analysisQueue.async {
                self?.process(buffer: buffer)
            }
        }
    }

    private func process(buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData?[0] else { return }
        let frameCount = Int(buffer.frameLength)
        let samples = Array(UnsafeBufferPointer(start: channelData, count: frameCount))
        let energy = rms(samples)

        var metrics = latestMetrics
        metrics.energy = energy
        metrics.lastOnsetAge = CACurrentMediaTime() - lastOnsetTime
        metrics.onsetThreshold = max(0.004, max(onsetFloor, lastEnergy * onsetSensitivity))

        if let pitch = pitchDetector.estimatePitch(samples: samples, sampleRate: sampleRate) {
            let midi = Int(round(69 + 12 * log2(pitch / 440.0)))
            recentMIDINotes.append(midi)
            recentMIDINotes = Array(recentMIDINotes.suffix(12))
            metrics.pitchHz = pitch
            metrics.midiNote = midi
            metrics.noteName = Self.noteName(for: midi)
            metrics.tonalCenter = Self.tonalCenter(for: recentMIDINotes)
        }

        let onsetThreshold = metrics.onsetThreshold
        if energy > onsetThreshold, energy > onsetFloor {
            registerOnset()
            metrics.bpm = estimatedBPM()
            metrics.lastOnsetAge = 0
        }

        lastEnergy = energy
        metrics.confidence = confidence(energy: energy, midiAvailable: metrics.midiNote != nil)
        latestMetrics = metrics
        onMetrics?(metrics)
    }

    private func handleStep(_ step: Int, barIndex: Int, interval: TimeInterval) {
        let metrics = latestMetrics
        let activeModality = accompaniment.currentModality(metrics: metrics, barIndex: barIndex)
        let progressionStep = accompaniment.progressionStep(barIndex: barIndex)
        latestMetrics.activeModality = activeModality?.displayName ?? (frozenModality?.displayName ?? "Adaptive")
        latestMetrics.activeStructure = frozenModality == nil ? "Adaptive" : songStructure.displayName
        latestMetrics.activeRhythmFeel = swingEnabled ? "Swing" : "Straight"
        latestMetrics.progressionStepLabel = progressionStep.numeral
        latestMetrics.progressionChordLabel = activeModality?.displayName ?? "--"
        latestMetrics.progressionPosition = frozenModality == nil
            ? "Adaptive"
            : "Bar \((barIndex % songStructure.stepCount) + 1) of \(songStructure.stepCount)"
        let events = accompaniment.events(
            forStep: step,
            barIndex: barIndex,
            metrics: metrics,
            bpm: metrics.bpm
        )
        let lookahead = min(0.08, max(0.03, interval * 0.6))
        let swingOffset = swingOffsetSeconds(forStep: step, interval: interval)
        let hostTime = mach_absolute_time() + AVAudioTime.hostTime(forSeconds: lookahead + swingOffset)
        let eventTime = AVAudioTime(hostTime: hostTime)

        for event in events {
            switch event {
            case .kick:
                if let kickBuffer {
                    kickNode.scheduleBuffer(kickBuffer, at: eventTime)
                }
            case .snare:
                if let snareBuffer {
                    snareNode.scheduleBuffer(snareBuffer, at: eventTime)
                }
            case .hat(let open):
                if open {
                    if let openHatBuffer {
                        openHatNode.scheduleBuffer(openHatBuffer, at: eventTime)
                    }
                } else if let hatBuffer {
                    hatNode.scheduleBuffer(hatBuffer, at: eventTime)
                }
            case .bass(let frequency, let duration):
                bassNode.scheduleBuffer(cachedBassBuffer(frequency: frequency, duration: duration), at: eventTime)
            case .keys(let frequencies, let duration):
                keysNode.scheduleBuffer(cachedKeysBuffer(frequencies: frequencies, duration: duration), at: eventTime)
            }
        }

        let transportString = String(
            format: "BPM %.1f | bar %d | step %d | confidence %.2f | center %@ | mode %@",
            metrics.bpm,
            barIndex + 1,
            step,
            metrics.confidence,
            metrics.tonalCenter,
            latestMetrics.activeModality
        )
        onStep?(step, transportString)
    }

    private func swingOffsetSeconds(forStep step: Int, interval: TimeInterval) -> TimeInterval {
        guard swingEnabled else { return 0 }
        let swungSteps = [2, 6, 10, 14]
        return swungSteps.contains(step) ? interval * 0.32 : 0
    }

    private func registerOnset() {
        let now = CACurrentMediaTime()
        if now - lastOnsetTime > 0.18 {
            onsetTimes.append(now)
            onsetTimes = Array(onsetTimes.suffix(8))
            lastOnsetTime = now
            latestMetrics.onsetCount = onsetTimes.count
        }
    }

    private func estimatedBPM() -> Double {
        guard onsetTimes.count >= 2 else { return latestMetrics.bpm }
        let intervals = zip(onsetTimes.dropFirst(), onsetTimes).map { newer, older in
            newer - older
        }
        let filtered = intervals.filter { $0 > 0.3 && $0 < 1.2 }
        guard !filtered.isEmpty else { return latestMetrics.bpm }
        let avg = filtered.reduce(0, +) / Double(filtered.count)
        let measured = max(60, min(180, 60.0 / avg))
        return latestMetrics.bpm == 0 ? measured : latestMetrics.bpm * 0.72 + measured * 0.28
    }

    private func rms(_ samples: [Float]) -> Double {
        var result: Float = 0
        vDSP_rmsqv(samples, 1, &result, vDSP_Length(samples.count))
        return Double(result)
    }

    private func confidence(energy: Double, midiAvailable: Bool) -> Double {
        let energyConfidence = min(1, energy * 14)
        let pitchConfidence = midiAvailable ? 0.35 : 0
        return min(1, energyConfidence * 0.65 + pitchConfidence)
    }

    private func prepareBuffers() {
        kickBuffer = SimpleSynth.makeKick(sampleRate: sampleRate)
        snareBuffer = SimpleSynth.makeSnare(sampleRate: sampleRate)
        hatBuffer = SimpleSynth.makeHat(sampleRate: sampleRate)
        openHatBuffer = SimpleSynth.makeOpenHat(sampleRate: sampleRate)
        bassBufferCache.removeAll()
        keysBufferCache.removeAll()
    }

    private func applyLevels() {
        kickNode.volume = Float(kickMuted ? 0 : kickLevel)
        snareNode.volume = Float(snareMuted ? 0 : snareLevel)
        hatNode.volume = Float(hatMuted ? 0 : hatLevel)
        openHatNode.volume = Float(hatMuted ? 0 : hatLevel * 0.9)
        bassNode.volume = Float(bassMuted ? 0 : bassLevel)
        keysNode.volume = Float(keysMuted ? 0 : keysLevel)
    }

    private func cachedBassBuffer(frequency: Double, duration: Double) -> AVAudioPCMBuffer {
        let midi = Int(round(69 + 12 * log2(frequency / 440.0)))
        let durationBucket = Int((duration * 1000).rounded())
        let key = "\(midi)-\(durationBucket)"
        if let cached = bassBufferCache[key] {
            return cached
        }
        let buffer = SimpleSynth.makeBass(frequency: frequency, duration: duration, sampleRate: sampleRate)
        bassBufferCache[key] = buffer
        return buffer
    }

    private func cachedKeysBuffer(frequencies: [Double], duration: Double) -> AVAudioPCMBuffer {
        let rounded = frequencies.map { Int(round(12 * log2($0 / 440.0) + 69)) }
        let durationBucket = Int((duration * 1000).rounded())
        let key = rounded.map(String.init).joined(separator: "-") + ":\(durationBucket)"
        if let cached = keysBufferCache[key] {
            return cached
        }
        let buffer = SimpleSynth.makeKeys(frequencies: frequencies, duration: duration, sampleRate: sampleRate)
        keysBufferCache[key] = buffer
        return buffer
    }

    private func registerRouteObserver() {
        guard routeObserver == nil else { return }
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: nil
        ) { [weak self] _ in
            self?.analysisQueue.async {
                guard let self else { return }
                let session = AVAudioSession.sharedInstance()
                self.sampleRate = session.sampleRate
                self.latestMetrics.inputRoute = session.currentRoute.inputs.first?.portName ?? "No input"
                self.latestMetrics.sampleRate = session.sampleRate
                self.latestMetrics.ioBufferDuration = session.ioBufferDuration
                self.prepareBuffers()
                self.onMetrics?(self.latestMetrics)
            }
        }
    }

    private func unregisterRouteObserver() {
        if let routeObserver {
            NotificationCenter.default.removeObserver(routeObserver)
            self.routeObserver = nil
        }
    }

    private static func noteName(for midi: Int) -> String {
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        let note = names[((midi % 12) + 12) % 12]
        let octave = (midi / 12) - 1
        return "\(note)\(octave)"
    }

    private static func tonalCenter(for notes: [Int]) -> String {
        guard !notes.isEmpty else { return "--" }
        let pcs = notes.map { (($0 % 12) + 12) % 12 }
        let counts = Dictionary(grouping: pcs, by: { $0 }).mapValues(\.count)
        let center = counts.max { $0.value < $1.value }?.key ?? 0
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        let mode = pcs.filter { [center, (center + 3) % 12, (center + 10) % 12].contains($0) }.count > notes.count / 3 ? "minor" : "major"
        return "\(names[center]) \(mode)"
    }

    static let preview = BandmateAudioEngine()
}
