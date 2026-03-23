import SwiftUI

struct DebugView: View {
    @EnvironmentObject private var session: JamSessionViewModel

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.08, blue: 0.14), Color(red: 0.13, green: 0.14, blue: 0.09)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    section("Signal") {
                        debugRow("Input route", session.inputRouteDisplay)
                        debugRow("Sample rate", String(format: "%.0f Hz", session.metrics.sampleRate))
                        debugRow("I/O buffer", String(format: "%.2f ms", session.metrics.ioBufferDuration * 1000))
                        debugRow("Energy", String(format: "%.4f", session.metrics.energy))
                        debugRow("Threshold", String(format: "%.4f", session.metrics.onsetThreshold))
                        debugRow("Onsets kept", "\(session.metrics.onsetCount)")
                    }

                    section("Pitch") {
                        debugRow("Pitch", session.pitchDisplay)
                        debugRow("Tonal center", session.tonalCenterDisplay)
                        debugRow("Active mode", session.metrics.activeModality)
                        debugRow("Structure", session.metrics.activeStructure)
                        debugRow("Feel", session.metrics.activeRhythmFeel)
                        debugRow("Degree", session.metrics.progressionStepLabel)
                        debugRow("Chord", session.metrics.progressionChordLabel)
                        debugRow("Position", session.metrics.progressionPosition)
                        debugRow("Confidence", String(format: "%.2f", session.metrics.confidence))
                        debugRow("Tempo", String(format: "%.1f BPM", session.metrics.bpm))
                    }

                    section("Harmony") {
                        VStack(alignment: .leading, spacing: 12) {
                            Toggle("Freeze modality", isOn: $session.modalityFrozen)
                                .tint(.green)
                            if session.modalityFrozen {
                                Picker("Root", selection: $session.frozenRoot) {
                                    ForEach(PitchClass.allCases) { root in
                                        Text(root.rawValue).tag(root)
                                    }
                                }
                                .pickerStyle(.segmented)

                                Picker("Quality", selection: $session.frozenQuality) {
                                    ForEach(ModalityQuality.allCases) { quality in
                                        Text(quality.rawValue).tag(quality)
                                    }
                                }
                                .pickerStyle(.menu)

                                Picker("Structure", selection: $session.songStructure) {
                                    ForEach(SongStructure.allCases) { structure in
                                        Text(structure.displayName).tag(structure)
                                    }
                                }
                                .pickerStyle(.menu)

                                Text(session.freezeDescription)
                                    .font(.footnote)
                                    .foregroundStyle(.white.opacity(0.76))
                            }
                        }
                    }

                    section("Calibration") {
                        VStack(alignment: .leading, spacing: 12) {
                            Toggle("Swing feel", isOn: $session.swingEnabled)
                                .tint(.green)
                            slider("Onset floor", value: $session.onsetFloor, range: 0.005...0.05)
                            slider("Sensitivity", value: $session.onsetSensitivity, range: 1.0...2.0)
                            Button("Reset Calibration") {
                                session.resetCalibration()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.orange)
                        }
                    }

                    section("Levels") {
                        VStack(alignment: .leading, spacing: 12) {
                            muteRow
                            slider("Kick", value: $session.kickLevel, range: 0...1)
                            slider("Snare", value: $session.snareLevel, range: 0...1)
                            slider("Hat", value: $session.hatLevel, range: 0...1)
                            slider("Bass", value: $session.bassLevel, range: 0...1)
                            slider("Keys", value: $session.keysLevel, range: 0...1)
                            Button("Reset Levels") {
                                session.resetLevels()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.blue)
                        }
                    }

                    section("Notes") {
                        Text("Use this screen on a physical iPhone. Start with short, separated sung notes. Raise onset floor if breath noise triggers the band; lower it if clear syllables are ignored.")
                            .foregroundStyle(.white.opacity(0.78))
                            .font(.subheadline)
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Debug")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            content()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func debugRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.white.opacity(0.68))
            Spacer()
            Text(value)
                .foregroundStyle(.white)
                .font(.body.monospaced())
        }
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .foregroundStyle(.white)
                Spacer()
                Text(labelValue(for: title, value: value.wrappedValue))
                    .foregroundStyle(.white.opacity(0.75))
                    .font(.caption.monospacedDigit())
            }
            Slider(value: value, in: range)
                .tint(.green)
        }
    }

    private var muteRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(MixInstrument.allCases) { instrument in
                    Button(session.isMuted(instrument) ? "\(instrument.title) Off" : "\(instrument.title) On") {
                        session.toggleMute(for: instrument)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(session.isMuted(instrument) ? .red.opacity(0.28) : .white.opacity(0.08), in: Capsule())
                    .foregroundStyle(.white)
                }
            }
        }
    }

    private func labelValue(for title: String, value: Double) -> String {
        switch title {
        case "Sensitivity":
            return String(format: "%.2fx", value)
        case "Kick", "Snare", "Hat", "Bass", "Keys":
            return String(format: "%.0f%%", value * 100)
        default:
            return String(format: "%.3f", value)
        }
    }
}
