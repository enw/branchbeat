import Foundation

enum AccompanimentEvent {
    case kick
    case snare
    case hat(open: Bool)
    case bass(frequency: Double, duration: Double)
    case keys(frequencies: [Double], duration: Double)
}

final class AccompanimentEngine {
    var style: AccompanimentStyle = .ambient
    var intensity: Double = 0.55
    var density: Double = 0.5
    var frozenModality: FrozenModality?
    var songStructure: SongStructure = .staticModal
    private var previousKeysMIDIs: [Int]?

    func events(forStep step: Int, barIndex: Int, metrics: LiveMetrics, bpm: Double) -> [AccompanimentEvent] {
        var events: [AccompanimentEvent] = []
        let isReggaeSkank = style == .reggae && [2, 6, 10, 14].contains(step)
        let activeModality = currentModality(metrics: metrics, barIndex: barIndex)
        let nextModality = currentModality(metrics: metrics, barIndex: barIndex + 1)

        if let hatEvent = hatEvent(step: step) {
            events.append(hatEvent)
        }

        if step == 0 || (style == .rock && step == 8) || (style == .funk && [0, 6, 10].contains(step)) || (style == .reggae && [0, 9].contains(step)) || (style == .pop && [0, 8].contains(step)) {
            events.append(.kick)
        }

        if [4, 12].contains(step) || (style == .jazz && step == 10) || isReggaeSkank || (style == .pop && [4, 12].contains(step)) {
            events.append(.snare)
        }

        let bassGate = max(0.25, metrics.confidence)
        let densityTrigger = style == .reggae ? max(2, Int((1 - density) * 8) + 1) : Int((1 - density) * 6) + 1
        let shouldForceApproach = shouldPlayBassApproach(step: step, currentModality: activeModality, nextModality: nextModality)
        if bassGate > 0.3, (step % densityTrigger == 0 || shouldForceApproach), let frequency = bassFrequency(metrics: metrics, step: step, activeModality: activeModality, nextModality: nextModality) {
            let noteLength = 60.0 / max(60, bpm) * noteDurationFactor(for: step)
            events.append(.bass(frequency: frequency, duration: noteLength))
        }

        if let frequencies = keysFrequencies(metrics: metrics, step: step, activeModality: activeModality), shouldPlayKeys(step: step) {
            let duration = 60.0 / max(60, bpm) * keysDurationFactor(for: step)
            events.append(.keys(frequencies: frequencies, duration: duration))
        }

        return events
    }

    private func drumPattern(step: Int) -> Bool {
        switch style {
        case .ambient:
            return step.isMultiple(of: 4)
        case .rock:
            return step.isMultiple(of: 2)
        case .funk:
            return ![3, 7, 11, 15].contains(step)
        case .jazz:
            return [0, 3, 6, 8, 11, 14].contains(step)
        case .reggae:
            return [2, 6, 10, 14].contains(step)
        case .pop:
            return step.isMultiple(of: 2)
        }
    }

    private func hatEvent(step: Int) -> AccompanimentEvent? {
        guard drumPattern(step: step) else { return nil }
        if style == .jazz {
            let openSteps = [6, 14]
            return .hat(open: openSteps.contains(step))
        }
        return .hat(open: false)
    }

    private func bassFrequency(metrics: LiveMetrics, step: Int, activeModality: FrozenModality?, nextModality: FrozenModality?) -> Double? {
        let bassMidi: Int
        if let activeModality {
            bassMidi = bassMIDINote(
                forStep: step,
                activeModality: activeModality,
                nextModality: nextModality
            )
        } else {
            let midi = metrics.midiNote ?? noteFromTonalCenter(metrics.tonalCenter)
            guard let midi else { return nil }
            let offset: Int
            if style == .reggae {
                offset = [0, 8].contains(step) ? 0 : 7
            } else if style == .pop {
                offset = [0, 4, 8, 12].contains(step) ? 0 : 7
            } else {
                offset = style.bassRootBias
            }
            bassMidi = midi - 24 + offset
        }
        return 440 * pow(2, Double(bassMidi - 69) / 12)
    }

    private func noteDurationFactor(for step: Int) -> Double {
        switch style {
        case .ambient:
            return 0.8
        case .reggae:
            return [0, 8].contains(step) ? 0.75 : 0.3
        case .pop:
            return [0, 8].contains(step) ? 0.6 : 0.35
        case .jazz:
            return step >= 14 ? 0.28 : 0.4
        default:
            return 0.45 + intensity * 0.35
        }
    }

    private func shouldPlayKeys(step: Int) -> Bool {
        switch style {
        case .ambient:
            return [0, 8].contains(step)
        case .jazz:
            return [2, 6, 11, 14].contains(step)
        case .funk:
            return [3, 7, 11, 15].contains(step)
        case .reggae:
            return [2, 6, 10, 14].contains(step)
        case .rock:
            return [0, 4, 8, 12].contains(step)
        case .pop:
            return [0, 4, 8, 12].contains(step)
        }
    }

    private func keysDurationFactor(for step: Int) -> Double {
        switch style {
        case .ambient:
            1.6
        case .jazz:
            [2, 11].contains(step) ? 0.55 : 0.4
        case .funk:
            0.22
        case .reggae:
            0.28
        case .rock:
            0.9
        case .pop:
            0.75
        }
    }

    private func keysFrequencies(metrics: LiveMetrics, step: Int, activeModality: FrozenModality?) -> [Double]? {
        let chordMIDIs: [Int]
        if let activeModality {
            chordMIDIs = styledChordMIDIs(modality: activeModality, step: step)
        } else if let rootMidi = noteFromTonalCenter(metrics.tonalCenter) {
            let isMinor = metrics.tonalCenter.lowercased().contains("minor")
            let quality: ModalityQuality = isMinor ? .minor7 : .major7
            let root = PitchClass.allCases.first(where: { $0.midi == rootMidi })
            guard let root else { return nil }
            chordMIDIs = styledChordMIDIs(modality: FrozenModality(root: root, quality: quality), step: step)
        } else {
            return nil
        }

        previousKeysMIDIs = chordMIDIs
        return chordMIDIs.map { 440 * pow(2, Double($0 - 69) / 12) }
    }

    func currentModality(metrics: LiveMetrics, barIndex: Int) -> FrozenModality? {
        if let frozenModality {
            return songStructure.modality(base: frozenModality, barIndex: barIndex)
        }

        guard let rootMidi = noteFromTonalCenter(metrics.tonalCenter) else { return nil }
        let isMinor = metrics.tonalCenter.lowercased().contains("minor")
        let quality: ModalityQuality = isMinor ? .minor7 : .major7
        guard let root = PitchClass.allCases.first(where: { $0.midi == rootMidi }) else { return nil }
        return FrozenModality(root: root, quality: quality)
    }

    func progressionStep(barIndex: Int) -> ProgressionStep {
        songStructure.progressionStep(barIndex: barIndex)
    }

    private func bassMIDINote(forStep step: Int, activeModality: FrozenModality, nextModality: FrozenModality?) -> Int {
        if shouldPlayBassApproach(step: step, currentModality: activeModality, nextModality: nextModality),
           let nextModality {
            let target = nextModality.root.midi - 12
            let currentRoot = activeModality.root.midi - 12
            if target >= currentRoot {
                return target - 1
            }
            return target + 1
        }

        return activeModality.bassMIDINote(forStep: step, style: style)
    }

    private func shouldPlayBassApproach(step: Int, currentModality: FrozenModality?, nextModality: FrozenModality?) -> Bool {
        guard step == 14, let currentModality, let nextModality else { return false }
        return currentModality.displayName != nextModality.displayName
    }

    private func styledChordMIDIs(modality: FrozenModality, step: Int) -> [Int] {
        switch style {
        case .ambient:
            return modality.voiceLedChordMIDINotes(
                previous: previousKeysMIDIs,
                preferredDrops: [2],
                preferredOctaveShifts: [0]
            )
        case .rock:
            return modality.voiceLedChordMIDINotes(
                previous: previousKeysMIDIs,
                preferredDrops: step.isMultiple(of: 8) ? [2, 3] : [3, 2],
                preferredOctaveShifts: [-1, 0]
            )
        case .funk:
            return modality.voiceLedChordMIDINotes(
                previous: previousKeysMIDIs,
                preferredDrops: [2],
                preferredOctaveShifts: [-1, 0]
            )
        case .jazz:
            let drops = [2, 11].contains(step) ? [2, 3] : [3, 2]
            return modality.voiceLedChordMIDINotes(
                previous: previousKeysMIDIs,
                preferredDrops: drops,
                preferredOctaveShifts: [0, -1, 1]
            )
        case .reggae:
            return modality.voiceLedChordMIDINotes(
                previous: previousKeysMIDIs,
                preferredDrops: [2],
                preferredOctaveShifts: [-1, 0]
            )
        case .pop:
            let drops = [0, 8].contains(step) ? [2, 3] : [3, 2]
            return modality.voiceLedChordMIDINotes(
                previous: previousKeysMIDIs,
                preferredDrops: drops,
                preferredOctaveShifts: [-1, 0]
            )
        }
    }

    func resetVoicingState() {
        previousKeysMIDIs = nil
    }

    private func noteFromTonalCenter(_ tonalCenter: String) -> Int? {
        let map: [String: Int] = [
            "C": 48, "C#": 49, "D": 50, "D#": 51, "E": 52, "F": 53,
            "F#": 54, "G": 55, "G#": 56, "A": 57, "A#": 58, "B": 59
        ]
        let root = tonalCenter.split(separator: " ").first.map(String.init)
        return root.flatMap { map[$0] }
    }
}
