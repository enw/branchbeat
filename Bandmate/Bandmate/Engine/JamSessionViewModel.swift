import Foundation
import SwiftUI

@MainActor
final class JamSessionViewModel: ObservableObject {
    private enum DefaultsKey {
        static let kickLevel = "bandmate.mix.kickLevel"
        static let snareLevel = "bandmate.mix.snareLevel"
        static let hatLevel = "bandmate.mix.hatLevel"
        static let bassLevel = "bandmate.mix.bassLevel"
        static let keysLevel = "bandmate.mix.keysLevel"
        static let kickMuted = "bandmate.mix.kickMuted"
        static let snareMuted = "bandmate.mix.snareMuted"
        static let hatMuted = "bandmate.mix.hatMuted"
        static let bassMuted = "bandmate.mix.bassMuted"
        static let keysMuted = "bandmate.mix.keysMuted"
        static let modalityFrozen = "bandmate.harmony.modalityFrozen"
        static let modalityRoot = "bandmate.harmony.modalityRoot"
        static let modalityQuality = "bandmate.harmony.modalityQuality"
        static let songStructure = "bandmate.harmony.songStructure"
        static let swingEnabled = "bandmate.rhythm.swingEnabled"
    }

    @Published var metrics = LiveMetrics()
    @Published var selectedStyle: AccompanimentStyle = .ambient
    @Published var intensity: Double = 0.55 {
        didSet { audioEngine.intensity = intensity }
    }
    @Published var density: Double = 0.5 {
        didSet { audioEngine.density = density }
    }
    @Published var modalityFrozen = false {
        didSet {
            persistModality()
            applyModalityToEngine()
        }
    }
    @Published var frozenRoot: PitchClass = .c {
        didSet {
            persistModality()
            applyModalityToEngine()
        }
    }
    @Published var frozenQuality: ModalityQuality = .major7 {
        didSet {
            persistModality()
            applyModalityToEngine()
        }
    }
    @Published var songStructure: SongStructure = .staticModal {
        didSet {
            persistModality()
            applyModalityToEngine()
        }
    }
    @Published var onsetFloor: Double = 0.015 {
        didSet { audioEngine.onsetFloor = onsetFloor }
    }
    @Published var onsetSensitivity: Double = 1.35 {
        didSet { audioEngine.onsetSensitivity = onsetSensitivity }
    }
    @Published var swingEnabled = false {
        didSet {
            audioEngine.swingEnabled = swingEnabled
            UserDefaults.standard.set(swingEnabled, forKey: DefaultsKey.swingEnabled)
        }
    }
    @Published var kickLevel: Double = 0.9 {
        didSet {
            audioEngine.kickLevel = kickLevel
            UserDefaults.standard.set(kickLevel, forKey: DefaultsKey.kickLevel)
        }
    }
    @Published var snareLevel: Double = 0.72 {
        didSet {
            audioEngine.snareLevel = snareLevel
            UserDefaults.standard.set(snareLevel, forKey: DefaultsKey.snareLevel)
        }
    }
    @Published var hatLevel: Double = 0.42 {
        didSet {
            audioEngine.hatLevel = hatLevel
            UserDefaults.standard.set(hatLevel, forKey: DefaultsKey.hatLevel)
        }
    }
    @Published var bassLevel: Double = 0.78 {
        didSet {
            audioEngine.bassLevel = bassLevel
            UserDefaults.standard.set(bassLevel, forKey: DefaultsKey.bassLevel)
        }
    }
    @Published var keysLevel: Double = 0.58 {
        didSet {
            audioEngine.keysLevel = keysLevel
            UserDefaults.standard.set(keysLevel, forKey: DefaultsKey.keysLevel)
        }
    }
    @Published var kickMuted = false {
        didSet {
            audioEngine.kickMuted = kickMuted
            UserDefaults.standard.set(kickMuted, forKey: DefaultsKey.kickMuted)
        }
    }
    @Published var snareMuted = false {
        didSet {
            audioEngine.snareMuted = snareMuted
            UserDefaults.standard.set(snareMuted, forKey: DefaultsKey.snareMuted)
        }
    }
    @Published var hatMuted = false {
        didSet {
            audioEngine.hatMuted = hatMuted
            UserDefaults.standard.set(hatMuted, forKey: DefaultsKey.hatMuted)
        }
    }
    @Published var bassMuted = false {
        didSet {
            audioEngine.bassMuted = bassMuted
            UserDefaults.standard.set(bassMuted, forKey: DefaultsKey.bassMuted)
        }
    }
    @Published var keysMuted = false {
        didSet {
            audioEngine.keysMuted = keysMuted
            UserDefaults.standard.set(keysMuted, forKey: DefaultsKey.keysMuted)
        }
    }
    @Published var isRunning = false
    @Published var showPermissionAlert = false
    @Published var currentStep = 0
    @Published var transportDescription = "Waiting for session start"

    private let audioEngine: BandmateAudioEngine

    init(audioEngine: BandmateAudioEngine = BandmateAudioEngine()) {
        self.audioEngine = audioEngine
        loadMixDefaults()
        applyMixToEngine()
        loadModalityDefaults()
        applyModalityToEngine()

        audioEngine.onMetrics = { [weak self] metrics in
            Task { @MainActor in
                self?.metrics = metrics
            }
        }

        audioEngine.onStep = { [weak self] step, transport in
            Task { @MainActor in
                self?.currentStep = step
                self?.transportDescription = transport
            }
        }
    }

    func toggleSession() {
        if isRunning {
            audioEngine.stop()
            isRunning = false
            return
        }

        audioEngine.start { [weak self] granted in
            Task { @MainActor in
                if granted {
                    self?.isRunning = true
                } else {
                    self?.showPermissionAlert = true
                }
            }
        }
    }

    func updateStyle(_ style: AccompanimentStyle) {
        audioEngine.style = style
    }

    var pitchDisplay: String {
        guard let noteName = metrics.noteName else { return "--" }
        return "\(noteName) \(Int(metrics.pitchHz.rounded())) Hz"
    }

    var tonalCenterDisplay: String {
        metrics.tonalCenter
    }

    var inputRouteDisplay: String {
        metrics.inputRoute
    }

    var modalityDisplay: String {
        activeModality?.displayName ?? "Adaptive"
    }

    var freezeDescription: String {
        guard let activeModality else {
            return "Adaptive mode follows the live tonal center estimate."
        }

        if songStructure == .staticModal {
            return "Frozen harmony is authoritative. Bass and keys stay inside \(activeModality.displayName)."
        }

        let base = FrozenModality(root: frozenRoot, quality: frozenQuality).displayName
        return "Frozen harmony is authoritative. Bandmate cycles \(songStructure.displayName) from \(base)."
    }

    func resetCalibration() {
        onsetFloor = 0.015
        onsetSensitivity = 1.35
    }

    func resetLevels() {
        kickLevel = 0.9
        snareLevel = 0.72
        hatLevel = 0.42
        bassLevel = 0.78
        keysLevel = 0.58
        kickMuted = false
        snareMuted = false
        hatMuted = false
        bassMuted = false
        keysMuted = false
    }

    var activeModality: FrozenModality? {
        modalityFrozen ? FrozenModality(root: frozenRoot, quality: frozenQuality) : nil
    }

    func toggleMute(for instrument: MixInstrument) {
        switch instrument {
        case .kick:
            kickMuted.toggle()
        case .snare:
            snareMuted.toggle()
        case .hat:
            hatMuted.toggle()
        case .bass:
            bassMuted.toggle()
        case .keys:
            keysMuted.toggle()
        }
    }

    func isMuted(_ instrument: MixInstrument) -> Bool {
        switch instrument {
        case .kick:
            kickMuted
        case .snare:
            snareMuted
        case .hat:
            hatMuted
        case .bass:
            bassMuted
        case .keys:
            keysMuted
        }
    }

    private func loadMixDefaults() {
        let defaults = UserDefaults.standard
        kickLevel = defaults.object(forKey: DefaultsKey.kickLevel) as? Double ?? kickLevel
        snareLevel = defaults.object(forKey: DefaultsKey.snareLevel) as? Double ?? snareLevel
        hatLevel = defaults.object(forKey: DefaultsKey.hatLevel) as? Double ?? hatLevel
        bassLevel = defaults.object(forKey: DefaultsKey.bassLevel) as? Double ?? bassLevel
        keysLevel = defaults.object(forKey: DefaultsKey.keysLevel) as? Double ?? keysLevel
        kickMuted = defaults.bool(forKey: DefaultsKey.kickMuted)
        snareMuted = defaults.bool(forKey: DefaultsKey.snareMuted)
        hatMuted = defaults.bool(forKey: DefaultsKey.hatMuted)
        bassMuted = defaults.bool(forKey: DefaultsKey.bassMuted)
        keysMuted = defaults.bool(forKey: DefaultsKey.keysMuted)
        swingEnabled = defaults.bool(forKey: DefaultsKey.swingEnabled)
    }

    private func applyMixToEngine() {
        audioEngine.kickLevel = kickLevel
        audioEngine.snareLevel = snareLevel
        audioEngine.hatLevel = hatLevel
        audioEngine.bassLevel = bassLevel
        audioEngine.keysLevel = keysLevel
        audioEngine.swingEnabled = swingEnabled
        audioEngine.kickMuted = kickMuted
        audioEngine.snareMuted = snareMuted
        audioEngine.hatMuted = hatMuted
        audioEngine.bassMuted = bassMuted
        audioEngine.keysMuted = keysMuted
    }

    private func loadModalityDefaults() {
        let defaults = UserDefaults.standard
        modalityFrozen = defaults.bool(forKey: DefaultsKey.modalityFrozen)
        if let rootRaw = defaults.string(forKey: DefaultsKey.modalityRoot), let root = PitchClass(rawValue: rootRaw) {
            frozenRoot = root
        }
        if let qualityRaw = defaults.string(forKey: DefaultsKey.modalityQuality), let quality = ModalityQuality(rawValue: qualityRaw) {
            frozenQuality = quality
        }
        if let structureRaw = defaults.string(forKey: DefaultsKey.songStructure), let structure = SongStructure(rawValue: structureRaw) {
            songStructure = structure
        }
    }

    private func persistModality() {
        let defaults = UserDefaults.standard
        defaults.set(modalityFrozen, forKey: DefaultsKey.modalityFrozen)
        defaults.set(frozenRoot.rawValue, forKey: DefaultsKey.modalityRoot)
        defaults.set(frozenQuality.rawValue, forKey: DefaultsKey.modalityQuality)
        defaults.set(songStructure.rawValue, forKey: DefaultsKey.songStructure)
    }

    private func applyModalityToEngine() {
        audioEngine.frozenModality = activeModality
        audioEngine.songStructure = songStructure
    }

    static var preview: JamSessionViewModel {
        let model = JamSessionViewModel(audioEngine: .preview)
        model.metrics = LiveMetrics(
            pitchHz: 220,
            midiNote: 57,
            noteName: "A3",
            tonalCenter: "A minor",
            energy: 0.62,
            bpm: 104,
            confidence: 0.74,
            lastOnsetAge: 0.18,
            onsetThreshold: 0.05,
            inputRoute: "Built-in Microphone",
            sampleRate: 44_100,
            ioBufferDuration: 0.0116,
            onsetCount: 9,
            activeModality: "C Major 7"
        )
        model.currentStep = 5
        model.transportDescription = "BPM 104.0 | step 5 | confidence 0.74"
        model.isRunning = true
        model.modalityFrozen = true
        model.songStructure = .iiVIMajor
        return model
    }
}

enum MixInstrument: String, CaseIterable, Identifiable {
    case kick
    case snare
    case hat
    case bass
    case keys

    var id: String { rawValue }

    var title: String {
        rawValue.capitalized
    }
}
