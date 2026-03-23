# Product Requirements Document (PRD)
## Product: Decision-Driven Music Creation App (iPhone)
## Version: v0.2 (Prototype Integration)
## Author: Elliot Winard
## Date: 2026-03-22

---

# 1. Overview

## 1.1 Vision
An iPhone-native music creation tool that helps users **explore musical directions and make decisions quickly**.

Not a DAW.  
Not a social app.  

This is a **decision engine for music creation**.

---

# 2. Product Constraints (Updated)

- Platform: **iPhone (iOS-first, touch-native)**
- Starting point: **Existing prototype (must integrate, not restart)**
- Generation approach: **Option A — simple/local heuristics first**
- UX complexity: **Minimal surface area initially**

---

# 3. Core Product Flow

Start Session → Choose Rhythm → Capture Idea → Generate Variations → Decide → Commit → Repeat

---

# 4. Core Decisions (Locked)

## 4.1 Rhythm System (v1 Scope)

### Supported Rhythms
- Pop
- Rock
- Jazz
- Reggae

### Behavior
- Rhythm selection **biases all generation**
  - Groove
  - Timing
  - Note density
  - Swing / syncopation

---

## 4.2 Generation Strategy

### Approach: Option A (v1)
- Deterministic / heuristic-based
- No heavy ML dependency
- Fast (<2s)

### “Smartness” Model

Each instrument/track has a **configurable complexity surface**:

#### Parameters (per instrument)
- Complexity: simple ↔ complex
- Dynamics: quiet ↔ loud
- Density: sparse ↔ dense
- Variation: stable ↔ exploratory

### UX
- Hidden by default
- Expandable “advanced panel”
- Defaults tuned per rhythm

---

## 4.3 Branching Model

### v1 Behavior
- Branching exists in data model
- NOT exposed in UI initially

### UX
- Linear experience
- Only current + candidate ideas visible

---

# 5. Core Features (Updated)

## 5.1 Session Management

### Requirements
- Create session on app start
- Auto-generate name:
  - "Purple Echo"
  - "Glass River"
  - "Neon Static"
- Editable name
- Auto-save

---

## 5.2 Rhythm Selection (Entry Point)

### Requirements
- Mandatory first step
- Visual + auditory preview
- Sets:
  - Tempo range
  - Groove feel
  - Generation defaults

---

## 5.3 Idea Capture (3A)

### Definition
Primary input system for musical content.

### Inputs
- Tap rhythm
- MIDI keyboard (on-screen)
- Step/grid input (optional v1.1)

### Requirements
- First sound < 5 seconds
- Always looping
- Quantized by default

---

## 5.4 Idea Node System

IdeaNode {
  id: string
  sessionId: string
  parentId?: string
  type: "melody" | "rhythm" | "chords"
  data: MidiData
  config: {
    complexity: number
    density: number
    dynamics: number
    variation: number
  }
  createdAt: datetime
}

---

## 5.5 Variation Generator

### Inputs
- Current node
- Rhythm type
- Config parameters

### Output
- 3 variations (default)

### Behavior
- Biased by:
  - Rhythm (pop/rock/jazz/reggae)
  - Config surface

---

## 5.6 Decision Interface (Core)

### Actions
- ✅ Keep
- ❌ Discard
- ⭐ Save (optional v1.1)

### Interaction
- Swipe (primary)
- Tap (secondary)

---

## 5.7 Playback Engine

### Requirements
- Instant loop playback
- Seamless switching between variations
- Low latency

---

# 6. UX Model (iPhone-Specific)

## Principles
- Thumb-first interaction
- Minimal text
- Visual + auditory feedback
- One decision per screen

---

# 7. Integration with Existing Prototype

## Requirements
- Do NOT rebuild core audio if already working
- Layer in:
  - Session model
  - Rhythm selection
  - Decision UI
  - Variation generation

---

# 8. Milestones (Adjusted)

## Phase 1 (Week 1)
- Integrate session model
- Add rhythm selection screen

## Phase 2 (Week 2–3)
- Hook rhythm into playback + generation bias
- Ensure idea capture is fast + stable

## Phase 3 (Week 4–5)
- Implement variation generator (simple rules)
- Display 3 options

## Phase 4 (Week 6–7)
- Decision UI (swipe/tap)
- Linear progression model

## Phase 5 (Week 8)
- Add config surface (hidden panel)
- UX polish

---

# 9. Success Metrics

- Time to first sound < 5 sec
- Time to first decision < 60 sec
- ≥3 decisions per session
- Session duration increasing over time
- Repeat usage

---

# 10. Risks

## Product
- Too abstract → unclear value
- Too simple → not useful
- Too complex → slows decisions

## Technical
- Audio latency
- MIDI timing inconsistencies
- UI lag during switching

---

# 11. Resolved Decisions

- Platform: iPhone
- Generation: Option A (heuristics)
- Rhythm set: pop, rock, jazz, reggae
- Smartness: configurable, hidden by default
- Bias: driven by rhythm
- Branching: hidden initially

---

# 12. Next Steps

1. Audit current prototype capabilities
2. Implement rhythm selection (hard gate)
3. Build simple variation generator (rule-based)
4. Design + implement decision UI (critical path)
5. Add hidden config surface
6. Test with real musicians ASAP
