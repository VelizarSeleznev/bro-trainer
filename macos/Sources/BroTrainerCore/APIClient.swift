import Foundation

public struct DailyStatus: Codable {
    public let date: String
    public let workoutDoneAt: String?
    public let doneSource: String?
    public let snoozedUntil: String?

    enum CodingKeys: String, CodingKey {
        case date
        case workoutDoneAt = "workout_done_at"
        case doneSource = "done_source"
        case snoozedUntil = "snoozed_until"
    }
}

public struct BroadcastTriggerAck: Codable, Equatable {
    public let ok: Bool
    public let triggerID: String

    enum CodingKeys: String, CodingKey {
        case ok
        case triggerID = "trigger_id"
    }
}

public struct BroadcastLatestEvent: Codable, Equatable {
    public let id: Int
    public let deviceID: String
    public let triggeredAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case deviceID = "device_id"
        case triggeredAt = "triggered_at"
    }
}

public struct BroadcastLatestResponse: Codable, Equatable {
    public let event: BroadcastLatestEvent?
}

public final class APIClient {
    private let baseURL: URL
    private let session: URLSession

    public init(baseURL: URL = URL(string: "http://seggver:18080")!, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    public func markDone(source: String = "macos", date: String) async throws -> DailyStatus {
        try await post(path: "/v1/daily-status/done", body: ["date": date, "source": source])
    }

    public func snooze(minutes: Int = 15, source: String = "macos", date: String) async throws -> DailyStatus {
        try await post(path: "/v1/daily-status/snooze", body: ["date": date, "source": source, "minutes": minutes])
    }

    public func fetchStatus(date: String) async throws -> DailyStatus {
        let url = baseURL.appendingPathComponent("v1/daily-status")
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw APIClientError.invalidResponse
        }
        components.queryItems = [URLQueryItem(name: "date", value: date)]
        guard let finalURL = components.url else {
            throw APIClientError.invalidResponse
        }
        let (data, response) = try await session.data(from: finalURL)
        return try decode(data: data, response: response)
    }

    public func broadcastTestOverlay(deviceID: String, platform: String = "macos") async throws -> BroadcastTriggerAck {
        let (data, response) = try await sendPost(
            path: "/v1/interventions/broadcast-test",
            body: ["device_id": deviceID, "platform": platform]
        )
        return try decode(data: data, response: response, as: BroadcastTriggerAck.self)
    }

    public func fetchLatestBroadcastTestEvent() async throws -> BroadcastLatestResponse {
        let url = baseURL.appendingPathComponent("v1/interventions/broadcast-test/latest")
        let (data, response) = try await session.data(from: url)
        return try decode(data: data, response: response, as: BroadcastLatestResponse.self)
    }

    private func post(path: String, body: [String: Any]) async throws -> DailyStatus {
        let (data, response) = try await sendPost(path: path, body: body)
        return try decode(data: data, response: response, as: DailyStatus.self)
    }

    private func sendPost(path: String, body: [String: Any]) async throws -> (Data, URLResponse) {
        let url = baseURL.appendingPathComponent(path)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        return try await session.data(for: request)
    }

    private func decode(data: Data, response: URLResponse) throws -> DailyStatus {
        try decode(data: data, response: response, as: DailyStatus.self)
    }

    private func decode<T: Decodable>(data: Data, response: URLResponse, as type: T.Type) throws -> T {
        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.invalidResponse
        }

        guard (200...299).contains(http.statusCode) else {
            throw APIClientError.httpStatus(http.statusCode)
        }

        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw APIClientError.invalidPayload
        }
    }
}

public enum APIClientError: Error, Equatable {
    case invalidResponse
    case httpStatus(Int)
    case invalidPayload
}
