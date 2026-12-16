import XCTest

/// 핵심 기능 · 저장 (한국어 고정). 시험마다 주차장을 비우고 시작한다.
final class QACoreTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = QA.app()
        app.launch()
        QA.finishOnboarding(app)
        QA.clearLot(app)
        app.tabBars.buttons["주차장"].tap()
        XCTAssertEqual(QA.usedSlots(app), 0, "시작 전에 주차장을 비우지 못했다")
    }

    override func tearDown() {
        if let app, testRun?.hasSucceeded == false {
            QA.shot(self, app, "fail-\(name)")
            QA.dump(app, "fail-\(name)")
        }
    }

    private func tag() -> String { "QA-" + String(UUID().uuidString.prefix(4)) }

    /// 적기 → 주차: 칸이 차고, 강도와 글이 그대로 남으며, 강제 종료 뒤에도 남는다.
    func testParkWorryAndSurviveRelaunch() throws {
        let text = tag()
        let n = try XCTUnwrap(QA.park(app, text, intensity: "4, 무거움"), "주차 화면이 열리지 않았다")
        XCTAssertEqual(QA.usedSlots(app), 1, "주차했는데 사용 칸 수가 늘지 않았다")
        XCTAssertTrue(QA.slot(app, n).label.contains("주차 중"), "주차한 칸이 주차 중으로 보이지 않는다")

        QA.relaunch(app)
        XCTAssertEqual(QA.usedSlots(app), 1, "다시 켠 뒤 주차한 걱정이 사라졌다")
        let slot = QA.slot(app, n)
        XCTAssertTrue(slot.label.contains("주차 중"), "다시 켠 뒤 칸이 비었다")
        slot.tap()
        XCTAssertTrue(app.otherElements["강도 5 중 4, 무거움"].waitForExistence(timeout: 5), "다시 켠 뒤 강도가 바뀌었다")
        _ = QA.tapIfExists(app.buttons["완료"])
        XCTAssertTrue(QA.openGate(app, slot: n), "출차 게이트가 열리지 않았다")
        XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: 5), "출차 게이트에 적은 걱정 글이 보이지 않는다")
    }

    /// 출차: 게이트에서 떠나보내면 칸이 비고, 출차 기록에 남으며, 다시 켜도 기록이 남는다.
    func testCheckoutReleaseIsRecorded() throws {
        let text = tag()
        let n = try XCTUnwrap(QA.park(app, text, intensity: "5, 압도됨"))
        XCTAssertTrue(QA.openGate(app, slot: n))
        XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: 5), "게이트에 걱정 글이 없다")
        QA.checkout(app, outcome: "일어나지 않았어요", intensity: "1, 속삭이는 정도", action: "떠나보내기")
        app.tabBars.buttons["주차장"].tap()
        XCTAssertEqual(QA.usedSlots(app), 0, "떠나보냈는데 칸이 비지 않았다")
        XCTAssertTrue(QA.slot(app, n).label.contains("비어 있음"))

        app.tabBars.buttons["출차 기록"].tap()
        sleep(2)
        let entry = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        for _ in 0..<6 where !entry.exists || !entry.isHittable { app.swipeUp(velocity: .slow) }
        let inLog = entry.exists
        QA.shot(self, app, "log-after-checkout")
        XCTAssertTrue(inLog, "출차 기록에 방금 떠나보낸 걱정이 없다")

        QA.relaunch(app)
        app.tabBars.buttons["출차 기록"].tap()
        sleep(2)
        let again = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        for _ in 0..<6 where !again.exists || !again.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(again.exists, "다시 켠 뒤 출차 기록이 사라졌다")
    }

    /// 다시 주차하기: 게이트에서 다시 주차하면 칸이 그대로 차 있고 다음 걱정 시간으로 미뤄진다.
    func testReparkKeepsWorry() throws {
        let text = tag()
        let n = try XCTUnwrap(QA.park(app, text, intensity: "3, 크게 울림"))
        XCTAssertTrue(QA.openGate(app, slot: n))
        QA.checkout(app, outcome: "아직 모르겠어요", intensity: "3, 크게 울림", action: "다시 주차하기")
        app.tabBars.buttons["주차장"].tap()
        XCTAssertEqual(QA.usedSlots(app), 1, "다시 주차했는데 칸이 비었다")
        XCTAssertTrue(QA.slot(app, n).label.contains("주차 중"), "다시 주차한 칸이 주차 중이 아니다: \(QA.slot(app, n).label)")
        QA.relaunch(app)
        XCTAssertTrue(QA.slot(app, n).label.contains("주차 중"), "다시 켠 뒤 다시 주차한 걱정이 사라졌다")
    }

    /// 걱정 시간 설정을 바꾸면 강제 종료 뒤에도 남는다.
    func testWorryTimeSettingPersists() throws {
        app.tabBars.buttons["설정"].tap()
        let picker = app.buttons["시간 선택기"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        let before = picker.value as? String ?? ""
        picker.tap()
        sleep(1)
        let wheels = app.pickerWheels
        QA.dump(app, "time-picker")
        if wheels.count >= 2 {
            let hourWheel = wheels.element(boundBy: wheels.count == 3 ? 1 : 0)
            hourWheel.adjust(toPickerWheelValue: before.contains("9:") ? "8" : "9")
        } else {
            throw XCTSkip("시간 선택기가 휠이 아니라 자동으로 바꾸지 못함")
        }
        // 바깥을 눌러 닫는다
        app.navigationBars["설정"].tap()
        sleep(1)
        let after = app.buttons["시간 선택기"].value as? String ?? ""
        XCTAssertNotEqual(after, before, "시간을 바꿨는데 값이 그대로다")

        QA.relaunch(app)
        app.tabBars.buttons["설정"].tap()
        let reopened = app.buttons["시간 선택기"]
        XCTAssertTrue(reopened.waitForExistence(timeout: 5))
        XCTAssertEqual(reopened.value as? String, after, "다시 켠 뒤 걱정 시간이 되돌아갔다")
        app.tabBars.buttons["주차장"].tap()
        let hourText = after.components(separatedBy: " ").last ?? after
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", hourText)).firstMatch.exists,
                      "주차장의 다음 걱정 시간에 바꾼 시간이 보이지 않는다")

        // 원래대로 돌려 둔다
        app.tabBars.buttons["설정"].tap()
        app.buttons["시간 선택기"].tap(); sleep(1)
        if app.pickerWheels.count >= 2 {
            let hourWheel = app.pickerWheels.element(boundBy: app.pickerWheels.count == 3 ? 1 : 0)
            hourWheel.adjust(toPickerWheelValue: "6")
        }
        app.navigationBars["설정"].tap()
    }

    /// 무료 5칸이 다 차면 더 주차하려 할 때 Pro 안내가 나온다.
    func testFreeLimitShowsPaywall() throws {
        for i in 0..<5 {
            XCTAssertNotNil(QA.park(app, tag() + "-\(i)", intensity: "2, 계속 신경 쓰임"), "\(i + 1)번째 주차 실패")
        }
        XCTAssertEqual(QA.usedSlots(app), 5)
        app.buttons["걱정 주차하기"].tap()
        sleep(2)
        QA.shot(self, app, "full-lot-after-tap")
        XCTAssertTrue(app.staticTexts["걱정 주차장 Pro"].waitForExistence(timeout: 5), "5칸이 찼는데 Pro 안내가 나오지 않았다")
        XCTAssertFalse(app.navigationBars.matching(NSPredicate(format: "identifier ENDSWITH '에 주차'")).firstMatch.exists, "5칸이 찼는데 6번째 주차 화면이 열렸다")
        _ = QA.tapIfExists(app.buttons["나중에"])
    }

    /// 빈 칸이 있는데 잠긴 P6 을 누르면 "5칸이 모두 찼다" 고 말하면 안 된다.
    func testLockedSlotPaywallMessageMatchesState() throws {
        XCTAssertEqual(QA.usedSlots(app), 0)
        QA.slot(app, 6).tap()
        XCTAssertTrue(app.staticTexts["걱정 주차장 Pro"].waitForExistence(timeout: 5), "잠긴 칸을 눌렀는데 Pro 안내가 없다")
        QA.shot(self, app, "p6-paywall")
        XCTAssertFalse(app.staticTexts["무료 칸 5개가 모두 찼어요."].exists, "0/5칸인데 '무료 칸 5개가 모두 찼어요' 라고 나온다")
        _ = QA.tapIfExists(app.buttons["나중에"])
    }
}
