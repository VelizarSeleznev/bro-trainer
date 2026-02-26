import Foundation
import BroTrainerCore

extension APIClient: DailyStatusSyncing {
    public func markDone(date: String) async throws -> DailyStatus {
        try await markDone(source: "macos", date: date)
    }

    public func snooze(date: String, minutes: Int) async throws -> DailyStatus {
        try await snooze(minutes: minutes, source: "macos", date: date)
    }
}
