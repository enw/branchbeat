import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var session: JamSessionViewModel

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.08, green: 0.11, blue: 0.18), Color(red: 0.18, green: 0.09, blue: 0.12)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header
                        controlsCard
                        metricsCard
                        calibrationCard
                        transportCard
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Bandmate")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                NavigationLink("Debug") {
                    DebugView()
                        .environmentObject(session)
                }
                .tint(.white.opacity(0.9))
            }
            .alert("Microphone Access Needed", isPresented: $session.showPermissionAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Enable microphone access in Settings to use live vocal input.")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Voice-first adaptive backing band")
                .font(.title.bold())
                .foregroundStyle(.white)
            Text("Sing into the mic. Bandmate estimates pitch, energy, and pulse, then drives drums, bass, and keys in real time.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var controlsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Session")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Button(session.isRunning ? "Stop Jam" : "Start Jam") {
                    session.toggleSession()
                }
                .buttonStyle(.borderedProminent)
                .tint(session.isRunning ? .red : .green)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(AccompanimentStyle.allCases) { style in
                        Button(style.displayName) {
                            session.selectedStyle = style
                            session.updateStyle(style)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(style == session.selectedStyle ? .green.opacity(0.85) : .white.opacity(0.08), in: Capsule())
                        .foregroundStyle(.white)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                sliderRow(title: "Intensity", value: $session.intensity)
                sliderRow(title: "Density", value: $session.density)
                Toggle("Swing Feel", isOn: $session.swingEnabled)
                    .tint(.green)
                    .foregroundStyle(.white)
            }

            Divider()
                .overlay(.white.opacity(0.15))

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Harmony")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Toggle("Freeze", isOn: $session.modalityFrozen)
                        .labelsHidden()
                        .tint(.green)
                }

                if session.modalityFrozen {
                    HStack(spacing: 12) {
                        Picker("Root", selection: $session.frozenRoot) {
                            ForEach(PitchClass.allCases) { root in
                                Text(root.rawValue).tag(root)
                            }
                        }
                        .pickerStyle(.menu)

                        Picker("Quality", selection: $session.frozenQuality) {
                            ForEach(ModalityQuality.allCases) { quality in
                                Text(quality.rawValue).tag(quality)
                            }
                        }
                        .pickerStyle(.menu)
                    }

                    Picker("Structure", selection: $session.songStructure) {
                        ForEach(SongStructure.allCases) { structure in
                            Text(structure.displayName).tag(structure)
                        }
                    }
                    .pickerStyle(.menu)

                    Text(session.freezeDescription)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.72))
                } else {
                    Text(session.freezeDescription)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.72))
                }
            }

            Divider()
                .overlay(.white.opacity(0.15))

            VStack(alignment: .leading, spacing: 12) {
                Text("Levels")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                muteRow
                sliderRow(title: "Kick", value: $session.kickLevel)
                sliderRow(title: "Snare", value: $session.snareLevel)
                sliderRow(title: "Hat", value: $session.hatLevel)
                sliderRow(title: "Bass", value: $session.bassLevel)
                sliderRow(title: "Keys", value: $session.keysLevel)
            }
        }
        .padding(20)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var metricsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Live Analysis")
                .font(.headline)
                .foregroundStyle(.white)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                metricTile(title: "Pitch", value: session.pitchDisplay, accent: .orange)
                metricTile(title: "Tonal Center", value: session.tonalCenterDisplay, accent: .yellow)
                metricTile(title: "Energy", value: String(format: "%.2f", session.metrics.energy), accent: .pink)
                metricTile(title: "Confidence", value: String(format: "%.0f%%", session.metrics.confidence * 100), accent: .mint)
                metricTile(title: "Tempo", value: String(format: "%.0f BPM", session.metrics.bpm), accent: .cyan)
                metricTile(title: "Feel", value: session.metrics.activeRhythmFeel, accent: .teal)
                metricTile(title: "Onset", value: session.metrics.lastOnsetAgeDisplay, accent: .purple)
                metricTile(title: "Mode", value: session.metrics.activeModality, accent: .green)
                metricTile(title: "Structure", value: session.metrics.activeStructure, accent: .blue)
            }
        }
        .padding(20)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var transportCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Transport")
                .font(.headline)
                .foregroundStyle(.white)

            HStack(spacing: 8) {
                ForEach(0..<16, id: \.self) { step in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(step == session.currentStep ? .green : .white.opacity(step % 4 == 0 ? 0.35 : 0.15))
                        .frame(height: step % 4 == 0 ? 28 : 18)
                }
            }

            progressionCard

            Text(session.transportDescription)
                .font(.footnote.monospaced())
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(20)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var progressionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Progression")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            HStack {
                progressionPill(title: "Loop", value: session.metrics.activeStructure)
                progressionPill(title: "Step", value: session.metrics.progressionPosition)
            }

            HStack {
                progressionPill(title: "Degree", value: session.metrics.progressionStepLabel)
                progressionPill(title: "Chord", value: session.metrics.progressionChordLabel)
            }
        }
    }

    private func progressionPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.62))
            Text(value)
                .font(.body.monospaced().weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var calibrationCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Calibration")
                .font(.headline)
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 12) {
                sliderRow(
                    title: "Onset Floor",
                    value: $session.onsetFloor,
                    range: 0.005...0.05,
                    valueFormatter: { String(format: "%.3f", $0) }
                )
                sliderRow(
                    title: "Sensitivity",
                    value: $session.onsetSensitivity,
                    range: 1.0...2.0,
                    valueFormatter: { String(format: "%.2fx", $0) }
                )
            }

            Divider()
                .overlay(.white.opacity(0.15))

            VStack(alignment: .leading, spacing: 8) {
                Text("Input Route")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.65))
                Text(session.inputRouteDisplay)
                    .font(.body.monospaced())
                    .foregroundStyle(.white)
                Text("Live threshold \(String(format: "%.3f", session.metrics.onsetThreshold))")
                    .font(.footnote.monospaced())
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .padding(20)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func metricTile(title: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.65))
            Text(value)
                .font(.title3.monospacedDigit().bold())
                .foregroundStyle(.white)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(accent.opacity(0.35), lineWidth: 1)
        )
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

    private func sliderRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double> = 0...1,
        valueFormatter: @escaping (Double) -> String = { String(format: "%.0f%%", $0 * 100) }
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .foregroundStyle(.white)
                Spacer()
                Text(valueFormatter(value.wrappedValue))
                    .foregroundStyle(.white.opacity(0.7))
                    .font(.caption.monospacedDigit())
            }
            Slider(value: value, in: range)
                .tint(.green)
        }
    }
}
