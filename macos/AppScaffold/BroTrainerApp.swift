import SwiftUI
import AppKit
import BroTrainerCore
import BroTrainerAppSupport

@main
struct BroTrainerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            BroadcastSettingsView(model: BroadcastSettingsModel.shared)
        }
    }
}

@MainActor
final class BroadcastSettingsModel: ObservableObject {
    static let shared = BroadcastSettingsModel()

    @Published var statusText: String = "Ready"
    private var triggerAction: (() async throws -> String)?

    func configure(triggerAction: @escaping () async throws -> String) {
        self.triggerAction = triggerAction
    }

    func triggerBroadcast() async {
        guard let triggerAction else {
            statusText = "Broadcast action is not configured."
            return
        }
        do {
            let triggerID = try await triggerAction()
            statusText = "Broadcast sent. trigger_id=\(triggerID)"
        } catch {
            statusText = "Broadcast failed: \(error)"
        }
    }
}

struct BroadcastSettingsView: View {
    @ObservedObject var model: BroadcastSettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Global Overlay Test")
                .font(.headline)
            Button("Broadcast Test Overlay") {
                Task { await model.triggerBroadcast() }
            }
            Text(model.statusText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 360)
    }
}

final class DeviceIdentityStore {
    static let shared = DeviceIdentityStore()

    private let defaults = UserDefaults.standard
    private let key = "bro_trainer_device_id"

    var deviceID: String {
        if let existing = defaults.string(forKey: key), !existing.isEmpty {
            return existing
        }
        let generated = UUID().uuidString
        defaults.set(generated, forKey: key)
        return generated
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var timer: Timer?
    private var broadcastPollTimer: Timer?
    private let env = ProcessInfo.processInfo.environment

    private lazy var presenter = FullscreenInterventionPresenter(
        imagePath: env["BRO_TRAINER_INTERVENTION_IMAGE"] ?? "/Users/velizard/Downloads/maxresdefault-1.jpg"
    )
    private let activityProvider = FrontmostActivityProvider()

    private var coordinator: AppCoordinator?
    private var overlaySyncService: OverlaySyncService?
    private var lastBroadcastEventID: Int = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        let baseURL = URL(string: ProcessInfo.processInfo.environment["BRO_TRAINER_API_BASE_URL"] ?? "http://seggver:18080")!
        let apiClient = APIClient(baseURL: baseURL)
        let deviceID = DeviceIdentityStore.shared.deviceID

        let coordinator = AppCoordinator(
            config: RuleConfig(thresholdMinutes: 35, cooldownMinutes: 20),
            policy: .default,
            provider: activityProvider,
            presenter: presenter,
            statusClient: apiClient
        )
        self.coordinator = coordinator
        overlaySyncService = OverlaySyncService(baseURL: baseURL) { [weak self] payload in
            guard let self else { return }
            print("showing remote overlay trigger_id=\(payload.triggerID)")
            Task { await self.coordinator?.handleRemoteOverlayTrigger(message: payload.message) }
        }
        overlaySyncService?.start(deviceID: deviceID)

        Task { [weak self] in
            guard let self else { return }
            do {
                let latest = try await apiClient.fetchLatestBroadcastTestEvent()
                self.lastBroadcastEventID = latest.event?.id ?? 0
            } catch {
                self.lastBroadcastEventID = 0
            }
        }

        BroadcastSettingsModel.shared.configure { [weak self] in
            let response = try await apiClient.broadcastTestOverlay(deviceID: deviceID)
            await self?.coordinator?.handleRemoteOverlayTrigger(message: "BRO, TEBE NADO TRENIROVATSYA")
            return response.triggerID
        }

        presenter.onMarkDone = { [weak self] in
            guard let self else { return }
            self.presenter.hide()
            Task { await self.coordinator?.handleMarkDone() }
        }
        presenter.onSnooze = { [weak self] in
            guard let self else { return }
            self.presenter.hide()
            Task { await self.coordinator?.handleSnooze(minutes: 15) }
        }
        presenter.onDismiss = { [weak self] in
            guard let self else { return }
            self.presenter.hide()
            Task { await self.coordinator?.handleDismiss() }
        }

        configureMenuBar()

        Task { await coordinator.bootstrap() }
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { await self.coordinator?.tick() }
        }
        broadcastPollTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task {
                do {
                    let latest = try await apiClient.fetchLatestBroadcastTestEvent()
                    guard let event = latest.event else { return }
                    guard event.id > self.lastBroadcastEventID else { return }
                    self.lastBroadcastEventID = event.id
                    await self.coordinator?.handleRemoteOverlayTrigger(message: "BRO, TEBE NADO TRENIROVATSYA")
                } catch {
                    // Keep SSE as primary path; polling is best-effort fallback.
                }
            }
        }
        scheduleForcedTestPopupIfNeeded()
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
        broadcastPollTimer?.invalidate()
        broadcastPollTimer = nil
        overlaySyncService?.stop()
    }

    @objc private func markDoneNow() {
        Task { await coordinator?.handleMarkDone() }
    }

    @objc private func snoozeNow() {
        Task { await coordinator?.handleSnooze(minutes: 15) }
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }

    private func configureMenuBar() {
        if let button = statusItem.button {
            button.title = "BT"
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Mark Workout Done", action: #selector(markDoneNow), keyEquivalent: "d"))
        menu.addItem(NSMenuItem(title: "Snooze 15 Minutes", action: #selector(snoozeNow), keyEquivalent: "s"))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Bro Trainer", action: #selector(quit), keyEquivalent: "q"))

        for item in menu.items {
            item.target = self
        }

        statusItem.menu = menu
    }

    private func scheduleForcedTestPopupIfNeeded() {
        let delay = Int(env["BRO_TRAINER_TEST_TRIGGER_SECONDS"] ?? "5") ?? 5
        guard delay >= 0 else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(delay)) { [weak self] in
            guard let self else { return }
            Task { await self.coordinator?.showTestIntervention(message: "BRO, TEBE NADO TRENIROVATSYA") }
        }
    }
}
