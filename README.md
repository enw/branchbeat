# Branchbeat

**A decision engine for music creation.**

Branchbeat is not a DAW. It is not a social network. It is a fast, focused tool for making musical decisions — rhythm, melody, variation — in a tight loop that prioritizes momentum over infinite editing.

Capture an idea, generate three deterministic variations, decide, commit, and repeat. Every choice branches into possibility without drowning you in options.

---

## Why Branchbeat

Most music software gives you a blank canvas and infinite undo. That freedom is powerful — and paralyzing. Branchbeat is the opposite: a constrained instrument designed to push you _through_ decisions, not around them.

- **Fast loop:** Rhythm → Capture → 3 Variations → Decide → Commit → Repeat
- **No option paralysis:** Exactly 3 candidates, every time
- **Branching, not linear:** Every keep creates a new node in your idea tree
- **Zero external dependencies:** Built entirely with SwiftUI + AVFoundation

---

## Features

| Screen | What it does |
|---|---|
| **🎵 Rhythm** | Choose a foundation: Pop, Rock, Jazz, or Reggae — each with distinct tempo, feel, and generation biases |
| **🎹 Capture** | Tap in a melody on the on-screen keyboard. Simple, immediate, no quantization overthinking |
| **🔀 Decide** | Hear 3 deterministic variations generated from your capture. Keep one (or go back) |
| **♻️ Loop** | Each kept idea branches into a new capture round. Build an idea tree, not a linear timeline |

Every session auto-saves. Close the app, come back, pick up exactly where you left off.

---

## Architecture

```
Bandmate/
├── BandmateApp.swift          @main entry point
├── ContentView.swift          All UI screens (rhythm, capture, decision)
├── DebugView.swift            Diagnostics panel
│
├── Engine/
│   ├── JamSessionViewModel.swift  Central ViewModel + domain models + variation generation
│   ├── AccompanimentEngine.swift  Legacy drum/bass/keys generator
│   └── TransportClock.swift       Step sequencer tick source
│
├── Audio/
│   ├── BandmateAudioEngine.swift  AVAudioEngine wrapper, loop scheduling
│   ├── SimpleSynth.swift          Procedural synth (lead, kick, snare, hat, bass, keys)
│   └── PitchDetector.swift        Autocorrelation pitch estimation
│
└── Models/
    ├── LiveMetrics.swift
    ├── FrozenModality.swift        Music theory primitives
    ├── AccompanimentStyle.swift    6 accompaniment styles
    └── SongStructure.swift         Chord progression patterns
```

### Tech Stack

| Layer | Technology |
|---|---|
| Language | Swift 5+ |
| UI | SwiftUI |
| Audio | AVFoundation / AVAudioEngine |
| Signal | Accelerate (vDSP) |
| Persistence | UserDefaults (Codable JSON) |
| Dependencies | **Zero** — all system frameworks |

---

## Getting Started

1. Open `Bandmate/Bandmate.xcodeproj` in Xcode 16+
2. Select the **Branchbeat** scheme
3. Build and run on a physical iPhone or simulator

> **Note:** Microphone permission is declared in `Info.plist` but is not currently used. The prototype captures melody via the on-screen keyboard.

---

## Design Philosophy

- **Heuristics over ML:** Variation generation is deterministic — seeded transforms applied to your input, not a black box. You can understand why you got the result you did.
- **Bias as feature:** Each rhythm type biases variation parameters (complexity, dynamics, density). The tool has opinions; that's the point.
- **Session as tree:** Captures and keeps form a directed graph of ideas, not a flat timeline. You can always trace back to where a branch started.
- **Done is better than perfect:** The flow is designed to make "one more tweak" harder than "commit and move on."

---

## Roadmap (from PRD)

- **v1** — ✅ Prototype: rhythm selection, melody capture, 3 variations, keep/discard
- **v1.1** — SwiftData persistence, candidate preview on tap, improved variation quality
- **v1.5** — Voice/mic capture alongside keyboard, basic export (MIDI/audio)
- **v2** — Idea tree visualization, undo/redo navigation, iCloud sync
- **v3** — Real-time capture, expanded genre library, advanced branch management

---

## Related Docs

| Document | Description |
|---|---|
| [PRD.md](PRD.md) | Full product requirements |
| [TECH_SPEC.md](TECH_SPEC.md) | Technical architecture spec |
| [LOGO.md](LOGO.md) | Brand and logo guidelines |

---

Built with SwiftUI and ❤️. No dependencies. No subscriptions. Just decisions.
