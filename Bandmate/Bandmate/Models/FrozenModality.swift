import Foundation

enum PitchClass: String, CaseIterable, Identifiable {
    case c = "C"
    case cSharp = "C#"
    case d = "D"
    case dSharp = "D#"
    case e = "E"
    case f = "F"
    case fSharp = "F#"
    case g = "G"
    case gSharp = "G#"
    case a = "A"
    case aSharp = "A#"
    case b = "B"

    var id: String { rawValue }

    var midi: Int {
        switch self {
        case .c: 48
        case .cSharp: 49
        case .d: 50
        case .dSharp: 51
        case .e: 52
        case .f: 53
        case .fSharp: 54
        case .g: 55
        case .gSharp: 56
        case .a: 57
        case .aSharp: 58
        case .b: 59
        }
    }
}

enum ModalityQuality: String, CaseIterable, Identifiable {
    case major7 = "Major 7"
    case dominant7 = "Dominant 7"
    case minor7 = "Minor 7"
    case major = "Major"
    case minor = "Minor"

    var id: String { rawValue }

    var intervals: [Int] {
        switch self {
        case .major7:
            [0, 4, 7, 11, 14, 9]
        case .dominant7:
            [0, 4, 7, 10, 14, 9]
        case .minor7:
            [0, 3, 7, 10, 14, 17]
        case .major:
            [0, 4, 7, 9, 14]
        case .minor:
            [0, 3, 7, 10, 14]
        }
    }
}

struct FrozenModality {
    let root: PitchClass
    let quality: ModalityQuality

    var displayName: String {
        "\(root.rawValue) \(quality.rawValue)"
    }

    func progressed(by step: ProgressionStep) -> FrozenModality {
        shifted(bySemitones: step.semitones, quality: step.qualityOverride ?? quality)
    }

    func shifted(bySemitones semitones: Int, quality: ModalityQuality? = nil) -> FrozenModality {
        FrozenModality(
            root: root.shifted(bySemitones: semitones),
            quality: quality ?? self.quality
        )
    }

    func bassMIDINote(forStep step: Int, style: AccompanimentStyle) -> Int {
        let palette = quality.intervals
        let interval: Int

        switch style {
        case .reggae:
            interval = [0, 8].contains(step) ? palette[0] : palette[min(2, palette.count - 1)]
        case .ambient:
            interval = palette[(step / 4) % palette.count]
        default:
            let pattern = [0, 2, 1, 3, 0, 4, 2, 5]
            interval = palette[pattern[(step / 2) % pattern.count] % palette.count]
        }

        return root.midi - 12 + interval
    }

    func chordMIDINotes(drop: Int, inversion: Int = 0, octaveShift: Int = 0) -> [Int] {
        let tones = chordToneIntervals.prefix(4).map { root.midi + 12 + $0 }
        var voicing = Array(tones)

        if drop == 2, voicing.count >= 2 {
            voicing[voicing.count - 2] -= 12
        } else if drop == 3, voicing.count >= 3 {
            voicing[voicing.count - 3] -= 12
        }

        if !voicing.isEmpty {
            let normalizedInversion = ((inversion % voicing.count) + voicing.count) % voicing.count
            for _ in 0..<normalizedInversion {
                let lifted = voicing.removeFirst() + 12
                voicing.append(lifted)
            }
        }

        if octaveShift != 0 {
            voicing = voicing.map { $0 + octaveShift * 12 }
        }

        return voicing.sorted()
    }

    func voiceLedChordMIDINotes(
        previous: [Int]?,
        preferredDrops: [Int],
        preferredOctaveShifts: [Int]
    ) -> [Int] {
        let drops = preferredDrops.isEmpty ? [2] : preferredDrops
        let octaveShifts = preferredOctaveShifts.isEmpty ? [0] : preferredOctaveShifts
        var candidates: [[Int]] = []

        for drop in drops {
            for octaveShift in octaveShifts {
                for inversion in 0..<4 {
                    candidates.append(
                        chordMIDINotes(drop: drop, inversion: inversion, octaveShift: octaveShift)
                    )
                }
            }
        }

        guard let previous, !previous.isEmpty else {
            return candidates.first ?? chordMIDINotes(drop: 2)
        }

        return candidates.min { lhs, rhs in
            voiceLeadingCost(lhs, relativeTo: previous) < voiceLeadingCost(rhs, relativeTo: previous)
        } ?? candidates.first ?? chordMIDINotes(drop: 2)
    }

    private var chordToneIntervals: [Int] {
        switch quality {
        case .major7:
            [0, 4, 7, 11]
        case .dominant7:
            [0, 4, 7, 10]
        case .minor7:
            [0, 3, 7, 10]
        case .major:
            [0, 4, 7, 9]
        case .minor:
            [0, 3, 7, 10]
        }
    }

    private func voiceLeadingCost(_ candidate: [Int], relativeTo previous: [Int]) -> Int {
        let count = min(candidate.count, previous.count)
        let movement = zip(candidate.prefix(count), previous.prefix(count)).reduce(0) { partial, pair in
            partial + abs(pair.0 - pair.1)
        }
        let centerPenalty = abs((candidate.reduce(0, +) / max(1, candidate.count)) - 64)
        return movement + centerPenalty
    }
}

private extension PitchClass {
    func shifted(bySemitones semitones: Int) -> PitchClass {
        let all = PitchClass.allCases
        let currentIndex = all.firstIndex(of: self) ?? 0
        let shiftedIndex = (currentIndex + semitones % all.count + all.count) % all.count
        return all[shiftedIndex]
    }
}
