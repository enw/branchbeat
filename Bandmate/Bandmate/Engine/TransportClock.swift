import Foundation

final class TransportClock {
    private var timer: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "Bandmate.transport")
    private var step = 0
    private var currentInterval: TimeInterval = 0.15625

    func start(bpmProvider: @escaping () -> Double, stepHandler: @escaping (Int, Int, TimeInterval) -> Void) {
        stop()

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.setEventHandler { [weak self] in
            guard let self else { return }
            let currentStep = self.step % 16
            let currentBar = self.step / 16

            let bpm = max(60, min(180, bpmProvider()))
            let interval = 60.0 / bpm / 4.0
            stepHandler(currentStep, currentBar, interval)
            self.step += 1
            if abs(interval - self.currentInterval) > 0.01 {
                self.currentInterval = interval
                self.timer?.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(2))
            }
        }
        self.timer = timer
        timer.schedule(deadline: .now(), repeating: currentInterval, leeway: .milliseconds(2))
        timer.resume()
    }

    func stop() {
        timer?.cancel()
        timer = nil
        step = 0
        currentInterval = 0.15625
    }
}
