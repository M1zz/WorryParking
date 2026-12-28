import XCTest

/// 무료 칸이 다 찼을 때와 남았을 때 Pro 안내가 상태에 맞게 뜨는지 본다.
final class FreeLimitTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = QA.app()
        // 상품을 한 번 불러온 기기처럼 무료 한도를 켠다 (→ StoreManager.sellsPro)
        app.launchArguments += ["-hasOnboarded", "YES", "-pro.sellsPro", "YES"]
        app.launch()
        Gate.clearLot(app)
        app.tabBars.buttons["주차장"].tap()
        XCTAssertEqual(QA.usedSlots(app), 0)
    }

    /// 다섯 칸이 차면 '걱정 주차하기' 가 Pro 안내를 열고, 다 찼다고 말한다.
    func testParkButtonOpensPaywallWhenLotIsFull() {
        fillLot()
        app.buttons["걱정 주차하기"].tap()
        XCTAssertTrue(app.staticTexts["걱정 주차장 Pro"].waitForExistence(timeout: 5), "다 찼는데 Pro 안내가 없다")
        XCTAssertTrue(app.staticTexts["무료 칸 5개가 모두 찼어요."].exists)
    }

    /// 다 찬 주차장의 Pro 안내에는 돈을 내지 않고 칸을 비우는 길이 있다: 가장 오래 세워 둔 걱정을 꺼내면 게이트가 열린다.
    func testFullLotPaywallOffersFreeWayOut() {
        fillLot()
        app.buttons["걱정 주차하기"].tap()
        let freeUp = app.buttons["P1 일찍 꺼내기"]
        XCTAssertTrue(freeUp.waitForExistence(timeout: 5), "다 찼는데 칸을 비우는 길이 없다")
        freeUp.tap()
        XCTAssertTrue(Gate.isOpen(app), "칸을 비우려 했는데 출차 게이트가 열리지 않았다")
    }

    private func fillLot() {
        for i in 1...5 {
            XCTAssertNotNil(QA.park(app, "worry \(i)"), "\(i)번째 주차 실패")
            // 주차권을 닫고 주차장으로 돌아와야 단추를 누를 수 있다.
            let done = app.buttons["완료"]
            XCTAssertTrue(done.waitForExistence(timeout: 5), "주차권이 나오지 않았다")
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: 5), "주차권이 닫히지 않았다")
        }
    }

    /// 빈 칸이 남았는데 잠긴 칸을 누르면 Pro 안내는 열리되 다 찼다고 말하지 않는다.
    func testLockedSpotPaywallDoesNotClaimLotIsFull() {
        QA.slot(app, 6).tap()
        XCTAssertTrue(app.staticTexts["걱정 주차장 Pro"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["무료 칸 5개가 모두 찼어요."].exists)
    }

    /// 주차 시트의 '직접 지정' 옆 Pro 이름도 앱 언어로 나온다.
    func testParkSheetShowsLocalizedProName() {
        app.buttons["걱정 주차하기"].tap()
        let custom = app.buttons.matching(NSPredicate(format: "label CONTAINS '직접 지정'")).firstMatch
        XCTAssertTrue(custom.waitForExistence(timeout: 5))
        XCTAssertTrue(custom.label.contains("걱정 주차장 Pro"), custom.label)
    }
}
