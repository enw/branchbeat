import Foundation

enum SongStructure: String, CaseIterable, Identifiable {
    case staticModal = "Static"
    case iiVIMajor = "ii-V-I"
    case dominantBlues = "I7-IV7-V7-I"
    case popAxis = "I-V-vi-IV"
    case dooWop = "I-vi-IV-V"
    case turnaround = "ii-V-I-vi"

    var id: String { rawValue }

    var displayName: String { rawValue }

    var description: String {
        switch self {
        case .staticModal:
            "Hold one frozen modality and let the band color inside it."
        case .iiVIMajor:
            "Classic major-key setup for standards and turnaround practice."
        case .dominantBlues:
            "Compact dominant-cycle loop for bluesy accompaniment."
        case .popAxis:
            "A common pop loop that supports melody writing quickly."
        case .dooWop:
            "A songwriter-friendly cycle with a strong tonal center."
        case .turnaround:
            "A short jazz turnaround that keeps motion under a held tonic."
        }
    }

    func modality(base: FrozenModality, barIndex: Int) -> FrozenModality {
        let step = pattern[(max(0, barIndex)) % pattern.count]
        return base.progressed(by: step)
    }

    func progressionStep(barIndex: Int) -> ProgressionStep {
        pattern[(max(0, barIndex)) % pattern.count]
    }

    var stepCount: Int {
        pattern.count
    }

    private var pattern: [ProgressionStep] {
        switch self {
        case .staticModal:
            return [.degree(0, quality: nil, numeral: "I")]
        case .iiVIMajor:
            return [
                .degree(2, quality: .minor7, numeral: "ii"),
                .degree(7, quality: .dominant7, numeral: "V7"),
                .degree(0, quality: .major7, numeral: "I"),
                .degree(0, quality: .major7, numeral: "I")
            ]
        case .dominantBlues:
            return [
                .degree(0, quality: .dominant7, numeral: "I7"),
                .degree(5, quality: .dominant7, numeral: "IV7"),
                .degree(7, quality: .dominant7, numeral: "V7"),
                .degree(0, quality: .dominant7, numeral: "I7")
            ]
        case .popAxis:
            return [
                .degree(0, quality: .major, numeral: "I"),
                .degree(7, quality: .major, numeral: "V"),
                .degree(9, quality: .minor7, numeral: "vi"),
                .degree(5, quality: .major, numeral: "IV")
            ]
        case .dooWop:
            return [
                .degree(0, quality: .major, numeral: "I"),
                .degree(9, quality: .minor7, numeral: "vi"),
                .degree(5, quality: .major, numeral: "IV"),
                .degree(7, quality: .dominant7, numeral: "V7")
            ]
        case .turnaround:
            return [
                .degree(2, quality: .minor7, numeral: "ii"),
                .degree(7, quality: .dominant7, numeral: "V7"),
                .degree(0, quality: .major7, numeral: "I"),
                .degree(9, quality: .minor7, numeral: "vi")
            ]
        }
    }
}

struct ProgressionStep {
    let semitones: Int
    let qualityOverride: ModalityQuality?
    let numeral: String

    static func degree(_ semitones: Int, quality: ModalityQuality?, numeral: String) -> ProgressionStep {
        ProgressionStep(semitones: semitones, qualityOverride: quality, numeral: numeral)
    }

    var chordLabel: String {
        "\(numeral) \(qualityOverride?.rawValue ?? "")".trimmingCharacters(in: .whitespaces)
    }
}
