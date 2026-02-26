import Foundation

public struct RuleConfig {
    public let thresholdMinutes: Int
    public let cooldownMinutes: Int

    public init(thresholdMinutes: Int = 35, cooldownMinutes: Int = 20) {
        self.thresholdMinutes = thresholdMinutes
        self.cooldownMinutes = cooldownMinutes
    }
}

public struct RuleState {
    public let distractingMinutes: Int
    public let inCooldown: Bool
    public let workoutDone: Bool
    public let snoozedUntil: Date?
    public let now: Date

    public init(
        distractingMinutes: Int,
        inCooldown: Bool,
        workoutDone: Bool,
        snoozedUntil: Date?,
        now: Date = Date()
    ) {
        self.distractingMinutes = distractingMinutes
        self.inCooldown = inCooldown
        self.workoutDone = workoutDone
        self.snoozedUntil = snoozedUntil
        self.now = now
    }
}

public enum RuleEngine {
    public static func shouldIntervene(config: RuleConfig, state: RuleState) -> Bool {
        if state.workoutDone { return false }
        if state.inCooldown { return false }
        if let snoozedUntil = state.snoozedUntil, state.now < snoozedUntil { return false }
        return state.distractingMinutes >= config.thresholdMinutes
    }
}
