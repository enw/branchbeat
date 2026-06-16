import Foundation
import Combine

@MainActor
final class JamSessionViewModel: ObservableObject {
    enum Screen {
        case rhythm
        case capture
        case decision
    }

    struct SessionState: Codable {
        var name: String
        var selectedRhythm: RhythmType?
        var currentNode: IdeaNode?
        var draftClip: MidiClipData
        var candidates: [VariationCandidate]
        var config: GenerationConfig
        var captureStepIndex: Int
    }

    private enum DefaultsKey {
        static let sessionState = "branchbeat.session.state"
    }

    @Published var sessionName: String
    @Published var screen: Screen
    @Published var selectedRhythm: RhythmType?
    @Published var currentNode: IdeaNode?
    @Published var draftClip: MidiClipData
    @Published var candidates: [VariationCandidate]
    @Published var config: GenerationConfig
    @Published var captureStepIndex: Int
    @Published var isShowingAdvancedControls = false
    @Published var activePlaybackTitle = "Silent"
    @Published var isLoopPlaying = false

    private let audioEngine: BandmateAudioEngine
    private let generator = VariationGenerator()
    private let sessionID: UUID

    init(audioEngine: BandmateAudioEngine = BandmateAudioEngine()) {
        self.audioEngine = audioEngine
        if let restored = Self.loadState() {
            sessionName = restored.name
            selectedRhythm = restored.selectedRhythm
            currentNode = restored.currentNode
            draftClip = restored.draftClip
            candidates = restored.candidates
            config = restored.config
            captureStepIndex = restored.captureStepIndex
            screen = restored.selectedRhythm == nil ? .rhythm : (restored.candidates.isEmpty ? .capture : .decision)
            sessionID = restored.currentNode?.sessionId ?? UUID()
        } else {
            sessionName = SessionNameGenerator.makeName()
            selectedRhythm = nil
            currentNode = nil
            draftClip = MidiClipData.empty(bpm: RhythmType.pop.defaultTempo)
            candidates = []
            config = GenerationConfig()
            captureStepIndex = 0
            screen = .rhythm
            sessionID = UUID()
        }

        audioEngine.onPlaybackStateChanged = { [weak self] title, isPlaying in
            Task { @MainActor in
                self?.activePlaybackTitle = title
                self?.isLoopPlaying = isPlaying
            }
        }
    }

    var canGenerateVariations: Bool {
        draftClip.notes.count >= 2 && selectedRhythm != nil
    }

    var currentIdeaSummary: String {
        if let currentNode {
            return currentNode.summary
        }
        if draftClip.notes.isEmpty {
            return "No melody captured yet"
        }
        return "Draft melody with \(draftClip.notes.count) notes"
    }

    var rhythmSubtitle: String {
        selectedRhythm?.tagline ?? "Choose a rhythm to set the groove and defaults."
    }

    var draftNotesDisplay: [String] {
        let labels = draftClip.notes
            .sorted(by: { $0.startBeat < $1.startBeat })
            .map { NoteFormatter.noteName(midi: $0.pitch) }
        if labels.isEmpty {
            return Array(repeating: "·", count: draftClip.slotCount)
        }

        var output = Array(repeating: "·", count: draftClip.slotCount)
        for note in draftClip.notes {
            let index = min(max(Int((note.startBeat / draftClip.stepSize).rounded()), 0), draftClip.slotCount - 1)
            output[index] = NoteFormatter.noteName(midi: note.pitch)
        }
        return output
    }

    func selectRhythm(_ rhythm: RhythmType) {
        selectedRhythm = rhythm
        draftClip.bpm = rhythm.defaultTempo
        config = rhythm.defaultConfig
        screen = .capture
        clearCandidates()
        autosave()
    }

    func previewRhythm(_ rhythm: RhythmType) {
        audioEngine.playRhythmPreview(for: rhythm)
    }

    func renameSession(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        sessionName = trimmed.isEmpty ? SessionNameGenerator.makeName() : trimmed
        autosave()
    }

    func capture(pitch: Int) {
        guard let rhythm = selectedRhythm else { return }
        let startBeat = Double(captureStepIndex) * draftClip.stepSize
        let duration = rhythm.noteDuration(stepSize: draftClip.stepSize)
        let note = MidiNoteEvent(pitch: pitch, velocity: 108, startBeat: startBeat, durationBeats: duration)

        if let existingIndex = draftClip.notes.firstIndex(where: { abs($0.startBeat - startBeat) < 0.001 }) {
            draftClip.notes[existingIndex] = note
        } else {
            draftClip.notes.append(note)
            draftClip.notes.sort(by: { $0.startBeat < $1.startBeat })
        }

        captureStepIndex = (captureStepIndex + 1) % draftClip.slotCount
        audioEngine.playPreview(pitch: pitch)
        autosave()
    }

    func clearDraft() {
        draftClip.notes.removeAll()
        captureStepIndex = 0
        clearCandidates()
        audioEngine.stopLoop()
        autosave()
    }

    func auditionDraft() {
        audioEngine.playLoop(clip: draftClip, title: "Draft")
    }

    func generateVariations() {
        guard let rhythm = selectedRhythm, canGenerateVariations else { return }

        let sourceNode = currentNode ?? IdeaNode(
            id: UUID(),
            sessionId: sessionID,
            parentId: nil,
            type: .melody,
            data: draftClip,
            config: config,
            rhythm: rhythm,
            createdAt: .now
        )

        currentNode = sourceNode
        candidates = generator.generate(from: sourceNode, rhythm: rhythm, config: config)
        screen = .decision
        if let first = candidates.first {
            audioEngine.playLoop(clip: first.clip, title: first.title)
        }
        autosave()
    }

    func audition(_ candidate: VariationCandidate) {
        audioEngine.playLoop(clip: candidate.clip, title: candidate.title)
    }

    func keep(_ candidate: VariationCandidate) {
        guard let rhythm = selectedRhythm else { return }

        let committed = IdeaNode(
            id: UUID(),
            sessionId: sessionID,
            parentId: currentNode?.id,
            type: .melody,
            data: candidate.clip,
            config: config,
            rhythm: rhythm,
            createdAt: .now
        )

        currentNode = committed
        draftClip = candidate.clip
        candidates = []
        captureStepIndex = 0
        screen = .capture
        audioEngine.playLoop(clip: committed.data, title: "Current Idea")
        autosave()
    }

    func discard(_ candidate: VariationCandidate) {
        candidates.removeAll(where: { $0.id == candidate.id })
        if let next = candidates.first {
            audioEngine.playLoop(clip: next.clip, title: next.title)
        } else {
            screen = .capture
            audioEngine.playLoop(clip: draftClip, title: "Draft")
        }
        autosave()
    }

    func reopenCapture() {
        screen = .capture
        clearCandidates()
        audioEngine.playLoop(clip: draftClip, title: "Draft")
    }

    func resetSession() {
        sessionName = SessionNameGenerator.makeName()
        selectedRhythm = nil
        currentNode = nil
        draftClip = MidiClipData.empty(bpm: RhythmType.pop.defaultTempo)
        candidates = []
        config = GenerationConfig()
        captureStepIndex = 0
        screen = .rhythm
        isShowingAdvancedControls = false
        audioEngine.stopLoop()
        autosave()
    }

    func stopPlayback() {
        audioEngine.stopLoop()
    }

    private func clearCandidates() {
        candidates = []
    }

    private func autosave() {
        let state = SessionState(
            name: sessionName,
            selectedRhythm: selectedRhythm,
            currentNode: currentNode,
            draftClip: draftClip,
            candidates: candidates,
            config: config,
            captureStepIndex: captureStepIndex
        )

        guard let data = try? JSONEncoder().encode(state) else { return }
        UserDefaults.standard.set(data, forKey: DefaultsKey.sessionState)
    }

    private static func loadState() -> SessionState? {
        guard let data = UserDefaults.standard.data(forKey: DefaultsKey.sessionState) else { return nil }
        return try? JSONDecoder().decode(SessionState.self, from: data)
    }
}

enum RhythmType: String, Codable, CaseIterable, Identifiable {
    case pop
    case rock
    case jazz
    case reggae

    var id: String { rawValue }

    var title: String {
        rawValue.capitalized
    }

    var tagline: String {
        switch self {
        case .pop:
            "Hook-forward and tidy, with bright repetition."
        case .rock:
            "Punchy backbeat, bigger attitude, tighter phrasing."
        case .jazz:
            "Swing-ready and more exploratory with lighter touch."
        case .reggae:
            "Offbeat accents, space, and springy syncopation."
        }
    }

    var defaultTempo: Double {
        switch self {
        case .pop: 112
        case .rock: 108
        case .jazz: 132
        case .reggae: 84
        }
    }

    var defaultConfig: GenerationConfig {
        switch self {
        case .pop:
            GenerationConfig(complexity: 0.42, dynamics: 0.60, density: 0.58, variation: 0.38)
        case .rock:
            GenerationConfig(complexity: 0.46, dynamics: 0.74, density: 0.62, variation: 0.34)
        case .jazz:
            GenerationConfig(complexity: 0.68, dynamics: 0.52, density: 0.44, variation: 0.66)
        case .reggae:
            GenerationConfig(complexity: 0.48, dynamics: 0.50, density: 0.34, variation: 0.52)
        }
    }

    var previewNotes: [Int] {
        switch self {
        case .pop:
            [60, 64, 67, 72]
        case .rock:
            [55, 60, 62, 67]
        case .jazz:
            [60, 63, 67, 70]
        case .reggae:
            [60, 67, 64, 72]
        }
    }

    func noteDuration(stepSize: Double) -> Double {
        switch self {
        case .jazz:
            stepSize * 0.8
        case .reggae:
            stepSize * 0.55
        default:
            stepSize * 0.9
        }
    }
}

struct GenerationConfig: Codable {
    var complexity: Double = 0.5
    var dynamics: Double = 0.5
    var density: Double = 0.5
    var variation: Double = 0.5
}

struct MidiNoteEvent: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var pitch: Int
    var velocity: Int
    var startBeat: Double
    var durationBeats: Double
}

struct MidiClipData: Codable, Hashable {
    var bars: Int
    var bpm: Double
    var notes: [MidiNoteEvent]

    var stepSize: Double { 0.5 }
    var slotCount: Int { bars * 8 }
    var loopDuration: TimeInterval { Double(bars) * 4.0 * 60.0 / bpm }

    static func empty(bpm: Double) -> MidiClipData {
        MidiClipData(bars: 1, bpm: bpm, notes: [])
    }
}

struct IdeaNode: Codable, Identifiable {
    var id: UUID
    var sessionId: UUID
    var parentId: UUID?
    var type: IdeaType
    var data: MidiClipData
    var config: GenerationConfig
    var rhythm: RhythmType
    var createdAt: Date

    var summary: String {
        let notes = data.notes
            .sorted(by: { $0.startBeat < $1.startBeat })
            .map { NoteFormatter.noteName(midi: $0.pitch) }
            .joined(separator: " ")
        return notes.isEmpty ? "Empty idea" : notes
    }
}

enum IdeaType: String, Codable {
    case melody
}

struct VariationCandidate: Codable, Identifiable, Hashable {
    var id: UUID
    var title: String
    var summary: String
    var clip: MidiClipData
    var transforms: [String]
}

private struct SessionNameGenerator {
    static func makeName() -> String {
        let adjectives = ["Purple", "Glass", "Neon", "Silver", "Midnight", "Velvet", "Solar", "Wild"]
        let nouns = ["Echo", "River", "Static", "Pulse", "Bloom", "Signal", "Orbit", "Current"]
        return "\(adjectives.randomElement() ?? "Neon") \(nouns.randomElement() ?? "Pulse")"
    }
}

private struct NoteFormatter {
    static func noteName(midi: Int) -> String {
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        let note = names[((midi % 12) + 12) % 12]
        let octave = (midi / 12) - 1
        return "\(note)\(octave)"
    }
}

private struct VariationGenerator {
    private let targetNoteCount = 8

    func generate(from node: IdeaNode, rhythm: RhythmType, config: GenerationConfig) -> [VariationCandidate] {
        let baseNotes = node.data.notes.sorted(by: { $0.startBeat < $1.startBeat })
        guard !baseNotes.isEmpty else { return [] }
        let phraseNotes = normalizedPhrase(from: baseNotes, stepSize: node.data.stepSize, bpm: node.data.bpm)

        return (0..<3).map { index in
            let transformed = transform(notes: phraseNotes, candidateIndex: index, rhythm: rhythm, config: config)
            let clip = MidiClipData(bars: node.data.bars, bpm: node.data.bpm, notes: transformed)
            return VariationCandidate(
                id: UUID(),
                title: title(for: index),
                summary: transformed.map { NoteFormatter.noteName(midi: $0.pitch) }.joined(separator: " "),
                clip: clip,
                transforms: transformLabels(for: index, rhythm: rhythm)
            )
        }
    }

    private func normalizedPhrase(from notes: [MidiNoteEvent], stepSize: Double, bpm: Double) -> [MidiNoteEvent] {
        let sorted = notes.sorted(by: { $0.startBeat < $1.startBeat })
        let expanded = expandedNotes(from: sorted)
        let trimmed = Array(expanded.prefix(targetNoteCount))

        return trimmed.enumerated().map { index, note in
            var updated = note
            updated.id = UUID()
            updated.startBeat = Double(index) * stepSize
            updated.durationBeats = max(stepSize * 0.75, min(stepSize, note.durationBeats))
            return updated
        }
    }

    private func expandedNotes(from notes: [MidiNoteEvent]) -> [MidiNoteEvent] {
        guard !notes.isEmpty else { return [] }
        if notes.count >= targetNoteCount {
            return notes
        }

        var expanded = notes
        var cursor = 0
        while expanded.count < targetNoteCount {
            let source = notes[cursor % notes.count]
            var next = source
            let cycle = expanded.count / max(1, notes.count)
            let lift = cycle.isMultiple(of: 2) ? 0 : 2
            next.id = UUID()
            next.pitch = min(84, max(48, source.pitch + lift))
            expanded.append(next)
            cursor += 1
        }
        return expanded
    }

    private func transform(notes: [MidiNoteEvent], candidateIndex: Int, rhythm: RhythmType, config: GenerationConfig) -> [MidiNoteEvent] {
        notes.enumerated().map { offset, note in
            var updated = note
            switch candidateIndex {
            case 0:
                updated.pitch = note.pitch + motifShift(for: rhythm, noteOffset: offset)
                updated.durationBeats = min(0.9, note.durationBeats * (1.0 + config.dynamics * 0.15))
            case 1:
                updated.startBeat = max(0, note.startBeat + syncopationOffset(for: rhythm, noteOffset: offset))
                updated.pitch = note.pitch + contourBump(config: config, noteOffset: offset)
            default:
                if offset.isMultiple(of: 2) {
                    updated.pitch = note.pitch - passingMotion(for: rhythm)
                } else {
                    updated.pitch = note.pitch + passingMotion(for: rhythm)
                }
                updated.durationBeats = max(0.2, note.durationBeats * (0.88 + config.variation * 0.18))
            }
            return updated
        }
    }

    private func title(for index: Int) -> String {
        switch index {
        case 0: return "Forward Path"
        case 1: return "Side Route"
        default: return "Blue Branch"
        }
    }

    private func motifShift(for rhythm: RhythmType, noteOffset: Int) -> Int {
        switch rhythm {
        case .pop:
            return noteOffset.isMultiple(of: 3) ? 2 : 0
        case .rock:
            return noteOffset == 0 ? 0 : -2
        case .jazz:
            return noteOffset.isMultiple(of: 2) ? 3 : 1
        case .reggae:
            return noteOffset.isMultiple(of: 2) ? 0 : 5
        }
    }

    private func syncopationOffset(for rhythm: RhythmType, noteOffset: Int) -> Double {
        switch rhythm {
        case .pop:
            return noteOffset.isMultiple(of: 2) ? 0.0 : 0.125
        case .rock:
            return noteOffset.isMultiple(of: 2) ? 0.0 : -0.125
        case .jazz:
            return noteOffset.isMultiple(of: 2) ? 0.08 : 0.18
        case .reggae:
            return 0.2
        }
    }

    private func contourBump(config: GenerationConfig, noteOffset: Int) -> Int {
        let amount = max(1, Int((config.complexity * 4).rounded()))
        return noteOffset.isMultiple(of: 2) ? amount : -amount
    }

    private func passingMotion(for rhythm: RhythmType) -> Int {
        switch rhythm {
        case .pop: 2
        case .rock: 1
        case .jazz: 2
        case .reggae: 5
        }
    }

    private func transformLabels(for index: Int, rhythm: RhythmType) -> [String] {
        switch (index, rhythm) {
        case (0, .pop): ["hook lift", "brighter peak"]
        case (0, .rock): ["lower edge", "tighter repeat"]
        case (0, .jazz): ["upper color", "longer shape"]
        case (0, .reggae): ["upbeat leap", "airier hold"]
        case (1, .pop): ["late accent", "small contour"]
        case (1, .rock): ["push-pull", "phrase drag"]
        case (1, .jazz): ["swing offset", "inside-out contour"]
        case (1, .reggae): ["offbeat lean", "skank spacing"]
        case (_, .pop): ["passing tone", "compact close"]
        case (_, .rock): ["grit tone", "driven cadence"]
        case (_, .jazz): ["passing tone", "turnaround feel"]
        case (_, .reggae): ["bubble step", "echo answer"]
        }
    }
}
