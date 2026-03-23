# Branchbeat Technical Specification

## Document Info
- Product: Branchbeat
- Platform: iPhone (iOS-first)
- Source Inputs: [PRD.md](/Users/enw/Documents/Projects/Branchbeat/PRD.md), [LOGO.md](/Users/enw/Documents/Projects/Branchbeat/LOGO.md), existing `Bandmate` prototype in `/Users/enw/Documents/Projects/Branchbeat/Bandmate`
- Date: 2026-03-22
- Status: Draft v1

## 1. Purpose
Branchbeat is an iPhone-native music ideation app focused on fast musical decision-making rather than full DAW editing. The app should help a user choose a rhythm, capture a musical idea quickly, generate a small set of variations, decide what to keep, and continue iterating in a tight loop.

This spec assumes we will evolve the existing `Bandmate` SwiftUI + AVFoundation prototype instead of rebuilding from scratch.

## 2. Product Goals
- Get the user to first sound in under 5 seconds.
- Keep the core loop linear and low-friction.
- Generate 3 fast, rhythm-aware variations in under 2 seconds.
- Preserve a data model that supports branching even if v1 UI stays linear.
- Reuse the existing audio engine where practical.

## 3. Non-Goals (v1)
- Full DAW timeline editing
- Social/community features
- Cloud sync
- Heavy ML or remote inference
- Full visible branch tree UI
- iPad/macOS-first layouts
- Rhythm/chord capture as primary authored inputs
- Sample-based sound sets
- Microphone-based capture

## 4. Current Prototype Baseline
The existing prototype already provides:
- SwiftUI app shell with a root `ContentView`
- A stateful `JamSessionViewModel`
- A working `BandmateAudioEngine` built on `AVAudioEngine`
- Heuristic accompaniment generation in `AccompanimentEngine`
- Looping transport and live metrics
- Persisted local settings via `UserDefaults`

The current prototype is voice-input and accompaniment oriented. Branchbeat v1 shifts the primary product loop toward explicit musical idea capture and decision-making, while retaining the low-latency playback engine, transport concepts, rhythm heuristics, and local-first architecture.

## 5. Technical Approach Summary
Branchbeat should use:
- SwiftUI for app UI
- `@MainActor` observable view models for screen state
- AVFoundation for playback/audio session
- Local persistence for sessions and idea nodes
- Deterministic variation generation with rhythm-specific rules

Recommended persistence stack:
- SwiftData for sessions, idea nodes, and saved decisions
- `UserDefaults` only for lightweight app preferences

If SwiftData adoption becomes risky for schedule reasons, a Codable + file-backed store in Application Support is an acceptable fallback for v1.

## 6. High-Level Architecture
### 6.1 Layers
- Presentation layer: SwiftUI screens, components, gestures, onboarding flow
- Application layer: session orchestration, navigation state, decision workflow, autosave
- Domain layer: idea capture, variation generation, rhythm presets, branch graph model
- Infrastructure layer: playback engine, persistence, logging, asset loading, haptics

### 6.2 Core Modules
- `App`: app bootstrap, dependency setup, scene lifecycle
- `Session`: active session state, naming, autosave, current node/candidates
- `Capture`: tap input, on-screen keyboard, quantization, loop recording
- `Generation`: heuristics for creating 3 candidate variations
- `Playback`: loop transport, audition, seamless switching
- `Decision`: keep/discard/save actions and linear progression
- `DesignSystem`: colors, typography, logo mark usage, motion tokens

## 7. Proposed App Structure
Suggested target module/file organization inside the existing app target:

```text
Branchbeat/
  App/
  Features/
    Session/
    RhythmSelection/
    IdeaCapture/
    VariationDecision/
    AdvancedControls/
  Domain/
    Models/
    Generation/
    Playback/
  Infrastructure/
    Audio/
    Persistence/
    Utilities/
  DesignSystem/
    Theme/
    Components/
```

The current `Bandmate` naming should be migrated incrementally. Internal renames can trail product rename if needed to reduce churn, but user-facing strings should say "Branchbeat" from the first app-facing build.

## 8. User Flow
### 8.1 Primary Loop
1. App launches and creates/resumes an active session.
2. User selects rhythm: Pop, Rock, Jazz, or Reggae.
3. User captures a short looping melody idea.
4. App generates 3 rhythm-biased variations.
5. User auditions and chooses Keep or Discard.
6. If Keep, selected variation becomes the new current node.
7. Loop repeats from the kept node.

### 8.2 v1 Screen Flow
- Launch / resume
- Rhythm selection screen
- Capture screen
- Variation decision screen
- Optional advanced controls sheet

Branching exists in storage but the UI exposes only:
- Current committed idea
- 3 current candidates
- Session metadata

## 9. UI/UX Specification
### 9.1 Design Principles
- Thumb-first, one-handed interaction
- Minimal text on primary screens
- Immediate auditory response
- One decision focus per screen
- Strong contrast and intentional motion

### 9.2 Visual System
Use the logo system as the basis for UI accents:
- Background: near-black
- Primary foreground: white
- Accent: electric blue `#3B82F6`
- Inactive/secondary paths: 30-50% opacity white

The Split Node motif should appear in:
- App icon
- Launch/loading state
- Variation decision state
- “Keep” confirmation transitions where one path continues and others fade

Avoid:
- Musical note iconography
- Gradients in the logo mark itself
- Symmetrical branching motifs

### 9.3 Screen Requirements
#### Rhythm Selection
- Mandatory first step for a new session
- Large tap targets for 4 rhythm cards
- Each card includes short text descriptor and tap-to-preview audio
- Selection sets default tempo range, groove, and config surface defaults

#### Capture Screen
- Primary controls visible above the fold
- Loop is always active once capture begins
- Quantization enabled by default
- Melody-only capture in v1
- Primary input option in v1:
  - On-screen MIDI keyboard
- Rhythm/chord capture and step/grid input deferred to later versions

#### Variation Decision Screen
- Shows current idea context and 3 candidate cards
- Candidate audition should be one tap, no mode switch
- Primary gestures:
  - Swipe right: Keep
  - Swipe left: Discard
- Secondary actions:
  - Tap to audition
  - Tap button alternative for accessibility

#### Advanced Panel
- Hidden by default
- Presented as sheet or expandable drawer
- Controls:
  - Complexity
  - Dynamics
  - Density
  - Variation

## 10. Domain Model
### 10.1 Core Entities

```swift
enum RhythmType: String, Codable, CaseIterable {
    case pop
    case rock
    case jazz
    case reggae
}

struct GenerationConfig: Codable {
    var complexity: Double   // 0...1
    var dynamics: Double     // 0...1
    var density: Double      // 0...1
    var variation: Double    // 0...1
}

struct MidiNoteEvent: Codable {
    var pitch: Int
    var velocity: Int
    var startBeat: Double
    var durationBeats: Double
}

struct MidiClipData: Codable {
    var bars: Int
    var bpm: Double
    var notes: [MidiNoteEvent]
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
}

enum IdeaType: String, Codable {
    case melody
}

struct Session: Codable, Identifiable {
    var id: UUID
    var name: String
    var selectedRhythm: RhythmType?
    var createdAt: Date
    var updatedAt: Date
    var currentNodeId: UUID?
}
```

### 10.2 Additional Stored Objects
- `VariationCandidate`: generated but not yet committed candidate
- `DecisionRecord`: keep/discard/save decision audit trail
- `SessionSettings`: per-session tempo, quantization, default input mode

### 10.3 Naming
New sessions receive an auto-generated two-word name such as:
- Purple Echo
- Glass River
- Neon Static

A local adjective/noun generator is sufficient for v1.

## 11. State Management
### 11.1 Root State
Create a new `SessionStore` or `BranchbeatSessionViewModel` to own:
- active session
- selected rhythm
- current committed node
- current candidates
- capture state
- playback state
- autosave state

### 11.2 Child View Models
- `RhythmSelectionViewModel`
- `CaptureViewModel`
- `VariationDecisionViewModel`
- `AdvancedControlsViewModel`

The current `JamSessionViewModel` can be split gradually, but v1 should avoid adding more unrelated responsibilities to it.

## 12. Audio and Playback
### 12.1 Reuse Strategy
Retain and adapt the existing `BandmateAudioEngine` transport/playback foundation where possible:
- audio session setup
- loop transport
- sample scheduling
- low-latency playback

The current microphone analysis path should be removed from the primary v1 product flow. Branchbeat’s primary input is direct melody capture, with microphone-based capture deferred to a future version as a secondary mode.

### 12.2 Playback Requirements
- Loop current idea seamlessly
- Switch between candidate ideas without audible gap where possible
- Keep audition latency subjectively instant
- Support quantized loop boundaries for candidate swaps

### 12.3 Capture Requirements
- On-screen keyboard records note-on/note-off into `MidiClipData`
- Melody capture only in v1
- Metronome optional, off by default unless testing shows users need it
- Tempo derived from rhythm default but editable later

### 12.4 Sound Generation
- V1 playback should use instrument synth voices rather than sample-based sound sets
- Synth voices should be lightweight, low-latency, and consistent across rhythms
- Sample-pack or kit selection is explicitly deferred to a later release

## 13. Rhythm System
Each rhythm defines:
- default BPM range
- quantization grid
- groove feel
- default generation config
- variation heuristics

### 13.1 Initial Preset Table
- Pop: 96-124 BPM, straight 8ths, medium density, hook-friendly repetition
- Rock: 88-132 BPM, strong backbeat, medium-high dynamics, tighter motif repetition
- Jazz: 110-160 BPM, swing bias, lighter drum density, more harmonic motion
- Reggae: 72-96 BPM, offbeat emphasis, sparse bass-to-skank interplay, wider syncopation

These presets should live in code as a `RhythmPreset` definition rather than being hard-coded into views.

## 14. Variation Generation
### 14.1 Constraints
- Local only
- Deterministic/heuristic-based
- Generate 3 candidates by default
- Complete within 2 seconds on device

### 14.2 Inputs
- committed source node
- rhythm preset
- generation config
- optional session tempo

### 14.3 Output Contract
`VariationGenerator.generate(from:config:rhythm:)` returns three `VariationCandidate` objects with:
- candidate MIDI clip
- summary label
- applied transforms
- preview-ready playback payload

### 14.4 Heuristic Transform Families
- Rhythm shifts: syncopation, note displacement, swing injection, density increase/decrease
- Melody transforms: neighbor tones, contour inversion, interval compression/expansion
- Chord transforms: voicing changes, extensions, suspensions, cadence bias
- Arrangement transforms: rests, doubling, anticipations, phrase truncation

### 14.5 Rhythm Bias Examples
- Pop: preserve motif identity, simplify tails, reinforce strong beats
- Rock: emphasize beat 2/4 anchors, reduce ornamental notes
- Jazz: inject swing timing and passing motion, allow more chord color
- Reggae: move accents offbeat, create shorter stab-like harmony events

### 14.6 Determinism
Use a seeded random source derived from:
- session id
- parent node id
- candidate index

This preserves repeatability for debugging and tests.

## 15. Decision Model
### 15.1 User Actions
- Keep: commits a candidate as a new `IdeaNode` with `parentId = currentNode.id`
- Discard: removes candidate from active decision set
- Save: optional v1.1 bookmark/favorite action

### 15.2 UI Model
Even though the data forms a tree, v1 shows only the current path. The app stores all committed nodes so a future version can expose timeline/history/branch browsing.

## 16. Persistence
### 16.1 Required Stored Data
- sessions
- idea nodes
- generated candidates for active decision round
- session settings
- last-opened session id

### 16.2 Autosave
Autosave triggers:
- rhythm selection
- capture stop/commit
- generation completion
- keep/discard action
- session rename
- app backgrounding

### 16.3 Persistence Choice
Preferred:
- SwiftData models for `SessionEntity`, `IdeaNodeEntity`, `DecisionRecordEntity`

Fallback:
- JSON documents in Application Support:
  - `sessions/<session-id>/session.json`
  - `sessions/<session-id>/nodes/*.json`
  - `sessions/<session-id>/active_candidates.json`

## 17. Navigation
Use a single `NavigationStack` plus lightweight presentation state:
- launch/resume
- rhythm selection
- capture
- decision
- advanced controls sheet

Avoid deep nested navigation in v1. The app experience should feel like a focused flow, not a settings-heavy tree.

## 18. Migration from Existing Prototype
### 18.1 Keep
- AVAudioEngine setup and transport concepts
- heuristic generation mindset from `AccompanimentEngine`
- SwiftUI app shell
- local persistence habits

### 18.2 Replace or De-emphasize
- voice-first copy and UX
- live pitch/onset analysis as primary input mode
- accompaniment-style picker as main entry point
- debug-first dashboard layout

### 18.3 Rename Plan
- Product name changes from `Bandmate` to `Branchbeat`
- Xcode target/package rename can happen in a controlled pass after feature scaffolding is stable
- Avoid combining architectural work and full project rename in the same risky step unless build stability is maintained

## 19. Analytics and Logging
v1 can remain local-only, but internal logging should capture:
- app launch to first sound duration
- generation latency
- playback engine start failures
- candidate audition count
- keep vs discard distribution

Use `Logger` from `OSLog`. No third-party analytics required for prototype stage.

## 20. Performance Requirements
- Cold launch to interactive UI: under 2 seconds on recent iPhone hardware
- First audible sound: under 5 seconds
- Candidate generation: under 2 seconds
- Candidate audition swap: under 100 ms perceived response
- No audio glitches during loop playback under normal use

## 21. Accessibility
- All primary actions available via tap, not swipe-only
- Dynamic Type support for core controls
- VoiceOver labels for rhythm cards and candidate actions
- Haptics for keep/discard confirmation
- Color is not the only cue for active/inactive state

## 22. Testing Strategy
### 22.1 Unit Tests
- session name generation
- rhythm preset selection
- variation generation determinism
- keep/discard node graph updates
- autosave serialization/deserialization

### 22.2 Integration Tests
- create session on launch
- select rhythm and persist it
- capture clip and generate 3 candidates
- keep one candidate and verify new current node
- restore last session after relaunch

### 22.3 Manual Audio QA
- playback continuity across candidate switches
- loop alignment at different tempos
- headphone, speaker, and Bluetooth route behavior
- interruption handling: phone call, Siri, background/foreground

## 23. Risks and Mitigations
- Risk: existing audio engine is tightly coupled to live mic analysis
  - Mitigation: isolate transport/playback from input analysis early
- Risk: SwiftData migration adds schedule risk
  - Mitigation: allow file-backed repository fallback
- Risk: generation feels repetitive
  - Mitigation: encode rhythm-specific transform sets and seeded diversity
- Risk: UI scope drifts toward DAW complexity
  - Mitigation: enforce one-decision-per-screen principle

## 24. Delivery Plan
### Phase 1
- Reframe app shell around Branchbeat branding
- Add session creation/resume
- Add rhythm selection screen

### Phase 2
- Implement direct idea capture flow
- Connect rhythm presets to tempo, groove, and defaults
- Ensure first-sound target is met

### Phase 3
- Implement local variation generator
- Display and audition 3 candidates

### Phase 4
- Implement keep/discard flow and linear progression
- Persist idea-node graph under the hood

### Phase 5
- Add hidden advanced controls panel
- Polish motion, branding, and accessibility

## 25. Open Questions
- How many synth voices should v1 ship with: one neutral default or one tuned voice per rhythm?  one tuned voicw per rhythm.
- Should the first melody capture UI be a piano keyboard only, or piano keyboard plus a simplified scale-locked mode?  scale-locked mode.

## 26. Recommended Next Build Step
Start by converting the current root app into a 3-screen flow:
- session bootstrap
- rhythm selection
- capture placeholder with loop transport

That creates the architectural seam needed to integrate persistence and generation without first rewriting the whole audio stack.
