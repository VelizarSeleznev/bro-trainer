import Foundation
import BroTrainerCore

public protocol Clock {
    var now: Date { get }
}

public struct SystemClock: Clock {
    public init() {}
    public var now: Date { Date() }
}

public protocol ActivityProvider {
    func currentBundleID() -> String?
}

public protocol InterventionPresenter: AnyObject {
    func show(message: String)
    func hide()
}

public protocol DailyStatusSyncing {
    func fetchStatus(date: String) async throws -> DailyStatus
    func markDone(date: String) async throws -> DailyStatus
    func snooze(date: String, minutes: Int) async throws -> DailyStatus
}

public struct DistractingAppPolicy {
    public let blockedBundleIDs: Set<String>

    public init(blockedBundleIDs: Set<String>) {
        self.blockedBundleIDs = blockedBundleIDs
    }

    public func isDistracting(bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return blockedBundleIDs.contains(bundleID)
    }

    public static let `default` = DistractingAppPolicy(blockedBundleIDs: [
        "com.google.Chrome",
        "com.apple.Safari",
        "com.tinyspeck.slackmacgap",
        "com.discord.Discord",
        "com.reddit.Reddit"
    ])
}

public actor AppCoordinator {
    private let config: RuleConfig
    private let policy: DistractingAppPolicy
    private let provider: ActivityProvider
    private weak var presenter: InterventionPresenter?
    private let statusClient: DailyStatusSyncing
    private let clock: Clock

    private var distractingSeconds: TimeInterval = 0
    private var lastTickAt: Date?
    private var workoutDone = false
    private var snoozedUntil: Date?
    private var inCooldown = false
    private var interventionVisible = false
    private var forcedIntervention = false
    private var trackedDate: String

    public init(
        config: RuleConfig = RuleConfig(),
        policy: DistractingAppPolicy = .default,
        provider: ActivityProvider,
        presenter: InterventionPresenter,
        statusClient: DailyStatusSyncing,
        clock: Clock = SystemClock()
    ) {
        self.config = config
        self.policy = policy
        self.provider = provider
        self.presenter = presenter
        self.statusClient = statusClient
        self.clock = clock
        self.trackedDate = Self.isoDay(clock.now)
    }

    public func bootstrap() async {
        let today = Self.isoDay(clock.now)
        trackedDate = today
        do {
            let status = try await statusClient.fetchStatus(date: today)
            apply(status: status)
        } catch {
            // Continue local-first if server is unavailable.
        }
    }

    public func tick() async {
        rollDayIfNeeded()

        let now = clock.now
        let currentBundleID = provider.currentBundleID()
        if let lastTickAt {
            let delta = max(0, now.timeIntervalSince(lastTickAt))
            if policy.isDistracting(bundleID: currentBundleID) {
                distractingSeconds += delta
            }
        }
        self.lastTickAt = now

        evaluateIntervention(now: now)
    }

    public func handleMarkDone() async {
        forcedIntervention = false
        let date = trackedDate
        do {
            let status = try await statusClient.markDone(date: date)
            apply(status: status)
        } catch {
            workoutDone = true
            snoozedUntil = nil
            hideInterventionIfNeeded()
        }
    }

    public func handleSnooze(minutes: Int = 15) async {
        forcedIntervention = false
        let date = trackedDate
        do {
            let status = try await statusClient.snooze(date: date, minutes: minutes)
            apply(status: status)
        } catch {
            snoozedUntil = clock.now.addingTimeInterval(Double(minutes * 60))
            hideInterventionIfNeeded()
        }
    }

    public func handleDismiss() {
        forcedIntervention = false
        hideInterventionIfNeeded()
    }

    public func showTestIntervention(message: String) {
        forcedIntervention = true
        interventionVisible = true
        presenter?.show(message: message)
    }

    public func handleRemoteOverlayTrigger(message: String) {
        showTestIntervention(message: message)
    }

    public func debugState() -> DebugState {
        DebugState(
            distractingMinutes: Int(distractingSeconds / 60),
            workoutDone: workoutDone,
            snoozedUntil: snoozedUntil,
            inCooldown: inCooldown,
            trackedDate: trackedDate,
            interventionVisible: interventionVisible
        )
    }

    private func evaluateIntervention(now: Date) {
        if forcedIntervention {
            showInterventionIfNeeded()
            return
        }
        let state = RuleState(
            distractingMinutes: Int(distractingSeconds / 60),
            inCooldown: inCooldown,
            workoutDone: workoutDone,
            snoozedUntil: snoozedUntil,
            now: now
        )

        if RuleEngine.shouldIntervene(config: config, state: state) {
            showInterventionIfNeeded()
        } else {
            hideInterventionIfNeeded()
        }
    }

    private func showInterventionIfNeeded() {
        guard !interventionVisible else { return }
        interventionVisible = true
        presenter?.show(message: "BRO TEBE NADO TRENIROVAT")
    }

    private func hideInterventionIfNeeded() {
        guard interventionVisible else { return }
        interventionVisible = false
        presenter?.hide()
    }

    private func rollDayIfNeeded() {
        let currentDay = Self.isoDay(clock.now)
        guard currentDay != trackedDate else { return }

        trackedDate = currentDay
        distractingSeconds = 0
        workoutDone = false
        snoozedUntil = nil
        inCooldown = false
        forcedIntervention = false
        lastTickAt = nil
        hideInterventionIfNeeded()

        Task {
            await bootstrap()
        }
    }

    private func apply(status: DailyStatus) {
        if status.date != trackedDate {
            trackedDate = status.date
            distractingSeconds = 0
            lastTickAt = nil
        }

        workoutDone = status.workoutDoneAt != nil

        if let snoozeRaw = status.snoozedUntil {
            snoozedUntil = Self.parseServerDate(snoozeRaw)
            inCooldown = (snoozedUntil != nil && clock.now < (snoozedUntil ?? .distantPast))
        } else {
            snoozedUntil = nil
            inCooldown = false
        }

        if (workoutDone || inCooldown) && !forcedIntervention {
            hideInterventionIfNeeded()
        }
    }

    private static func isoDay(_ date: Date) -> String {
        dayFormatter.string(from: date)
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let serverISO8601: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let serverISO8601NoFraction: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static func parseServerDate(_ raw: String) -> Date? {
        if let precise = serverISO8601.date(from: raw) {
            return precise
        }
        return serverISO8601NoFraction.date(from: raw)
    }
}

public struct DebugState {
    public let distractingMinutes: Int
    public let workoutDone: Bool
    public let snoozedUntil: Date?
    public let inCooldown: Bool
    public let trackedDate: String
    public let interventionVisible: Bool
}
