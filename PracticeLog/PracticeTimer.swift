import Foundation
import Observation

@Observable
final class PracticeTimer {
    enum State {
        case idle
        case running
        case paused
    }

    var state: State = .idle
    var elapsedSeconds = 0
    var startedAt: Date?
    private var accumulatedSeconds = 0
    private var task: Task<Void, Never>?

    var isActive: Bool {
        state == .running || state == .paused
    }

    func start() {
        guard state == .idle else { return }
        startedAt = Date()
        accumulatedSeconds = 0
        elapsedSeconds = 0
        state = .running
        runTicker()
    }

    func pause() {
        guard state == .running else { return }
        accumulatedSeconds = elapsedSeconds
        state = .paused
        task?.cancel()
        task = nil
    }

    func resume() {
        guard state == .paused else { return }
        startedAt = Date()
        state = .running
        runTicker()
    }

    func stop() -> (startTime: Date, duration: Int) {
        let duration = max(elapsedSeconds, accumulatedSeconds)
        let start = startedAt.map { $0.addingTimeInterval(TimeInterval(-accumulatedSeconds)) } ?? Date()
        reset()
        return (start, duration)
    }

    func reset() {
        task?.cancel()
        task = nil
        state = .idle
        elapsedSeconds = 0
        accumulatedSeconds = 0
        startedAt = nil
    }

    private func runTicker() {
        task?.cancel()
        task = Task { @MainActor in
            while !Task.isCancelled {
                if let startedAt {
                    elapsedSeconds = accumulatedSeconds + Int(Date().timeIntervalSince(startedAt))
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}
