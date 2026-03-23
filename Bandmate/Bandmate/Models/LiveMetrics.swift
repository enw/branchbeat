import Foundation

struct LiveMetrics {
    var pitchHz: Double = 0
    var midiNote: Int?
    var noteName: String?
    var tonalCenter: String = "--"
    var energy: Double = 0
    var bpm: Double = 96
    var confidence: Double = 0
    var lastOnsetAge: TimeInterval = 0
    var onsetThreshold: Double = 0.04
    var inputRoute: String = "--"
    var sampleRate: Double = 44_100
    var ioBufferDuration: Double = 0.0116
    var onsetCount: Int = 0
    var activeModality: String = "Adaptive"
    var activeStructure: String = "Adaptive"
    var activeRhythmFeel: String = "Straight"
    var progressionStepLabel: String = "--"
    var progressionChordLabel: String = "--"
    var progressionPosition: String = "--"

    var lastOnsetAgeDisplay: String {
        guard lastOnsetAge > 0 else { return "--" }
        return String(format: "%.2fs ago", lastOnsetAge)
    }
}
