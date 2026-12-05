import Foundation
import Darwin

enum RelayClock {
    private static let scale: Double = {
        var info = mach_timebase_info_data_t()
        guard mach_timebase_info(&info) == KERN_SUCCESS, info.denom != 0 else { return .infinity }
        return Double(info.numer) / Double(info.denom) / 1_000_000_000
    }()
    static var now: TimeInterval { Double(mach_continuous_time()) * scale }
}

enum RelayTiming {
    static let lease: TimeInterval = 90
    static let maximumRetryDelay: TimeInterval = 30
}

enum RelayOutcome { case allow, deny, dismissed, unavailable }
enum RelayAction { case allow, deny }

/// A pending IDE card has no total waiting deadline; each transport attempt has a fresh lease.
struct ApprovalRelay<Card: Equatable> {
    struct Attempt {
        let id: UUID
        let card: Card
        let startedAt: TimeInterval
    }
    struct Transition {
        var cancelID: UUID?
        var start: Attempt?
    }

    private(set) var attempt: Attempt?
    private var observed: Card?
    private var consumed: Card?
    private var failures = 0
    private(set) var retryAt: TimeInterval = 0
    private(set) var renewals = 0
    private(set) var phase = "idle"

    mutating func observe(card: Card?, reliable: Bool, enabled: Bool, now: TimeInterval) -> Transition {
        var change = Transition()
        guard now.isFinite, now >= 0, enabled, reliable else {
            change.cancelID = attempt?.id
            attempt = nil
            phase = enabled ? "suspended" : "paused"
            return change
        }
        guard let card else {
            change.cancelID = attempt?.id
            attempt = nil
            observed = nil
            consumed = nil
            failures = 0
            retryAt = 0
            phase = "idle"
            return change
        }
        if observed != card {
            change.cancelID = attempt?.id
            attempt = nil
            observed = card
            consumed = nil
            failures = 0
            retryAt = now
        }
        if let current = attempt, now < current.startedAt || now - current.startedAt >= RelayTiming.lease {
            change.cancelID = current.id
            attempt = nil
            retryAt = now
            failures = 0
            renewals += 1
        }
        guard attempt == nil else { phase = "waiting"; return change }
        guard consumed != card else { phase = "decision_consumed"; return change }
        guard now >= retryAt else { phase = "retry_wait"; return change }
        let next = Attempt(id: UUID(), card: card, startedAt: now)
        attempt = next
        change.start = next
        phase = "waiting"
        return change
    }

    mutating func resolve(id: UUID, outcome: RelayOutcome, currentCard: Card?, eligible: Bool,
                          now: TimeInterval) -> RelayAction? {
        guard let current = attempt, current.id == id else { return nil }
        attempt = nil
        guard now.isFinite, now >= current.startedAt, now - current.startedAt < RelayTiming.lease,
              eligible, currentCard == current.card else {
            retryAt = now.isFinite ? max(now, 0) + 2 : .infinity
            phase = "suspended"
            return nil
        }
        switch outcome {
        case .unavailable, .dismissed:
            failures = min(failures + 1, 5)
            retryAt = now + min(RelayTiming.maximumRetryDelay, pow(2, Double(failures)))
            phase = "retry_wait"
            return nil
        case .allow, .deny:
            consumed = current.card
            failures = 0
            retryAt = 0
            phase = "decision_consumed"
            return outcome == .allow ? .allow : .deny
        }
    }

    mutating func requestRedisplay(now: TimeInterval) -> UUID? {
        let previous = attempt?.id
        attempt = nil
        consumed = nil
        failures = 0
        retryAt = now
        phase = "retry_wait"
        return previous
    }

    func retryDelay(now: TimeInterval) -> TimeInterval { max(0, retryAt - now) }
}
