import SwiftUI

struct DebugView: View {
    @EnvironmentObject private var session: JamSessionViewModel

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.03, green: 0.05, blue: 0.09), Color(red: 0.10, green: 0.08, blue: 0.14)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    section("Session") {
                        debugRow("Name", session.sessionName)
                        debugRow("Screen", String(describing: session.screen))
                        debugRow("Rhythm", session.selectedRhythm?.title ?? "Unset")
                        debugRow("Playback", session.activePlaybackTitle)
                    }

                    section("Draft") {
                        debugRow("Notes", "\(session.draftClip.notes.count)")
                        debugRow("Step Index", "\(session.captureStepIndex)")
                        debugRow("BPM", String(format: "%.0f", session.draftClip.bpm))
                    }

                    section("Current Idea") {
                        debugRow("Summary", session.currentIdeaSummary)
                        debugRow("Candidates", "\(session.candidates.count)")
                    }

                    section("Config") {
                        debugRow("Complexity", percent(session.config.complexity))
                        debugRow("Dynamics", percent(session.config.dynamics))
                        debugRow("Density", percent(session.config.density))
                        debugRow("Variation", percent(session.config.variation))
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Debug")
        .toolbarTitleDisplayMode(.inline)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func debugRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .foregroundStyle(.white.opacity(0.62))
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(.white)
                .font(.body.monospaced())
        }
    }

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}
