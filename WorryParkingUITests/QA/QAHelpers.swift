import XCTest

/// QA 시험 공용 도구. 앱 소스를 보지 않고 화면만으로 움직인다.
enum QA {
    static func app(lang: String = "ko", locale: String = "ko_KR") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        return app
    }

    /// 화면 계층에서 사람이 읽을 줄만 로그로 남긴다.
    static func dump(_ app: XCUIApplication, _ tag: String) {
        let lines = app.debugDescription.split(separator: "\n").filter {
            $0.contains("label:") || $0.contains("identifier:") || $0.contains("value:")
        }.map { line -> String in
            var s = String(line)
            if let r = s.range(of: #"0x[0-9a-f]+, "#, options: .regularExpression) { s.removeSubrange(r) }
            if let r = s.range(of: #"\{\{.*?\}\}"#, options: .regularExpression) { s.removeSubrange(r) }
            return s.trimmingCharacters(in: .whitespaces)
        }
        print("QADUMP-BEGIN \(tag)\n" + lines.joined(separator: "\n") + "\nQADUMP-END \(tag)")
    }

    static func shot(_ tc: XCTestCase, _ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        tc.add(a)
    }

    /// 시스템 알림 권한 창이 뜨면 허용을 누른다.
    static func allowSystemAlert(timeout: TimeInterval = 4) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        guard alert.waitForExistence(timeout: timeout) else { return }
        for title in ["허용", "Allow"] where alert.buttons[title].exists {
            alert.buttons[title].tap(); return
        }
        alert.buttons.element(boundBy: alert.buttons.count - 1).tap()
    }

    static func tapIfExists(_ el: XCUIElement, timeout: TimeInterval = 2) -> Bool {
        guard el.waitForExistence(timeout: timeout), el.isHittable else { return false }
        el.tap(); return true
    }

    /// 주차권의 점선을 왼쪽 끝에서 오른쪽 끝까지 긋는다.
    static func cutTicket(_ app: XCUIApplication) {
        let scissors = app.images["scissors"]
        guard scissors.waitForExistence(timeout: 5) else { return }
        let y = scissors.frame.midY
        let ticket = app.buttons.allElementsBoundByIndex.first { $0.frame.minY < y && $0.frame.maxY > y && $0.frame.width > 250 }
        let f = ticket?.frame ?? app.windows.firstMatch.frame.insetBy(dx: 13, dy: 0)
        let base = app.coordinate(withNormalizedOffset: .zero)
        let s = base.withOffset(CGVector(dx: f.minX + 30, dy: y))
        s.press(forDuration: 0.05, thenDragTo: base.withOffset(CGVector(dx: f.maxX - 10, dy: y)), withVelocity: 300, thenHoldForDuration: 0)
    }

    /// 새로 깐 앱의 온보딩을 끝까지 간다. 체험 걱정을 하나 주차하거나(text) 건너뛴다(nil).
    static func finishOnboarding(_ app: XCUIApplication, trial text: String? = nil) {
        let cont = app.buttons["계속"]
        guard cont.waitForExistence(timeout: 8) else { return } // 이미 온보딩을 마친 상태
        for _ in 0..<3 { _ = tapIfExists(app.buttons["계속"]); sleep(1) }
        _ = tapIfExists(app.buttons["알림 허용하고 계속"])
        allowSystemAlert()
        sleep(2)
        if let text {
            let tv = app.textViews.firstMatch
            tv.tap(); tv.typeText(text)
            app.buttons["다음"].tap(); sleep(2)
            cutTicket(app); sleep(3)
            _ = tapIfExists(app.buttons["다음"]); sleep(1)
            _ = tapIfExists(app.buttons["비슷해요"])
            _ = tapIfExists(app.buttons["시작하기"])
        } else {
            _ = tapIfExists(app.buttons["나중에 해 볼게요"])
        }
        sleep(2)
    }

    // MARK: 주차장

    /// "3/5칸 사용 중" 의 앞 숫자.
    static func usedSlots(_ app: XCUIApplication) -> Int? {
        let t = app.staticTexts.matching(NSPredicate(format: "label MATCHES '^[0-9]+/[0-9]+.*'")).firstMatch
        guard t.waitForExistence(timeout: 5) else { return nil }
        return Int(t.label.split(separator: "/").first ?? "")
    }

    static func slot(_ app: XCUIApplication, _ n: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(n)번 칸")).firstMatch
    }

    /// 새 걱정을 주차하고 칸 번호를 돌려준다.
    @discardableResult
    static func park(_ app: XCUIApplication, _ text: String, intensity: String = "4, 무거움") -> Int? {
        app.tabBars.buttons["주차장"].tap()
        guard tapIfExists(app.buttons["걱정 주차하기"], timeout: 5) else { return nil }
        let nav = app.navigationBars.matching(NSPredicate(format: "identifier ENDSWITH '에 주차'")).firstMatch
        guard nav.waitForExistence(timeout: 5) else { return nil }
        let n = Int(nav.identifier.dropFirst().prefix { $0.isNumber })
        let tv = app.textViews.firstMatch
        if !(tv.hasFocus) { tv.tap() }
        tv.typeText(text)
        app.buttons[intensity].tap()
        sleep(1)
        dismissKeyboard(app)
        cutTicket(app)
        sleep(3)
        return n
    }

    /// 칸을 일찍 꺼내 출차 게이트를 연다.
    static func openGate(_ app: XCUIApplication, slot n: Int) -> Bool {
        app.tabBars.buttons["주차장"].tap()
        let s = slot(app, n)
        guard s.waitForExistence(timeout: 5) else { return false }
        if s.label.contains("주차 중") {
            s.tap()
            guard tapIfExists(app.buttons["일찍 꺼내기"], timeout: 5) else { return false }
            guard tapIfExists(app.buttons["지금 출차 게이트로 보내기"], timeout: 5) else { return false }
            sleep(2)
            if !slot(app, n).label.contains("출차 준비") { return false }
        }
        slot(app, n).tap()
        return app.navigationBars.matching(NSPredicate(format: "identifier BEGINSWITH '출차 게이트'")).firstMatch.waitForExistence(timeout: 5)
    }

    /// 게이트에서 결과 · 강도 · 처리를 고르고 출차한다.
    static func checkout(_ app: XCUIApplication, outcome: String = "일어나지 않았어요", intensity: String = "1, 속삭이는 정도", action: String = "떠나보내기") {
        tapAfterScroll(app, app.buttons[outcome])
        tapAfterScroll(app, app.buttons[intensity])
        tapAfterScroll(app, app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", action)).firstMatch)
        tapAfterScroll(app, app.buttons["출차하기"])
        sleep(2)
        // 첫 출차면 소감을 묻는다
        if app.staticTexts["첫 출차를 마쳤어요"].exists {
            _ = tapIfExists(app.buttons["덜 신경 쓰였어요"])
            sleep(1)
            let done = app.buttons["완료"]
            for _ in 0..<5 where done.exists && !done.isEnabled { sleep(1) }
            tapAfterScroll(app, done)
            sleep(2)
        }
    }

    static func tapAfterScroll(_ app: XCUIApplication, _ el: XCUIElement) {
        _ = el.waitForExistence(timeout: 3)
        var tries = 0
        while el.exists && !el.isHittable && tries < 6 { app.swipeUp(velocity: .slow); tries += 1 }
        if el.exists && el.isHittable { el.tap() }
    }

    /// 앞 시험이 남긴 걱정을 모두 떠나보내 주차장을 비운다(시험 격리).
    static func clearLot(_ app: XCUIApplication) {
        for _ in 0..<7 {
            app.tabBars.buttons["주차장"].tap()
            let busy = app.buttons.matching(NSPredicate(format: "label MATCHES '^[0-9]+번 칸\\. .*(주차 중|출차 준비).*'")).firstMatch
            guard busy.waitForExistence(timeout: 3) else { return }
            let n = Int(busy.label.prefix { $0.isNumber }) ?? 1
            guard openGate(app, slot: n) else { return }
            checkout(app)
        }
    }

    /// 글 입력 뒤 내용을 살짝 아래로 끌어 자판을 내린다(사용자도 하는 동작).
    static func dismissKeyboard(_ app: XCUIApplication) {
        guard app.keyboards.firstMatch.exists else { return }
        // 탐색에서 통했던 그대로: 첫 질문 글자를 누르고, "언제 다시 꺼낼까요?" 글자에서 아래로 살짝 끈다.
        let q1 = app.staticTexts["머릿속에 맴도는 게 뭔가요?"]
        if q1.exists { q1.tap(); sleep(1) }
        let q3 = app.staticTexts["언제 다시 꺼낼까요?"]
        if q3.exists {
            q3.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: q3.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 3)))
        }
        sleep(1)
    }

    /// 강제로 끄고 다시 켠다.
    static func relaunch(_ app: XCUIApplication) {
        app.terminate()
        sleep(1)
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 10)
    }

    static func hasHangul(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x3131...0x318E).contains($0.value) }
    }

    /// 화면에 보이는 글(글 · 버튼)을 모은다. 자판은 뺀다.
    static func visibleTexts(_ app: XCUIApplication) -> [String] {
        let kb = app.keyboards.firstMatch.exists ? app.keyboards.firstMatch.frame : .null
        var out: [String] = []
        for q in [app.staticTexts, app.buttons, app.navigationBars.staticTexts] {
            for e in q.allElementsBoundByIndex where e.exists && !e.label.isEmpty {
                if !kb.isNull && kb.intersects(e.frame) { continue }
                out.append(e.label)
            }
        }
        return out
    }
}
