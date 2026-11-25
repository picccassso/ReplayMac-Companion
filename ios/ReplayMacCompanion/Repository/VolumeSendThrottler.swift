import Foundation

/// Throttles rapid slider volume updates (~75ms) per target while guaranteeing
/// the final value on drag end sends immediately and cancels any pending work.
public final class VolumeSendThrottler: @unchecked Sendable {
    public typealias Scheduler = (_ delay: TimeInterval, _ work: @escaping () -> Void) -> Void

    private let interval: TimeInterval
    private let now: () -> Date
    private let schedule: Scheduler
    private let send: (_ target: String, _ volume: Double) -> Void

    private let lock = NSLock()
    private var lastSentAt: [String: Date] = [:]
    private var pendingValues: [String: Double] = [:]
    private var generationByTarget: [String: Int] = [:]

    public init(
        interval: TimeInterval = 0.075,
        now: @escaping () -> Date = Date.init,
        schedule: @escaping Scheduler = { delay, work in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        },
        send: @escaping (_ target: String, _ volume: Double) -> Void
    ) {
        self.interval = interval
        self.now = now
        self.schedule = schedule
        self.send = send
    }

    public func submit(target: String, volume: Double, isFinal: Bool) {
        lock.lock()
        let currentNow = now()
        if isFinal {
            pendingValues.removeValue(forKey: target)
            generationByTarget[target, default: 0] += 1
            lastSentAt[target] = currentNow
            lock.unlock()
            send(target, volume)
            return
        }

        let last = lastSentAt[target] ?? .distantPast
        let elapsed = currentNow.timeIntervalSince(last)
        if elapsed >= interval {
            pendingValues.removeValue(forKey: target)
            generationByTarget[target, default: 0] += 1
            lastSentAt[target] = currentNow
            lock.unlock()
            send(target, volume)
            return
        }

        let hadPending = pendingValues[target] != nil
        pendingValues[target] = volume
        if hadPending {
            lock.unlock()
            return
        }

        let gen = generationByTarget[target, default: 0] + 1
        generationByTarget[target] = gen
        let delay = max(0.005, interval - elapsed)
        lock.unlock()

        schedule(delay) { [weak self] in
            self?.flushIfCurrent(target: target, generation: gen)
        }
    }

    public func reset() {
        lock.lock()
        pendingValues.removeAll()
        lastSentAt.removeAll()
        for key in generationByTarget.keys {
            generationByTarget[key, default: 0] += 1
        }
        lock.unlock()
    }

    private func flushIfCurrent(target: String, generation: Int) {
        lock.lock()
        guard generationByTarget[target] == generation,
              let value = pendingValues.removeValue(forKey: target) else {
            lock.unlock()
            return
        }
        lastSentAt[target] = now()
        lock.unlock()
        send(target, value)
    }
}
