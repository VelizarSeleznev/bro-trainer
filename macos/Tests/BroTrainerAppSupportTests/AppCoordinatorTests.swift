import XCTest
@testable import BroTrainerAppSupport
@testable import BroTrainerCore

final class AppCoordinatorTests: XCTestCase {
    func testTriggersInterventionAfterThreshold() async {
        let clock = TestClock(now: makeDate("2026-02-25T10:00:00Z"))
        let provider = TestActivityProvider(bundleID: "com.google.Chrome")
        let presenter = TestPresenter()
        let client = TestStatusClient()

        let coordinator = AppCoordinator(
            config: RuleConfig(thresholdMinutes: 1, cooldownMinutes: 20),
            policy: DistractingAppPolicy(blockedBundleIDs: ["com.google.Chrome"]),
            provider: provider,
            presenter: presenter,
            statusClient: client,
            clock: clock
        )

        await coordinator.tick()
        clock.advance(seconds: 65)
        await coordinator.tick()

        XCTAssertEqual(presenter.showCalls, 1)
        XCTAssertTrue(presenter.lastMessage?.contains("BRO TEBE") ?? false)
    }

    func testMarkDoneHidesInterventionAndSetsDoneState() async {
        let clock = TestClock(now: makeDate("2026-02-25T10:00:00Z"))
        let provider = TestActivityProvider(bundleID: "com.google.Chrome")
        let presenter = TestPresenter()
        let client = TestStatusClient()
        client.markDoneResponse = DailyStatus(
            date: "2026-02-25",
            workoutDoneAt: "2026-02-25T10:01:00Z",
            doneSource: "macos",
            snoozedUntil: nil
        )

        let coordinator = AppCoordinator(
            config: RuleConfig(thresholdMinutes: 1, cooldownMinutes: 20),
            policy: DistractingAppPolicy(blockedBundleIDs: ["com.google.Chrome"]),
            provider: provider,
            presenter: presenter,
            statusClient: client,
            clock: clock
        )

        await coordinator.tick()
        clock.advance(seconds: 65)
        await coordinator.tick()
        await coordinator.handleMarkDone()

        let state = await coordinator.debugState()
        XCTAssertTrue(state.workoutDone)
        XCTAssertEqual(presenter.hideCalls, 1)
        XCTAssertEqual(client.markDoneDates, ["2026-02-25"])
    }

    func testSnoozeSuppressesInterventionUntilExpiry() async {
        let clock = TestClock(now: makeDate("2026-02-25T10:00:00Z"))
        let provider = TestActivityProvider(bundleID: "com.google.Chrome")
        let presenter = TestPresenter()
        let client = TestStatusClient()
        client.snoozeResponse = DailyStatus(
            date: "2026-02-25",
            workoutDoneAt: nil,
            doneSource: nil,
            snoozedUntil: "2026-02-25T10:20:00.000Z"
        )

        let coordinator = AppCoordinator(
            config: RuleConfig(thresholdMinutes: 1, cooldownMinutes: 20),
            policy: DistractingAppPolicy(blockedBundleIDs: ["com.google.Chrome"]),
            provider: provider,
            presenter: presenter,
            statusClient: client,
            clock: clock
        )

        await coordinator.tick()
        clock.advance(seconds: 65)
        await coordinator.tick()
        await coordinator.handleSnooze(minutes: 15)

        clock.advance(seconds: 60)
        await coordinator.tick()

        let state = await coordinator.debugState()
        XCTAssertTrue(state.inCooldown)
        XCTAssertEqual(presenter.showCalls, 1)
        XCTAssertEqual(client.snoozeRequests.count, 1)
        XCTAssertEqual(client.snoozeRequests.first?.0, "2026-02-25")
        XCTAssertEqual(client.snoozeRequests.first?.1, 15)
    }

    func testDayRolloverResetsDailyState() async {
        let clock = TestClock(now: makeDate("2026-02-25T23:57:00Z"))
        let provider = TestActivityProvider(bundleID: "com.google.Chrome")
        let presenter = TestPresenter()
        let client = TestStatusClient()

        let coordinator = AppCoordinator(
            config: RuleConfig(thresholdMinutes: 1, cooldownMinutes: 20),
            policy: DistractingAppPolicy(blockedBundleIDs: ["com.google.Chrome"]),
            provider: provider,
            presenter: presenter,
            statusClient: client,
            clock: clock
        )

        await coordinator.tick()
        clock.advance(seconds: 120)
        await coordinator.tick()
        let beforeRollover = await coordinator.debugState()
        XCTAssertEqual(beforeRollover.distractingMinutes, 2)

        clock.set(now: makeDate("2026-02-26T00:01:00Z"))
        await coordinator.tick()

        let state = await coordinator.debugState()
        XCTAssertEqual(state.trackedDate, "2026-02-26")
        XCTAssertEqual(state.distractingMinutes, 0)
    }

    func testRemoteOverlayTriggerShowsIntervention() async {
        let clock = TestClock(now: makeDate("2026-02-25T10:00:00Z"))
        let provider = TestActivityProvider(bundleID: nil)
        let presenter = TestPresenter()
        let client = TestStatusClient()

        let coordinator = AppCoordinator(
            config: RuleConfig(thresholdMinutes: 1, cooldownMinutes: 20),
            policy: DistractingAppPolicy(blockedBundleIDs: []),
            provider: provider,
            presenter: presenter,
            statusClient: client,
            clock: clock
        )

        await coordinator.handleRemoteOverlayTrigger(message: "BRO, TEBE NADO TRENIROVATSYA")

        XCTAssertEqual(presenter.showCalls, 1)
        XCTAssertEqual(presenter.lastMessage, "BRO, TEBE NADO TRENIROVATSYA")
    }

    private func makeDate(_ iso: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: iso)!
    }
}

private final class TestClock: Clock {
    var now: Date

    init(now: Date) {
        self.now = now
    }

    func advance(seconds: TimeInterval) {
        now = now.addingTimeInterval(seconds)
    }

    func set(now: Date) {
        self.now = now
    }
}

private final class TestActivityProvider: ActivityProvider {
    var bundleID: String?

    init(bundleID: String?) {
        self.bundleID = bundleID
    }

    func currentBundleID() -> String? {
        bundleID
    }
}

private final class TestPresenter: InterventionPresenter {
    private(set) var showCalls = 0
    private(set) var hideCalls = 0
    private(set) var lastMessage: String?

    func show(message: String) {
        showCalls += 1
        lastMessage = message
    }

    func hide() {
        hideCalls += 1
    }
}

private final class TestStatusClient: DailyStatusSyncing {
    var fetchResponse = DailyStatus(date: "2026-02-25", workoutDoneAt: nil, doneSource: nil, snoozedUntil: nil)
    var markDoneResponse = DailyStatus(date: "2026-02-25", workoutDoneAt: "2026-02-25T10:00:00Z", doneSource: "macos", snoozedUntil: nil)
    var snoozeResponse = DailyStatus(date: "2026-02-25", workoutDoneAt: nil, doneSource: nil, snoozedUntil: "2026-02-25T10:15:00.000Z")

    private(set) var markDoneDates: [String] = []
    private(set) var snoozeRequests: [(String, Int)] = []

    func fetchStatus(date: String) async throws -> DailyStatus {
        fetchResponse
    }

    func markDone(date: String) async throws -> DailyStatus {
        markDoneDates.append(date)
        return markDoneResponse
    }

    func snooze(date: String, minutes: Int) async throws -> DailyStatus {
        snoozeRequests.append((date, minutes))
        return snoozeResponse
    }
}
