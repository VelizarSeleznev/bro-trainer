import XCTest
@testable import BroTrainerCore

final class RuleEngineTests: XCTestCase {
    func testThresholdTriggers() {
        let config = RuleConfig(thresholdMinutes: 35, cooldownMinutes: 20)
        let state = RuleState(distractingMinutes: 35, inCooldown: false, workoutDone: false, snoozedUntil: nil)
        XCTAssertTrue(RuleEngine.shouldIntervene(config: config, state: state))
    }

    func testWorkoutDoneSuppresses() {
        let config = RuleConfig()
        let state = RuleState(distractingMinutes: 120, inCooldown: false, workoutDone: true, snoozedUntil: nil)
        XCTAssertFalse(RuleEngine.shouldIntervene(config: config, state: state))
    }

    func testSnoozedSuppresses() {
        let config = RuleConfig()
        let future = Date().addingTimeInterval(60)
        let state = RuleState(distractingMinutes: 120, inCooldown: false, workoutDone: false, snoozedUntil: future)
        XCTAssertFalse(RuleEngine.shouldIntervene(config: config, state: state))
    }
}
