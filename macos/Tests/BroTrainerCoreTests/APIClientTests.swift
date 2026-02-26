import XCTest
@testable import BroTrainerCore

final class APIClientTests: XCTestCase {
    override class func tearDown() {
        MockURLProtocol.reset()
        super.tearDown()
    }

    func testMarkDonePostsPayloadAndDecodesResponse() async throws {
        let session = makeSession { request in
            XCTAssertEqual(request.url?.path, "/v1/daily-status/done")
            XCTAssertEqual(request.httpMethod, "POST")

            let body = try XCTUnwrap(self.requestBodyData(request))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(json["date"] as? String, "2026-02-25")
            XCTAssertEqual(json["source"] as? String, "macos")

            return .ok(
                """
                {"date":"2026-02-25","workout_done_at":"2026-02-25T10:00:00Z","done_source":"macos","snoozed_until":null}
                """
            )
        }

        let client = APIClient(baseURL: URL(string: "http://example.test")!, session: session)
        let status = try await client.markDone(date: "2026-02-25")

        XCTAssertEqual(status.date, "2026-02-25")
        XCTAssertEqual(status.doneSource, "macos")
        XCTAssertNotNil(status.workoutDoneAt)
        XCTAssertNil(status.snoozedUntil)
    }

    func testFetchStatusBuildsQueryAndDecodesResponse() async throws {
        let session = makeSession { request in
            XCTAssertEqual(request.url?.path, "/v1/daily-status")
            XCTAssertEqual(URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems?.first?.name, "date")
            XCTAssertEqual(URLComponents(url: try XCTUnwrap(request.url), resolvingAgainstBaseURL: false)?.queryItems?.first?.value, "2026-02-25")

            return .ok(
                """
                {"date":"2026-02-25","workout_done_at":null,"done_source":null,"snoozed_until":"2026-02-25T11:00:00.000Z"}
                """
            )
        }

        let client = APIClient(baseURL: URL(string: "http://example.test")!, session: session)
        let status = try await client.fetchStatus(date: "2026-02-25")

        XCTAssertEqual(status.date, "2026-02-25")
        XCTAssertEqual(status.snoozedUntil, "2026-02-25T11:00:00.000Z")
    }

    func testHTTPErrorBubblesAsStatusError() async {
        let session = makeSession { _ in
            .response(status: 503, body: "{}")
        }

        let client = APIClient(baseURL: URL(string: "http://example.test")!, session: session)

        do {
            _ = try await client.markDone(date: "2026-02-25")
            XCTFail("Expected http status error")
        } catch let error as APIClientError {
            XCTAssertEqual(error, .httpStatus(503))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testBroadcastTestOverlayPostsPayloadAndDecodesAck() async throws {
        let session = makeSession { request in
            XCTAssertEqual(request.url?.path, "/v1/interventions/broadcast-test")
            XCTAssertEqual(request.httpMethod, "POST")

            let body = try XCTUnwrap(self.requestBodyData(request))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
            XCTAssertEqual(json["device_id"] as? String, "macos-device-1")
            XCTAssertEqual(json["platform"] as? String, "macos")

            return .ok("{\"ok\":true,\"trigger_id\":\"trigger-123\"}")
        }

        let client = APIClient(baseURL: URL(string: "http://example.test")!, session: session)
        let response = try await client.broadcastTestOverlay(deviceID: "macos-device-1")

        XCTAssertEqual(response, BroadcastTriggerAck(ok: true, triggerID: "trigger-123"))
    }

    func testFetchLatestBroadcastTestEventDecodesPayload() async throws {
        let session = makeSession { request in
            XCTAssertEqual(request.url?.path, "/v1/interventions/broadcast-test/latest")
            XCTAssertEqual(request.httpMethod, "GET")
            return .ok(
                """
                {"event":{"id":42,"device_id":"android-1","triggered_at":"2026-02-26T12:00:00Z"}}
                """
            )
        }

        let client = APIClient(baseURL: URL(string: "http://example.test")!, session: session)
        let response = try await client.fetchLatestBroadcastTestEvent()

        XCTAssertEqual(response.event?.id, 42)
        XCTAssertEqual(response.event?.deviceID, "android-1")
    }

    private func makeSession(handler: @escaping (URLRequest) throws -> MockURLProtocol.Response) -> URLSession {
        let token = UUID().uuidString
        MockURLProtocol.register(token: token, handler: handler)
        let config = URLSessionConfiguration.ephemeral
        config.httpAdditionalHeaders = ["X-Mock-Token": token]
        config.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: config)
    }

    private func requestBodyData(_ request: URLRequest) -> Data? {
        if let body = request.httpBody {
            return body
        }

        guard let stream = request.httpBodyStream else { return nil }

        stream.open()
        defer { stream.close() }

        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count > 0 {
                data.append(buffer, count: count)
            } else {
                break
            }
        }
        return data.isEmpty ? nil : data
    }
}

private final class MockURLProtocol: URLProtocol {
    enum Response {
        case ok(String)
        case response(status: Int, body: String)
    }

    private static var handlersByToken: [String: (URLRequest) throws -> Response] = [:]
    private static let lock = NSLock()

    static func register(token: String, handler: @escaping (URLRequest) throws -> Response) {
        lock.lock()
        handlersByToken[token] = handler
        lock.unlock()
    }

    static func reset() {
        lock.lock()
        handlersByToken.removeAll()
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        do {
            guard
                let token = request.value(forHTTPHeaderField: "X-Mock-Token"),
                let handler = MockURLProtocol.handler(for: token)
            else {
                throw URLError(.badServerResponse)
            }
            let result = try handler(request)
            let (statusCode, body): (Int, String) = {
                switch result {
                case .ok(let body):
                    return (200, body)
                case .response(let status, let body):
                    return (status, body)
                }
            }()

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: statusCode,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private static func handler(for token: String) -> ((URLRequest) throws -> Response)? {
        lock.lock()
        defer { lock.unlock() }
        return handlersByToken[token]
    }
}
