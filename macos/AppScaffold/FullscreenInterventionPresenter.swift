import AppKit
import SwiftUI
import BroTrainerAppSupport
import Foundation

final class FullscreenInterventionPresenter: InterventionPresenter {
    var onMarkDone: (() -> Void)?
    var onSnooze: (() -> Void)?
    var onDismiss: (() -> Void)?

    private var windows: [NSWindow] = []
    private let imagePath: String?

    init(imagePath: String? = nil) {
        self.imagePath = imagePath
    }

    func show(message: String) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in
                self?.show(message: message)
            }
            return
        }
        logOverlayEvent("show requested")
        if windows.isEmpty {
            windows = buildWindows(message: message)
        }

        for window in windows {
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func hide() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in
                self?.hide()
            }
            return
        }
        logOverlayEvent("hide requested")
        for window in windows {
            window.orderOut(nil)
        }
    }

    private func logOverlayEvent(_ message: String) {
        let line = "\(Date()): \(message)\n"
        let url = URL(fileURLWithPath: "/tmp/brotrainer-overlay-events.log")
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

    private func buildWindows(message: String) -> [NSWindow] {
        let screens = NSScreen.screens
        if screens.isEmpty {
            return [buildWindow(message: message, screenFrame: NSRect(x: 0, y: 0, width: 1440, height: 900))]
        }
        return screens.map { buildWindow(message: message, screenFrame: $0.frame) }
    }

    private func buildWindow(message: String, screenFrame: NSRect) -> NSWindow {
        let image = loadImage()
        let content = InterventionView(
            message: message,
            image: image,
            onMarkDone: { [weak self] in self?.onMarkDone?() },
            onSnooze: { [weak self] in self?.onSnooze?() },
            onDismiss: { [weak self] in self?.onDismiss?() }
        )

        let hosting = NSHostingController(rootView: content)

        let window = NSWindow(
            contentRect: screenFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isOpaque = false
        window.backgroundColor = NSColor.black.withAlphaComponent(0.82)
        window.ignoresMouseEvents = false
        window.contentViewController = hosting
        window.setFrame(screenFrame, display: true)
        window.setFrameOrigin(screenFrame.origin)
        hosting.view.frame = NSRect(origin: .zero, size: screenFrame.size)
        hosting.view.autoresizingMask = [.width, .height]

        return window
    }

    private func loadImage() -> NSImage? {
        guard let imagePath, !imagePath.isEmpty else { return nil }
        return NSImage(contentsOfFile: imagePath)
    }
}

private struct InterventionView: View {
    let message: String
    let image: NSImage?
    let onMarkDone: () -> Void
    let onSnooze: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            } else {
                Color.black
            }

            Color.black.opacity(0.3)

            VStack(spacing: 20) {
                Text(message)
                    .font(.system(size: 52, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .shadow(color: .black.opacity(0.8), radius: 5)

                HStack(spacing: 16) {
                    Button("DONE") {
                        onMarkDone()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("SNOOZE 15M") {
                        onSnooze()
                    }
                    .buttonStyle(.bordered)

                    Button("DISMISS") {
                        onDismiss()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white.opacity(0.9))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }
}
