import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var session: JamSessionViewModel
    @State private var draftName = ""

    private let melodyKeys = [60, 62, 64, 65, 67, 69, 71, 72]

    var body: some View {
        NavigationStack {
            ZStack {
                BranchbeatTheme.background
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        headerCard

                        switch session.screen {
                        case .rhythm:
                            rhythmSelectionCard
                        case .capture:
                            captureCard
                        case .decision:
                            decisionCard
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Branchbeat")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("New") {
                        session.resetSession()
                        draftName = session.sessionName
                    }
                    .tint(.white)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink("Debug") {
                        DebugView()
                    }
                    .tint(.white)
                }
            }
            .sheet(isPresented: binding(for: \.isShowingAdvancedControls)) {
                AdvancedControlsView()
                    .presentationDetents([.medium])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(28)
            }
            .onAppear {
                if draftName.isEmpty {
                    draftName = session.sessionName
                }
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                BranchMark()
                    .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Branch to decide.")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Melody-first idea generation with three fast paths forward.")
                        .foregroundStyle(.white.opacity(0.75))
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Session")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.62))

                TextField("Session name", text: $draftName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.08), in: .rect(cornerRadius: 16))
                    .foregroundStyle(.white)
                    .onSubmit {
                        session.renameSession(draftName)
                    }
                    .onChange(of: draftName) {
                        session.renameSession(draftName)
                    }
            }

            HStack(spacing: 12) {
                statusPill(title: "Rhythm", value: session.selectedRhythm?.title ?? "Unset")
                statusPill(title: "Playback", value: session.activePlaybackTitle)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BranchbeatTheme.cardFill, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(alignment: .topTrailing) {
            Circle()
                .fill(BranchbeatTheme.accent.opacity(0.14))
                .frame(width: 120, height: 120)
                .offset(x: 32, y: -40)
        }
    }

    private var rhythmSelectionCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Choose Rhythm", subtitle: session.rhythmSubtitle)

            ForEach(RhythmType.allCases) { rhythm in
                Button {
                    session.selectRhythm(rhythm)
                } label: {
                    HStack(spacing: 14) {
                        rhythmBadge(for: rhythm)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(rhythm.title)
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text(rhythm.tagline)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.72))
                        }

                        Spacer()

                        Text("\(Int(rhythm.defaultTempo)) BPM")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.62))
                    }
                    .padding(16)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Select \(rhythm.title) as the session groove")
                .contextMenu {
                    Button("Preview \(rhythm.title)") {
                        session.previewRhythm(rhythm)
                    }
                }
            }

            Button("Preview Selected Mood") {
                if let selected = session.selectedRhythm {
                    session.previewRhythm(selected)
                } else {
                    session.previewRhythm(.pop)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(BranchbeatTheme.accent)
        }
        .padding(20)
        .background(BranchbeatTheme.cardFill, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var captureCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            sectionTitle("Capture Melody", subtitle: "Tap notes into an always-looping one-bar phrase.")

            ideaSummaryCard(title: "Current", summary: session.currentIdeaSummary)

            gridTimeline

            VStack(alignment: .leading, spacing: 12) {
                Text("Keyboard")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(melodyKeys, id: \.self) { key in
                        Button(NoteLabelView.label(for: key)) {
                            session.capture(pitch: key)
                        }
                        .buttonStyle(KeyButtonStyle())
                    }
                }
            }

            HStack {
                Button(session.isLoopPlaying ? "Stop Loop" : "Play Draft") {
                    if session.isLoopPlaying {
                        session.stopPlayback()
                    } else {
                        session.auditionDraft()
                    }
                }
                .buttonStyle(.bordered)
                .tint(.white)

                Button("Clear") {
                    session.clearDraft()
                }
                .buttonStyle(.bordered)
                .tint(.white.opacity(0.8))

                Spacer()

                Button("Advanced") {
                    session.isShowingAdvancedControls = true
                }
                .buttonStyle(.bordered)
                .tint(BranchbeatTheme.accent)
            }

            Button("Generate 3 Paths") {
                session.generateVariations()
            }
            .buttonStyle(.borderedProminent)
            .tint(BranchbeatTheme.accent)
            .disabled(!session.canGenerateVariations)
        }
        .padding(20)
        .background(BranchbeatTheme.cardFill, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var decisionCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            sectionTitle("Decide", subtitle: "Audition a branch, keep one, or drop it and continue.")

            ideaSummaryCard(title: "Source", summary: session.currentIdeaSummary)

            ForEach(session.candidates) { candidate in
                candidateCard(candidate)
            }

            Button("Back to Capture") {
                session.reopenCapture()
            }
            .buttonStyle(.bordered)
            .tint(.white)
        }
        .padding(20)
        .background(BranchbeatTheme.cardFill, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var gridTimeline: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Loop")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)

            HStack(spacing: 8) {
                ForEach(Array(session.draftNotesDisplay.enumerated()), id: \.offset) { item in
                    let isActiveSlot = item.offset == session.captureStepIndex
                    VStack(spacing: 8) {
                        Text(item.element)
                            .font(.system(.caption, design: .rounded, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                isActiveSlot
                                    ? BranchbeatTheme.accent.opacity(0.85)
                                    : Color.white.opacity(item.element == "·" ? 0.06 : 0.12),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                            )

                        Rectangle()
                            .fill(item.offset.isMultiple(of: 2) ? Color.white.opacity(0.28) : Color.white.opacity(0.12))
                            .frame(height: item.offset.isMultiple(of: 2) ? 20 : 12)
                            .clipShape(.rect(cornerRadius: 6))
                    }
                }
            }
        }
    }

    private func candidateCard(_ candidate: VariationCandidate) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                BranchMark()
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(candidate.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(candidate.summary)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(2)
                }
                Spacer()
            }

            HStack(spacing: 8) {
                ForEach(candidate.transforms, id: \.self) { transform in
                    Text(transform)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.08), in: Capsule())
                }
            }

            HStack {
                Button("Audition") {
                    session.audition(candidate)
                }
                .buttonStyle(.bordered)
                .tint(.white)

                Spacer()

                Button("Discard") {
                    session.discard(candidate)
                }
                .buttonStyle(.bordered)
                .tint(.white)

                Button("Keep") {
                    session.keep(candidate)
                }
                .buttonStyle(.borderedProminent)
                .tint(BranchbeatTheme.accent)
            }
        }
        .padding(18)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(subtitle)
                .foregroundStyle(.white.opacity(0.72))
        }
    }

    private func ideaSummaryCard(title: String, summary: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.62))
            Text(summary)
                .font(.body.monospaced())
                .foregroundStyle(.white)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func statusPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.62))
            Text(value)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.06), in: Capsule())
    }

    private func rhythmBadge(for rhythm: RhythmType) -> some View {
        Circle()
            .fill(badgeGradient(for: rhythm))
            .frame(width: 44, height: 44)
            .overlay {
                Text(String(rhythm.title.prefix(1)))
                    .font(.headline.bold())
                    .foregroundStyle(.white)
            }
    }

    private func badgeGradient(for rhythm: RhythmType) -> LinearGradient {
        let colors: [Color]
        switch rhythm {
        case .pop:
            colors = [Color(red: 0.27, green: 0.55, blue: 1.0), Color(red: 0.15, green: 0.83, blue: 0.72)]
        case .rock:
            colors = [Color(red: 1.0, green: 0.43, blue: 0.28), Color(red: 0.82, green: 0.22, blue: 0.23)]
        case .jazz:
            colors = [Color(red: 0.82, green: 0.61, blue: 0.18), Color(red: 0.36, green: 0.72, blue: 0.82)]
        case .reggae:
            colors = [Color(red: 0.30, green: 0.72, blue: 0.35), Color(red: 0.91, green: 0.79, blue: 0.22)]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private func binding<Value>(for keyPath: ReferenceWritableKeyPath<JamSessionViewModel, Value>) -> Binding<Value> {
        Binding(
            get: { session[keyPath: keyPath] },
            set: { session[keyPath: keyPath] = $0 }
        )
    }
}

private enum BranchbeatTheme {
    static let accent = Color(red: 0.231, green: 0.510, blue: 0.965)
    static let cardFill = Color.white.opacity(0.08)
    static let background = LinearGradient(
        colors: [
            Color(red: 0.03, green: 0.04, blue: 0.07),
            Color(red: 0.08, green: 0.10, blue: 0.16),
            Color(red: 0.04, green: 0.05, blue: 0.10)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

private struct KeyButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(action: configuration.trigger) {
            configuration.label
                .font(.headline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(BranchbeatTheme.accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                }
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }
}

private struct NoteLabelView {
    static func label(for midi: Int) -> String {
        let notes = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        return notes[midi % 12]
    }
}

private struct BranchMark: View {
    var body: some View {
        Canvas { context, size in
            let root = CGPoint(x: size.width * 0.25, y: size.height * 0.2)
            let fork = CGPoint(x: size.width * 0.45, y: size.height * 0.5)
            let top = CGPoint(x: size.width * 0.72, y: size.height * 0.28)
            let bottom = CGPoint(x: size.width * 0.72, y: size.height * 0.72)
            let forward = CGPoint(x: size.width * 0.92, y: size.height * 0.72)

            var inactivePath = Path()
            inactivePath.move(to: root)
            inactivePath.addLine(to: fork)
            inactivePath.addLine(to: top)

            var activePath = Path()
            activePath.move(to: root)
            activePath.addLine(to: fork)
            activePath.addLine(to: bottom)
            activePath.addLine(to: forward)

            context.stroke(inactivePath, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            context.stroke(activePath, with: .color(BranchbeatTheme.accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

            let nodes: [(CGPoint, Color)] = [
                (root, .white),
                (top, .white.opacity(0.45)),
                (bottom, BranchbeatTheme.accent),
                (forward, BranchbeatTheme.accent)
            ]

            for (point, color) in nodes {
                let rect = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                context.fill(Path(ellipseIn: rect), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct AdvancedControlsView: View {
    @EnvironmentObject private var session: JamSessionViewModel

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                slider("Complexity", value: binding(for: \.complexity))
                slider("Dynamics", value: binding(for: \.dynamics))
                slider("Density", value: binding(for: \.density))
                slider("Variation", value: binding(for: \.variation))
                Spacer()
            }
            .padding(20)
            .navigationTitle("Advanced")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        session.isShowingAdvancedControls = false
                    }
                }
            }
            .background(BranchbeatTheme.background.ignoresSafeArea())
        }
    }

    private func slider(_ title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .foregroundStyle(.white)
                Spacer()
                Text("\(Int((value.wrappedValue * 100).rounded()))")
                    .foregroundStyle(.white.opacity(0.72))
                    .font(.caption.monospacedDigit())
            }
            Slider(value: value, in: 0...1)
                .tint(BranchbeatTheme.accent)
        }
        .padding(16)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func binding(for keyPath: WritableKeyPath<GenerationConfig, Double>) -> Binding<Double> {
        Binding(
            get: { session.config[keyPath: keyPath] },
            set: {
                var updated = session.config
                updated[keyPath: keyPath] = $0
                session.config = updated
            }
        )
    }
}
