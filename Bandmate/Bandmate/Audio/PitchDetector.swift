import Foundation
import Accelerate

struct PitchDetector {
    func estimatePitch(samples: [Float], sampleRate: Double) -> Double? {
        guard samples.count >= 512 else { return nil }

        let decimated = stride(from: 0, to: samples.count, by: 2).map { samples[$0] }
        guard decimated.count >= 256 else { return nil }

        let minLag = Int((sampleRate / 2) / 440.0)
        let maxLag = Int((sampleRate / 2) / 82.0)
        guard minLag < maxLag else { return nil }

        var bestLag = 0
        var bestValue: Float = 0

        for lag in minLag..<min(maxLag, decimated.count / 2) {
            let lhs = Array(decimated[0..<(decimated.count - lag)])
            let rhs = Array(decimated[lag..<decimated.count])
            var correlation: Float = 0
            vDSP_dotpr(lhs, 1, rhs, 1, &correlation, vDSP_Length(lhs.count))
            if correlation > bestValue {
                bestValue = correlation
                bestLag = lag
            }
        }

        guard bestLag > 0, bestValue > 0.01 else { return nil }
        let frequency = (sampleRate / 2) / Double(bestLag)
        guard frequency.isFinite, frequency > 82, frequency < 880 else { return nil }
        return frequency
    }
}
