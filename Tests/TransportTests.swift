import Foundation
import Darwin

private final class FixtureServer: @unchecked Sendable {
    let path: String
    let fd: Int32
    let done = DispatchSemaphore(value: 0)

    init(body: Data, delay: TimeInterval = 0) throws {
        path = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("build/s-" + String(UUID().uuidString.prefix(6))).path
        fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw BridgeFailure.disconnected }
        var address = sockaddr_un()
        let encoded = Array(path.utf8) + [UInt8(0)]
        guard encoded.count <= MemoryLayout.size(ofValue: address.sun_path) else {
            close(fd)
            throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "Test workspace path is too long for AF_UNIX; use a shorter checkout path."])
        }
        address.sun_family = sa_family_t(AF_UNIX)
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: encoded) }
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard bound == 0, listen(fd, 1) == 0 else { close(fd); throw BridgeFailure.disconnected }
        _ = chmod(path, 0o600)
        DispatchQueue.global().async { [self] in
            defer { done.signal() }
            var waiting = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            guard poll(&waiting, 1, 3000) > 0 else { return }
            let client = accept(fd, nil, nil)
            guard client >= 0 else { return }
            defer { close(client) }
            var signal: Int32 = 1
            _ = setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &signal, socklen_t(MemoryLayout<Int32>.size))
            var limit = timeval(tv_sec: 2, tv_usec: 0)
            _ = setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &limit, socklen_t(MemoryLayout<timeval>.size))
            var buffer = [UInt8](repeating: 0, count: 8192)
            var request = Data()
            while true {
                let count = recv(client, &buffer, buffer.count, 0)
                if count < 0 { return }
                if count == 0 { break }
                request.append(contentsOf: buffer.prefix(count))
                if request.count > 262144 { return }
            }
            guard (try? JSONSerialization.jsonObject(with: request)) is [String: Any] else { return }
            if delay > 0 { Thread.sleep(forTimeInterval: delay) }
            var offset = 0
            while offset < body.count {
                let count = body.withUnsafeBytes { send(client, $0.baseAddress!.advanced(by: offset), body.count - offset, 0) }
                if count <= 0 { break }
                offset += count
            }
        }
    }

    func stop() {
        _ = done.wait(timeout: .now() + 4)
        close(fd)
        unlink(path)
    }
}

enum TransportTests {
    static func run() throws {
        let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("build/lease-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        var first = try InstanceLease.acquire(directory: directory)
        Tests.check(first != nil, "first instance acquires private lock")
        Tests.check(try InstanceLease.acquire(directory: directory) == nil, "second instance cannot acquire or overwrite owner status")
        first = nil
        let replacement = try InstanceLease.acquire(directory: directory)
        Tests.check(replacement != nil, "lock released when owner exits")
        withExtendedLifetime(replacement) {}
        let id = UUID()
        let request = IslandProtocol.request(id: id, content: "printf SAFE_TEST", windowLabel: "test", rejectLabel: "Skip")
        for choice in ["approve", "deny"] {
            let body = try JSONSerialization.data(withJSONObject: ["requestID": id.uuidString, "decision": [choice: [:]]])
            let server = try FixtureServer(body: body)
            defer { server.stop() }
            let result = try IslandClient.exchange(request, timeout: 2, token: CancellationToken(), socketPath: server.path)
            let decision = try IslandProtocol.decision(result, expected: id)
            Tests.check(decision == (choice == "approve" ? .allow : .deny), "mock socket roundtrip: \(choice)")
        }
        for body in [Data(), Data(repeating: 65, count: 270000)] {
            let server = try FixtureServer(body: body)
            defer { server.stop() }
            do {
                _ = try IslandClient.exchange(request, timeout: 2, token: CancellationToken(), socketPath: server.path)
                Tests.check(false, "invalid transport response accepted")
            } catch { Tests.check(true, "empty or oversized socket response rejected") }
        }
        let slow = try FixtureServer(body: Data("{}".utf8), delay: 0.3)
        defer { slow.stop() }
        do {
            _ = try IslandClient.exchange(request, timeout: 0.05, token: CancellationToken(), socketPath: slow.path)
            Tests.check(false, "transport deadline ignored")
        } catch { Tests.check(true, "slow socket fails at deadline") }
        for path in ["relative", "/" + String(repeating: "x", count: 200), "/bad\0path", "/does-not-exist-approval-bridge-test"] {
            do {
                _ = try IslandClient.exchange(request, timeout: 1, token: CancellationToken(), socketPath: path)
                Tests.check(false, "invalid socket accepted")
            } catch { Tests.check(true, "invalid socket address rejected") }
        }
        let server = try FixtureServer(body: Data("{}".utf8))
        defer { server.stop() }
        let cancellation = CancellationToken()
        cancellation.cancel()
        do {
            _ = try IslandClient.exchange(request, timeout: 1, token: cancellation, socketPath: server.path)
            Tests.check(false, "cancelled request used")
        } catch { Tests.check(true, "cancelled transport never returns an approval") }
        let waitingServer = try FixtureServer(body: Data(), delay: 0.3)
        defer { waitingServer.stop() }
        let inFlight = CancellationToken()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.05) { inFlight.cancel() }
        let began = RelayClock.now
        do {
            _ = try IslandClient.exchange(request, timeout: 2, token: inFlight, socketPath: waitingServer.path)
            Tests.check(false, "in-flight cancellation returned data")
        } catch {
            Tests.check(RelayClock.now - began < 1, "card invalidation cancels a pending socket promptly without waiting for lease expiry")
        }
    }
}
