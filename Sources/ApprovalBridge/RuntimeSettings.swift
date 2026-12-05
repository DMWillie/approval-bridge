import Foundation
import CoreFoundation
import ServiceManagement

protocol PreferencesStore {
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: PreferencesStore {}

final class MonitoringPreferences {
    static let key = "monitoringRequested"
    private let defaults: PreferencesStore

    init(defaults: PreferencesStore = UserDefaults.standard) { self.defaults = defaults }

    var requested: Bool {
        guard let value = defaults.object(forKey: Self.key) as? NSNumber,
              CFGetTypeID(value) == CFBooleanGetTypeID() else { return false }
        return value.boolValue
    }

    func setRequested(_ enabled: Bool) {
        defaults.set(enabled, forKey: Self.key)
    }

    func active(accessibilityTrusted: Bool) -> Bool {
        requested && accessibilityTrusted
    }
}

struct StartupOptions {
    let showStatus: Bool
    let enableMonitoring: Bool
    let enableLogin: Bool

    init(arguments: [String]) {
        showStatus = arguments.contains("--show-status")
        enableMonitoring = arguments.contains("--enable-monitoring")
        enableLogin = arguments.contains("--enable-login")
    }
}

enum LoginItemState: String {
    case notRegistered, enabled, requiresApproval, notFound, unknown
}

protocol LoginItemService {
    var state: LoginItemState { get }
    func register() throws
    func unregister() throws
}

struct SystemLoginItemService: LoginItemService {
    var state: LoginItemState {
        switch SMAppService.mainApp.status {
        case .notRegistered: return .notRegistered
        case .enabled: return .enabled
        case .requiresApproval: return .requiresApproval
        case .notFound: return .notFound
        @unknown default: return .unknown
        }
    }
    func register() throws { try SMAppService.mainApp.register() }
    func unregister() throws { try SMAppService.mainApp.unregister() }
}

final class LoginItemController {
    private let service: LoginItemService
    init(service: LoginItemService = SystemLoginItemService()) { self.service = service }
    var state: LoginItemState { service.state }

    func enable() throws {
        switch service.state {
        case .enabled, .requiresApproval: return
        case .notRegistered, .notFound: try service.register()
        case .unknown: throw NSError(domain: "CursorPingNativeBridge", code: 1,
                                     userInfo: [NSLocalizedDescriptionKey: "无法识别系统登录项状态，未修改注册。"])
        }
    }

    func disable() throws {
        switch service.state {
        case .notRegistered, .notFound: return
        case .enabled, .requiresApproval: try service.unregister()
        case .unknown: throw NSError(domain: "CursorPingNativeBridge", code: 2,
                                     userInfo: [NSLocalizedDescriptionKey: "无法识别系统登录项状态，请在系统设置中停用。"])
        }
    }
}
