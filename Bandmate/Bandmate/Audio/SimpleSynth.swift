import AVFoundation
import Foundation

enum SimpleSynth {
    static func makeLead(frequency: Double, duration: Double, sampleRate: Double) -> AVAudioPCMBuffer {
        makeMonoBuffer(sampleRate: sampleRate, duration: duration) { time in
            let attack = min(1.0, time * 16.0)
            let release = exp(-time * 3.2)
            let vibrato = 1 + 0.004 * sin(2 * .pi * 5.4 * time)
            let fundamental = sin(2 * .pi * frequency * vibrato * time)
            let overtone = 0.24 * sin(2 * .pi * frequency * 2.0 * time)
            let air = 0.08 * sin(2 * .pi * frequency * 3.0 * time)
            return (fundamental + overtone + air) * attack * release * 0.72
        }
    }

    static func makeKick(sampleRate: Double) -> AVAudioPCMBuffer {
        makeMonoBuffer(sampleRate: sampleRate, duration: 0.12) { time in
            let pitch = 120.0 * exp(-time * 16)
            let envelope = exp(-time * 18)
            return sin(2 * .pi * pitch * time) * envelope * 0.95
        }
    }

    static func makeSnare(sampleRate: Double) -> AVAudioPCMBuffer {
        makeMonoBuffer(sampleRate: sampleRate, duration: 0.1) { time in
            let envelope = exp(-time * 28)
            let noise = Double.random(in: -1...1) * envelope
            let body = sin(2 * .pi * 180 * time) * exp(-time * 20) * 0.25
            return (noise * 0.7 + body) * 0.7
        }
    }

    static func makeHat(sampleRate: Double) -> AVAudioPCMBuffer {
        makeMonoBuffer(sampleRate: sampleRate, duration: 0.045) { time in
            let envelope = exp(-time * 60)
            return Double.random(in: -1...1) * envelope * 0.25
        }
    }

    static func makeOpenHat(sampleRate: Double) -> AVAudioPCMBuffer {
        makeMonoBuffer(sampleRate: sampleRate, duration: 0.14) { time in
            let envelope = exp(-time * 18)
            let noise = Double.random(in: -1...1) * envelope
            let metallic = sin(2 * .pi * 7600 * time) * exp(-time * 24) * 0.08
            return (noise * 0.2 + metallic) * 0.38
        }
    }

    static func makeBass(frequency: Double, duration: Double, sampleRate: Double) -> AVAudioPCMBuffer {
        makeMonoBuffer(sampleRate: sampleRate, duration: duration) { time in
            let envelope = min(1, time * 22) * exp(-time * 4.5)
            let fundamental = sin(2 * .pi * frequency * time)
            let octave = 0.22 * sin(2 * .pi * frequency * 2 * time)
            let grit = 0.08 * sin(2 * .pi * frequency * 3 * time)
            return (fundamental + octave + grit) * envelope * 0.75
        }
    }

    static func makeKeys(frequencies: [Double], duration: Double, sampleRate: Double) -> AVAudioPCMBuffer {
        makeMonoBuffer(sampleRate: sampleRate, duration: duration) { time in
            let attack = min(1, time * 8)
            let release = exp(-time * 1.8)
            let envelope = attack * release

            let signal = frequencies.enumerated().reduce(0.0) { partial, item in
                let (index, frequency) = item
                let detune = 1 + (Double(index) * 0.002)
                let fundamental = sin(2 * .pi * frequency * detune * time)
                let shimmer = 0.18 * sin(2 * .pi * frequency * 2 * time)
                return partial + fundamental + shimmer
            }

            let normalized = signal / max(1, Double(frequencies.count))
            return normalized * envelope * 0.55
        }
    }

    private static func makeMonoBuffer(sampleRate: Double, duration: Double, sample: (Double) -> Double) -> AVAudioPCMBuffer {
        let frameCount = AVAudioFrameCount(max(1, Int(duration * sampleRate)))
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount

        let channel = buffer.floatChannelData![0]
        for frame in 0..<Int(frameCount) {
            let time = Double(frame) / sampleRate
            channel[frame] = Float(max(-1, min(1, sample(time))))
        }
        return buffer
    }
}
