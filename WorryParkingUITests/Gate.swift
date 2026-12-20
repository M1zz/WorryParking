import XCTest

/// 출차 게이트를 여는 길. "지금 출차 게이트로 보내기" 를 누르면 칸을 다시 누르지 않아도 바로 열린다.
enum Gate {
    static func open(_ app: XCUIApplication, slot n: Int) -> Bool {
        app.tabBars.buttons["주차장"].tap()
        let slot = QA.slot(app, n)
        guard slot.waitForExistence(timeout: 5) else { return false }
        let isParked = slot.label.contains("주차 중")
        slot.tap()
        if isParked {
            guard QA.tapIfExists(app.buttons["일찍 꺼내기"], timeout: 5),
                  QA.tapIfExists(app.buttons["지금 출차 게이트로 보내기"], timeout: 5) else { return false }
        }
        return isOpen(app)
    }

    static func isOpen(_ app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        app.navigationBars.matching(NSPredicate(format: "identifier BEGINSWITH '출차 게이트'")).firstMatch
            .waitForExistence(timeout: timeout)
    }

    /// 앞 시험이 남긴 걱정을 모두 떠나보내 주차장을 비운다.
    static func clearLot(_ app: XCUIApplication) {
        for _ in 0..<7 {
            app.tabBars.buttons["주차장"].tap()
            let busy = app.buttons.matching(NSPredicate(format: "label MATCHES '^[0-9]+번 칸\\. .*(주차 중|출차 준비).*'")).firstMatch
            guard busy.waitForExistence(timeout: 3),
                  let n = Int(busy.label.prefix { $0.isNumber }), open(app, slot: n) else { return }
            QA.checkout(app)
        }
    }
}
