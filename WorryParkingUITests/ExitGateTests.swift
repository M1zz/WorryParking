import XCTest

/// 출차 게이트가 한 번에 열리는지 본다: 일찍 꺼내기, 알림(앱이 켜져 있을 때 · 꺼져 있을 때).
final class ExitGateTests: XCTestCase {
    private var app: XCUIApplication!
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        continueAfterFailure = false
        app = QA.app()
    }

    private func launch(_ extra: [String] = []) {
        app.launchArguments += ["-askedFirstExitFeedback", "YES"] + extra
        app.launch()
        // 첫 실행이면 안내에서 알림을 허용한다(알림은 안내와 설정에서만 묻는다).
        QA.finishOnboarding(app)
        Gate.clearLot(app)
    }

    /// "지금 출차 게이트로 보내기" 를 누르면 칸을 다시 누르지 않아도 게이트가 열린다.
    func testRetrieveEarlyOpensGate() throws {
        launch()
        let text = "일찍 꺼낼 걱정 \(Int.random(in: 1000...9999))"
        let spot = try park(text)
        XCTAssertTrue(Gate.open(app, slot: spot), "게이트가 바로 열리지 않았다")
        assertGateOpen(text)
    }

    /// 앱을 보고 있을 때 온 알림을 누르면 그 걱정의 게이트가 열린다.
    func testNotificationOpensGateWhileRunning() throws {
        launch(["-debugExitInSeconds", "30"])
        let text = "켜진 채 받을 걱정 \(Int.random(in: 1000...9999))"
        try park(text)
        tapNotification()
        assertGateOpen(text)
    }

    /// 앱이 꺼져 있을 때 온 알림을 누르면 앱이 켜지며 그 걱정의 게이트가 열린다.
    func testNotificationOpensGateFromColdLaunch() throws {
        launch(["-debugExitInSeconds", "30"])
        let text = "꺼진 채 받을 걱정 \(Int.random(in: 1000...9999))"
        try park(text)
        app.terminate()
        tapNotification()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        assertGateOpen(text)
    }

    @discardableResult
    private func park(_ text: String) throws -> Int {
        let spot = try XCTUnwrap(QA.park(app, text), "주차하지 못했다")
        QA.allowSystemAlert(timeout: 3)
        let done = app.buttons["완료"]
        if done.waitForExistence(timeout: 3) { done.tap() }
        return spot
    }

    private func tapNotification() {
        let banner = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '출차 준비 완료'")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 60), "출차 알림이 오지 않았다")
        banner.tap()
    }

    private func assertGateOpen(_ text: String) {
        XCTAssertTrue(Gate.isOpen(app), "게이트가 바로 열리지 않았다")
        XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: 5), "다른 걱정의 게이트가 열렸다")
        QA.shot(self, app, "gate-open")
    }
}
