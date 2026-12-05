import Foundation
import Darwin

final class CancellationToken: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    func cancel() { lock.lock(); cancelled = true; lock.unlock() }
    var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return cancelled }
}

enum IslandClient {
    static func exchange(_ message: [String: Any], timeout: TimeInterval, token: CancellationToken,
                         socketPath: String = BridgeEnvironment.socketPath) throws -> Data {
        var address = sockaddr_un()
        let encodedPath = Array(socketPath.utf8) + [UInt8(0)]
        guard socketPath.hasPrefix("/"), !socketPath.contains("\0"),
              encodedPath.count <= MemoryLayout.size(ofValue: address.sun_path),
              timeout.isFinite, timeout > 0 else { throw BridgeFailure.untrustedSocket }
        var info = stat()
        guard lstat(socketPath, &info) == 0, info.st_uid == getuid(), (info.st_mode & S_IFMT) == S_IFSOCK else {
            throw BridgeFailure.untrustedSocket
        }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw BridgeFailure.disconnected }
        defer { close(fd) }
        guard fcntl(fd, F_SETFL, O_NONBLOCK) != -1 else { throw BridgeFailure.disconnected }
        var noSignal: Int32 = 1
        guard setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout<Int32>.size)) == 0 else { throw BridgeFailure.disconnected }
        let deadline = RelayClock.now + timeout
        address.sun_family = sa_family_t(AF_UNIX)
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        withUnsafeMutableBytes(of: &address.sun_path) { storage in
            storage.copyBytes(from: encodedPath)
        }
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard connected == 0 || errno == EINPROGRESS else { throw BridgeFailure.disconnected }
        try wait(fd, events: Int16(POLLOUT), deadline: deadline, token: token)
        var error: Int32 = 0
        var length = socklen_t(MemoryLayout<Int32>.size)
        guard getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &length) == 0, error == 0 else { throw BridgeFailure.disconnected }
        var uid: uid_t = 0
        var gid: gid_t = 0
        guard getpeereid(fd, &uid, &gid) == 0, uid == getuid() else { throw BridgeFailure.untrustedSocket }
        let data = try JSONSerialization.data(withJSONObject: message)
        var offset = 0
        while offset < data.count {
            try wait(fd, events: Int16(POLLOUT), deadline: deadline, token: token)
            let count = data.withUnsafeBytes { send(fd, $0.baseAddress!.advanced(by: offset), data.count - offset, 0) }
            if count < 0 && (errno == EAGAIN || errno == EINTR) { continue }
            guard count > 0 else { throw BridgeFailure.disconnected }
            offset += count
        }
        guard shutdown(fd, SHUT_WR) == 0 else { throw BridgeFailure.disconnected }
        var result = Data()
        var buffer = [UInt8](repeating: 0, count: 8192)
        while true {
            try wait(fd, events: Int16(POLLIN), deadline: deadline, token: token)
            let count = recv(fd, &buffer, buffer.count, 0)
            if count == 0 { break }
            if count < 0 && (errno == EAGAIN || errno == EINTR) { continue }
            guard count > 0 else { throw BridgeFailure.disconnected }
            result.append(contentsOf: buffer.prefix(count))
            guard result.count <= 262144 else { throw BridgeFailure.responseTooLarge }
        }
        guard !token.isCancelled, RelayClock.now < deadline else { throw BridgeFailure.expired }
        guard !result.isEmpty else { throw BridgeFailure.invalidResponse }
        return result
    }

    private static func wait(_ fd: Int32, events: Int16, deadline: TimeInterval, token: CancellationToken) throws {
        while true {
            guard !token.isCancelled, RelayClock.now < deadline else { throw BridgeFailure.expired }
            var item = pollfd(fd: fd, events: events, revents: 0)
            let count = poll(&item, 1, 100)
            if count < 0 && errno == EINTR { continue }
            guard count >= 0, item.revents & Int16(POLLNVAL | POLLERR) == 0 else { throw BridgeFailure.disconnected }
            if count > 0 && item.revents & (events | Int16(POLLHUP)) != 0 { return }
        }
    }

    static func finish(_ request: [String: Any]) {
        var message = request
        message["id"] = UUID().uuidString
        message["eventType"] = "SessionEnd"
        message["expectsResponse"] = false
        message["status"] = ["kind": "completed"]
        message.removeValue(forKey: "intervention")
        _ = try? exchange(message, timeout: 2, token: CancellationToken())
    }
}
