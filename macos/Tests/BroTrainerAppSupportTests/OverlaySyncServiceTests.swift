import XCTest
@testable import BroTrainerAppSupport

final class OverlaySyncServiceTests: XCTestCase {
    func testParseOverlayTriggerEventReturnsPayload() {
        let data = """
        {"type":"overlay_trigger","trigger_id":"t1","message":"BRO, TEBE NADO TRENIROVATSYA"}
        """
        let payload = OverlaySyncService.parseOverlayTriggerEvent(name: "overlay_trigger", data: data)
        XCTAssertEqual(payload?.triggerID, "t1")
        XCTAssertEqual(payload?.message, "BRO, TEBE NADO TRENIROVATSYA")
    }

    func testParseOverlayTriggerEventIgnoresOtherEvents() {
        let data = """
        {"type":"done","trigger_id":"t1","message":"x"}
        """
        XCTAssertNil(OverlaySyncService.parseOverlayTriggerEvent(name: "daily_status", data: data))
    }
}
