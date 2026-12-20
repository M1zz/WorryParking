import XCTest

/// 첫 출차 소감은 정말 첫 출차에만 묻는다. 새로 깐 시뮬레이터에서 돌린다.
final class FirstExitTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    /// 첫 실행부터 첫 출차까지 걸어가고, 다시 깐 사람(출차 기록은 남고 '물어봤다' 는 표시만 없음)에게는 또 묻지 않는다.
    func testFirstExitIsAskedOnce() throws {
        let app = QA.app()
        app.launch()
        QA.finishOnboarding(app, trial: "첫 걱정")
        XCTAssertEqual(QA.usedSlots(app), 1, "온보딩에서 주차한 걱정이 주차장에 없다")
        XCTAssertTrue(QA.openGate(app, slot: 1))
        driveOut(app)
        let first = app.staticTexts["첫 출차를 마쳤어요"]
        XCTAssertTrue(first.waitForExistence(timeout: 5), "첫 출차인데 소감을 묻지 않는다")
        QA.shot(self, app, "first-exit")
        app.buttons["나중에"].firstMatch.tap()

        app.terminate()
        app.launchArguments += ["-askedFirstExitFeedback", "NO"]
        app.launch()
        let spot = try XCTUnwrap(QA.park(app, "두 번째 걱정"))
        XCTAssertTrue(QA.openGate(app, slot: spot))
        driveOut(app)
        XCTAssertFalse(first.waitForExistence(timeout: 4), "두 번째 출차인데 첫 출차라고 한다")
        XCTAssertEqual(QA.usedSlots(app), 0)
    }

    private func driveOut(_ app: XCUIApplication) {
        QA.tapAfterScroll(app, app.buttons["일어나지 않았어요"])
        QA.tapAfterScroll(app, app.buttons.matching(NSPredicate(format: "label BEGINSWITH '떠나보내기'")).firstMatch)
        QA.tapAfterScroll(app, app.buttons["출차하기"])
    }
}
