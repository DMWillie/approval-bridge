import Foundation

enum RelayTests {
    static func run() {
        var model = ApprovalRelay<String>()
        let first = model.observe(card: "cardA", reliable: true, enabled: true, now: 0).start!
        Tests.check(model.observe(card: "cardA", reliable: true, enabled: true, now: 89.9).start == nil, "waiting request is not duplicated before lease expires")
        let renewal = model.observe(card: "cardA", reliable: true, enabled: true, now: 90)
        Tests.check(renewal.cancelID == first.id && renewal.start != nil, "missed 90 seconds retires old request and immediately renews")
        let second = renewal.start!
        Tests.check(second.id != first.id && second.startedAt == 90, "each renewal has a fresh request identity and deadline")
        Tests.check(model.resolve(id: first.id, outcome: .allow, currentCard: "cardA", eligible: true, now: 91) == nil, "late approve from a retired generation never clicks")
        Tests.check(model.attempt?.id == second.id, "late reply does not erase the active generation")
        Tests.check(model.resolve(id: second.id, outcome: .deny, currentCard: "cardA", eligible: true, now: 120) == .deny, "user can deny in a later generation after missing the first prompt")
        Tests.check(model.resolve(id: second.id, outcome: .deny, currentCard: "cardA", eligible: true, now: 121) == nil, "a decision is consumed at most once")
        Tests.check(model.observe(card: "cardA", reliable: true, enabled: true, now: 122).start == nil, "consumed still-visible card cannot cause a repeated click")
        _ = model.observe(card: nil, reliable: true, enabled: true, now: 123)
        Tests.check(model.observe(card: "cardA", reliable: true, enabled: true, now: 124).start != nil, "same text in a later independent card may request approval")

        var longWait = ApprovalRelay<String>()
        var observedIDs = Set<UUID>()
        for time in stride(from: 0.0, through: 7200.0, by: 90.0) {
            let step = longWait.observe(card: "unchanged", reliable: true, enabled: true, now: time)
            if let start = step.start { observedIDs.insert(start.id) }
        }
        Tests.check(observedIDs.count == 81 && longWait.renewals == 80, "two hours of missed prompts remain actionable without permanent suppression")
        Tests.check(longWait.resolve(id: longWait.attempt!.id, outcome: .allow, currentCard: "unchanged", eligible: true, now: 7220) == .allow, "fresh explicit approval still works after long total wait")

        var retry = ApprovalRelay<String>()
        let broken = retry.observe(card: "a", reliable: true, enabled: true, now: 0).start!
        Tests.check(retry.resolve(id: broken.id, outcome: .unavailable, currentCard: "a", eligible: true, now: 1) == nil, "transport failure is not consent or rejection")
        Tests.check(retry.observe(card: "a", reliable: true, enabled: true, now: 2).start == nil, "retry uses bounded backoff instead of a tight loop")
        let recovered = retry.observe(card: "a", reliable: true, enabled: true, now: 3).start!
        Tests.check(retry.resolve(id: recovered.id, outcome: .dismissed, currentCard: "a", eligible: true, now: 4) == nil, "dismissed island panel never presses native Skip")
        Tests.check(retry.observe(card: "a", reliable: true, enabled: true, now: 7).start == nil, "repeated failure increases backoff")
        Tests.check(retry.observe(card: "a", reliable: true, enabled: true, now: 8).start != nil, "dismissed or disconnected approval reappears when card stays valid")

        var unstable = ApprovalRelay<String>()
        let original = unstable.observe(card: "a", reliable: true, enabled: true, now: 0).start!
        let suspended = unstable.observe(card: nil, reliable: false, enabled: true, now: 1)
        Tests.check(suspended.cancelID == original.id && suspended.start == nil, "ambiguous or unreadable scan withdraws actionable request")
        Tests.check(unstable.resolve(id: original.id, outcome: .allow, currentCard: "a", eligible: true, now: 2) == nil, "decision while scan was suspended cannot execute")
        let resumed = unstable.observe(card: "a", reliable: true, enabled: true, now: 3).start!
        Tests.check(resumed.id != original.id, "same card after window restoration receives a new generation")
        let changed = unstable.observe(card: "changed", reliable: true, enabled: true, now: 4)
        Tests.check(changed.cancelID == resumed.id && changed.start?.card == "changed", "changed command replaces request instead of inheriting approval")
        Tests.check(unstable.resolve(id: changed.start!.id, outcome: .allow, currentCard: "changed", eligible: false, now: 5) == nil, "failed final AX validation cannot be overridden by explicit allow")
        let safe = unstable.observe(card: "changed", reliable: true, enabled: true, now: 7).start!
        let pause = unstable.observe(card: "changed", reliable: true, enabled: false, now: 8)
        Tests.check(pause.cancelID == safe.id && pause.start == nil, "pause cancels current generation")
        Tests.check(unstable.observe(card: "changed", reliable: true, enabled: false, now: 1000).start == nil, "pause stops all retry and renewal")
        let active = unstable.observe(card: "changed", reliable: true, enabled: true, now: 1001).start!
        Tests.check(unstable.requestRedisplay(now: 1002) == active.id, "manual redisplay retires the previous request")
        Tests.check(unstable.observe(card: "changed", reliable: true, enabled: true, now: 1002).start != nil, "manual redisplay never approves, only opens a fresh request")
        let gone = unstable.observe(card: nil, reliable: true, enabled: true, now: 1003)
        Tests.check(gone.cancelID != nil && unstable.phase == "idle", "disappeared native card clears pending state")

        Tests.check(RelayClock.now.isFinite && RelayClock.now > 0, "continuous clock is finite and usable")
        var offline = ApprovalRelay<String>()
        var moment = 0.0
        var capped = true
        for _ in 0..<20 {
            let started = offline.observe(card: "offline", reliable: true, enabled: true, now: moment).start!
            _ = offline.resolve(id: started.id, outcome: .unavailable, currentCard: "offline", eligible: true, now: moment + 0.1)
            let delay = offline.retryDelay(now: moment + 0.1)
            capped = capped && delay >= 2 && delay <= 30
            moment = offline.retryAt
        }
        Tests.check(capped, "extended outage backs off but never exceeds thirty seconds")
        var sleeping = ApprovalRelay<String>()
        let beforeSleep = sleeping.observe(card: "sleep", reliable: true, enabled: true, now: 1).start!
        Tests.check(sleeping.resolve(id: beforeSleep.id, outcome: .allow, currentCard: "sleep", eligible: true, now: 3601) == nil, "reply after sleep cannot use an expired pre-sleep lease")
        Tests.check(sleeping.observe(card: "sleep", reliable: true, enabled: true, now: 3603).start != nil, "native approval remains redisplayable after waking")
        var edge = ApprovalRelay<String>()
        let old = edge.observe(card: "a", reliable: true, enabled: true, now: 0).start!
        Tests.check(edge.resolve(id: old.id, outcome: .allow, currentCard: "a", eligible: true, now: 90) == nil, "exact lease boundary rejects stale consent")
        Tests.check(edge.observe(card: "a", reliable: true, enabled: true, now: 92).start != nil, "timed out reply does not permanently suppress card")
        let requestA = IslandProtocol.request(id: first.id, content: "printf test", windowLabel: "test", rejectLabel: "Skip")
        let requestB = IslandProtocol.request(id: second.id, content: "printf test", windowLabel: "test", rejectLabel: "Skip")
        Tests.check(requestA["sessionKey"] as? String != requestB["sessionKey"] as? String, "old generation cleanup cannot end the new generation session")
    }
}
