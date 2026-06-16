import AVFoundation
import Foundation

final class BandmateAudioEngine {
    var onPlaybackStateChanged: ((String, Bool) -> Void)?

    private let engine = AVAudioEngine()
    private let leadNode = AVAudioPlayerNode()
    private let playbackQueue = DispatchQueue(label: "Branchbeat.playback")
    private var sampleRate: Double = 44_100
    private var noteCache: [String: AVAudioPCMBuffer] = [:]
    private var loopWorkItem: DispatchWorkItem?
    private var activeLoopID = UUID()
    private var isEngineRunning = false

    init() {
        configureIfNeeded()
    }

    func playPreview(pitch: Int) {
        configureIfNeeded()
        let frequency = Self.frequency(for: pitch)
        let buffer = cachedLeadBuffer(frequency: frequency, duration: 0.35)
        leadNode.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !leadNode.isPlaying {
            leadNode.play()
        }
        onPlaybackStateChanged?("Preview", false)
    }

    func playRhythmPreview(for rhythm: RhythmType) {
        configureIfNeeded()
        leadNode.stop()
        for (index, pitch) in rhythm.previewNotes.enumerated() {
            let buffer = cachedLeadBuffer(frequency: Self.frequency(for: pitch), duration: 0.18)
            let time = AVAudioTime(sampleTime: AVAudioFramePosition(Double(index) * 0.2 * sampleRate), atRate: sampleRate)
            leadNode.scheduleBuffer(buffer, at: time)
        }
        leadNode.play()
        onPlaybackStateChanged?("\(rhythm.title) preview", false)
    }

    func playLoop(clip: MidiClipData, title: String) {
        stopLoop()
        guard !clip.notes.isEmpty else {
            onPlaybackStateChanged?("Silent", false)
            return
        }

        configureIfNeeded()
        let loopID = UUID()
        activeLoopID = loopID

        let workItem = DispatchWorkItem { [weak self] in
            self?.scheduleLoop(clip: clip, title: title, loopID: loopID)
        }

        loopWorkItem = workItem
        playbackQueue.async(execute: workItem)
    }

    func stopLoop() {
        loopWorkItem?.cancel()
        loopWorkItem = nil
        activeLoopID = UUID()
        leadNode.stop()
        onPlaybackStateChanged?("Stopped", false)
    }

    private func configureIfNeeded() {
        guard !isEngineRunning else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setPreferredSampleRate(sampleRate)
            try session.setActive(true)
            sampleRate = session.sampleRate

            engine.attach(leadNode)
            let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)
            engine.connect(leadNode, to: engine.mainMixerNode, format: format)
            try engine.start()
            isEngineRunning = true
        } catch {
            print("Branchbeat audio engine failed: \(error)")
        }
    }

    private func scheduleLoop(clip: MidiClipData, title: String, loopID: UUID) {
        let loopSeconds = max(0.5, clip.loopDuration)

        while !(loopWorkItem?.isCancelled ?? true), activeLoopID == loopID {
            leadNode.stop()
            let notes = clip.notes.sorted(by: { $0.startBeat < $1.startBeat })
            let anchor = AVAudioTime(hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.05))

            for note in notes {
                let startSeconds = (note.startBeat * 60.0) / clip.bpm
                let durationSeconds = max(0.15, (note.durationBeats * 60.0) / clip.bpm)
                let buffer = cachedLeadBuffer(frequency: Self.frequency(for: note.pitch), duration: durationSeconds)
                let startTime = AVAudioTime(hostTime: anchor.hostTime + AVAudioTime.hostTime(forSeconds: startSeconds))
                leadNode.scheduleBuffer(buffer, at: startTime)
            }

            leadNode.play()
            onPlaybackStateChanged?(title, true)
            Thread.sleep(forTimeInterval: loopSeconds)
        }
    }

    private func cachedLeadBuffer(frequency: Double, duration: Double) -> AVAudioPCMBuffer {
        let key = "\(Int(frequency.rounded()))-\(String(format: "%.2f", duration))"
        if let cached = noteCache[key] {
            return cached
        }
        let buffer = SimpleSynth.makeLead(frequency: frequency, duration: duration, sampleRate: sampleRate)
        noteCache[key] = buffer
        return buffer
    }

    private static func frequency(for midi: Int) -> Double {
        440.0 * pow(2.0, Double(midi - 69) / 12.0)
    }
}
