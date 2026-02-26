import Foundation

public final class OverlaySyncService {
    enum OverlaySyncError: Error {
        case invalidResponse
    }

    public struct OverlayTriggerPayload: Decodable {
        public let type: String
        public let triggerID: String
        public let message: String
        public let initiatedByPlatform: String?
        public let initiatedByDeviceID: String?

        enum CodingKeys: String, CodingKey {
            case type
            case triggerID = "trigger_id"
            case message
            case initiatedByPlatform = "initiated_by_platform"
            case initiatedByDeviceID = "initiated_by_device_id"
        }
    }

    private let baseURL: URL
    private let session: URLSession
    private let onOverlayTrigger: (OverlayTriggerPayload) -> Void
    private var listenerTask: Task<Void, Never>?

    public init(
        baseURL: URL,
        session: URLSession = .shared,
        onOverlayTrigger: @escaping (OverlayTriggerPayload) -> Void
    ) {
        self.baseURL = baseURL
        self.session = session
        self.onOverlayTrigger = onOverlayTrigger
    }

    public func start(deviceID: String) {
        guard listenerTask == nil else { return }
        Self.logSyncEvent("listener start device_id=\(deviceID)")
        listenerTask = Task { [weak self] in
            await self?.runListenLoop(deviceID: deviceID)
        }
    }

    public func stop() {
        listenerTask?.cancel()
        listenerTask = nil
    }

    private func runListenLoop(deviceID: String) async {
        var retryDelayNs: UInt64 = 1_000_000_000
        while !Task.isCancelled {
            do {
                Self.logSyncEvent("connecting stream device_id=\(deviceID)")
                try await consumeStream(deviceID: deviceID)
                retryDelayNs = 1_000_000_000
            } catch {
                Self.logSyncEvent("stream error: \(String(describing: error))")
                guard !Task.isCancelled else { return }
                try? await Task.sleep(nanoseconds: retryDelayNs)
                retryDelayNs = min(retryDelayNs * 2, 15_000_000_000)
            }
        }
    }

    private func consumeStream(deviceID: String) async throws {
        let endpoint = baseURL.appendingPathComponent("v1/stream")
        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
            throw OverlaySyncError.invalidResponse
        }
        components.queryItems = [URLQueryItem(name: "device_id", value: deviceID)]
        guard let url = components.url else {
            throw OverlaySyncError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")

        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw OverlaySyncError.invalidResponse
        }
        Self.logSyncEvent("stream connected status=\(http.statusCode)")

        var currentEvent = "message"
        var dataLines: [String] = []
        for try await line in bytes.lines {
            if Task.isCancelled {
                return
            }
            let normalized = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if normalized.hasPrefix("event:") {
                currentEvent = String(normalized.dropFirst("event:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            } else if normalized.hasPrefix("data:") {
                let value = String(normalized.dropFirst("data:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                dataLines.append(value)
            } else if normalized.isEmpty {
                handleEvent(name: currentEvent, data: dataLines.joined(separator: "\n"))
                currentEvent = "message"
                dataLines.removeAll(keepingCapacity: true)
            }
        }
    }

    private func handleEvent(name: String, data: String) {
        guard let payload = Self.parseOverlayTriggerEvent(name: name, data: data) else { return }
        Self.logSyncEvent(
            "received trigger_id=\(payload.triggerID) " +
            "from=\(payload.initiatedByPlatform ?? "unknown")/\(payload.initiatedByDeviceID ?? "unknown")"
        )
        print(
            "overlay_trigger received trigger_id=\(payload.triggerID) " +
            "from=\(payload.initiatedByPlatform ?? "unknown")/\(payload.initiatedByDeviceID ?? "unknown")"
        )
        onOverlayTrigger(payload)
    }

    static func parseOverlayTriggerEvent(name: String, data: String) -> OverlayTriggerPayload? {
        guard name == "overlay_trigger" else { return nil }
        guard let payloadData = data.data(using: .utf8) else { return nil }
        guard let payload = try? JSONDecoder().decode(OverlayTriggerPayload.self, from: payloadData) else { return nil }
        guard payload.type == "overlay_trigger" else { return nil }
        return payload
    }

    private static func logSyncEvent(_ message: String) {
        let line = "\(Date()): \(message)\n"
        let url = URL(fileURLWithPath: "/tmp/brotrainer-sync-events.log")
        let data = Data(line.utf8)
        if FileManager.default.fileExists(atPath: url.path),
           let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url)
        }
    }
}
