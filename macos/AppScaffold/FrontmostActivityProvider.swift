import AppKit
import BroTrainerAppSupport

final class FrontmostActivityProvider: ActivityProvider {
    func currentBundleID() -> String? {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }
}
