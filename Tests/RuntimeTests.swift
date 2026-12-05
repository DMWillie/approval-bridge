import Foundation

private final class FakeLoginService: LoginItemService {
    var state: LoginItemState = .notRegistered
    var registerCalls = 0
    var unregisterCalls = 0
    var registrationError: Error?
    var unregistrationError: Error?

    func register() throws {
        registerCalls += 1
        if let error = registrationError { throw error }
        state = .enabled
    }

    func unregister() throws {
        unregisterCalls += 1
        if let error = unregistrationError { throw error }
        state = .notRegistered
    }
}

private final class MemoryPreferences: PreferencesStore {
    var values: [String: Any] = [:]
    func object(forKey key: String) -> Any? { values[key] }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
}

enum RuntimeTests {
    static func run() throws {
        let defaults = MemoryPreferences()
        let preferences = MonitoringPreferences(defaults: defaults)
        Tests.check(!preferences.requested, "fresh installation never opts into monitoring silently")
        Tests.check(!preferences.active(accessibilityTrusted: true), "AX permission alone never starts monitoring")
        preferences.setRequested(true)
        Tests.check(preferences.requested, "explicit monitoring choice saved")
        let relaunched = MonitoringPreferences(defaults: defaults)
        Tests.check(relaunched.requested, "new preferences instance restores enabled choice")
        Tests.check(relaunched.active(accessibilityTrusted: true), "saved enable plus real permission activates monitoring")
        Tests.check(!relaunched.active(accessibilityTrusted: false), "saved enable never bypasses revoked AX permission")
        Tests.check(relaunched.requested, "permission loss does not erase saved user preference")
        preferences.setRequested(false)
        Tests.check(!MonitoringPreferences(defaults: defaults).requested, "pause persists into next launch")
        Tests.check(!preferences.active(accessibilityTrusted: true), "paused monitor remains inactive with AX permission")
        for invalid: Any in ["true", 1, ["enabled": true], [true]] {
            defaults.set(invalid, forKey: MonitoringPreferences.key)
            Tests.check(!preferences.requested, "malformed non-boolean preference cannot enable monitoring")
        }
        defaults.set(nil, forKey: MonitoringPreferences.key)
        Tests.check(!preferences.requested, "removed preference defaults to paused")
        defaults.set("keep", forKey: "unrelatedPreference")
        preferences.setRequested(true)
        Tests.check(defaults.object(forKey: "unrelatedPreference") as? String == "keep", "unrelated preferences preserved")
        Tests.check(!defaults.values.keys.contains("decision"), "no approval decisions persisted")

        let normal = StartupOptions(arguments: ["app"])
        Tests.check(!normal.showStatus, "normal and login startup default to hidden window")
        Tests.check(!normal.enableLogin, "normal startup does not re-register a user-disabled login item")
        Tests.check(!normal.enableMonitoring, "normal startup does not overwrite saved pause")
        let explicit = StartupOptions(arguments: ["app", "--enable-monitoring", "--enable-login", "--show-status"])
        Tests.check(explicit.showStatus && explicit.enableLogin && explicit.enableMonitoring, "explicit installer options recognized")
        let unrelated = StartupOptions(arguments: ["app", "--something-else"])
        Tests.check(!unrelated.showStatus && !unrelated.enableLogin && !unrelated.enableMonitoring, "unknown arguments cannot enable anything")

        let service = FakeLoginService()
        let controller = LoginItemController(service: service)
        try controller.enable()
        Tests.check(service.registerCalls == 1 && controller.state == .enabled, "register main login item once")
        try controller.enable()
        Tests.check(service.registerCalls == 1, "already enabled registration is idempotent")
        service.state = .requiresApproval
        try controller.enable()
        Tests.check(service.registerCalls == 1 && controller.state == .requiresApproval, "pending or revoked consent is not overwritten")
        try controller.disable()
        Tests.check(service.unregisterCalls == 1 && controller.state == .notRegistered, "user can disable even when system approval pending")
        try controller.disable()
        Tests.check(service.unregisterCalls == 1, "already disabled unregister is idempotent")
        service.registrationError = NSError(domain: "test", code: 9)
        do { try controller.enable(); Tests.check(false, "registration error must propagate") }
        catch { Tests.check(controller.state == .notRegistered, "failed registration is not reported as enabled") }
        service.registrationError = nil
        service.state = .unknown
        do { try controller.enable(); Tests.check(false, "unknown status must not register") }
        catch { Tests.check(service.registerCalls == 2, "unknown state fails without changing registration") }
        do { try controller.disable(); Tests.check(false, "unknown status must not unregister") }
        catch { Tests.check(service.unregisterCalls == 1, "unknown state fails without changing unregistration") }
        service.state = .enabled
        service.unregistrationError = NSError(domain: "test", code: 10)
        do { try controller.disable(); Tests.check(false, "unregistration error must propagate") }
        catch { Tests.check(controller.state == .enabled, "failed unregister retains actual enabled state") }
        service.unregistrationError = nil
        service.state = .notFound
        try controller.disable()
        Tests.check(service.unregisterCalls == 2, "missing item does not issue needless unregister")
    }
}
