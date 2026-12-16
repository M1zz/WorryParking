import XCTest

/// 다국어: 언어마다 주요 화면을 돌며 다른 언어 글자 · 키 노출을 모으고 스크린샷을 남긴다.
/// 문구로 찾지 않고 자리 · 종류로 움직인다.
final class QAL10nTests: XCTestCase {
    private var seen: [(screen: String, text: String)] = []

    private func collect(_ app: XCUIApplication, _ screen: String) {
        sleep(1)
        for t in QA.visibleTexts(app) { seen.append((screen, t)) }
        QA.shot(self, app, "l10n-\(screen)")
    }

    private func walk(lang: String, locale: String) -> XCUIApplication {
        let app = QA.app(lang: lang, locale: locale)
        app.launch()
        sleep(2)
        // 온보딩(새로 깐 경우): 아래쪽 버튼으로 넘긴다
        var page = 0
        while !app.tabBars.firstMatch.exists && page < 10 {
            collect(app, "onboarding\(page)")
            let bs = app.buttons.allElementsBoundByIndex.filter {
                $0.isHittable && !$0.label.isEmpty && !($0.label.first?.isNumber ?? false)
            }
            if app.textViews.firstMatch.exists, bs.count >= 2 {
                bs[1].tap() // "나중에" 자리
            } else if let b = bs.max(by: { $0.frame.maxY < $1.frame.maxY }) {
                b.tap()
            } else { break }
            QA.allowSystemAlert(timeout: 2)
            page += 1
            sleep(1)
        }
        let tabs = app.tabBars.buttons
        guard tabs.count >= 3 else { return app }
        tabs.element(boundBy: 0).tap(); collect(app, "lot")
        // 잠긴 P6 → Pro 안내
        let p6 = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '6'")).firstMatch
        if p6.exists { p6.tap(); sleep(2); collect(app, "paywall")
            if let close = app.navigationBars.buttons.allElementsBoundByIndex.first { close.tap() }
            sleep(1)
        }
        tabs.element(boundBy: 1).tap(); collect(app, "log")
        tabs.element(boundBy: 2).tap(); collect(app, "settings")
        app.swipeUp(); collect(app, "settings-bottom")
        return app
    }

    private func report(_ bad: [(screen: String, text: String)], _ what: String) {
        let lines = bad.map { "[\($0.screen)] \($0.text)" }
        print("QAL10N \(what):\n" + lines.joined(separator: "\n"))
    }

    func testEnglishHasNoKoreanOrKeys() {
        _ = walk(lang: "en-US", locale: "en_US")
        // 사용자가 적은 걱정 글(QA-…)은 뺀다
        let hangul = seen.filter { QA.hasHangul($0.text) && !$0.text.hasPrefix("QA") }
        let keys = seen.filter { $0.text.range(of: #"^[a-z]+([._][a-zA-Z0-9]+)+$"#, options: .regularExpression) != nil }
        report(hangul, "en-hangul"); report(keys, "en-keys")
        print("QAL10N en screens=\(Set(seen.map { $0.screen }).sorted()) texts=\(seen.count)")
        XCTAssertTrue(hangul.isEmpty, "영어 화면에 한글이 보인다: \(hangul.prefix(8).map { "[\($0.screen)] \($0.text)" })")
        XCTAssertTrue(keys.isEmpty, "영어 화면에 번역 키가 보인다: \(keys.prefix(8).map { $0.text })")
    }

    func testKoreanHasNoEnglishLeftovers() {
        _ = walk(lang: "ko", locale: "ko_KR")
        let english = seen.filter { $0.text.range(of: #"Worry Parking|^[A-Za-z]+( [A-Za-z]+){1,}$"#, options: .regularExpression) != nil && !$0.text.hasPrefix("QA") }
        let keys = seen.filter { $0.text.range(of: #"^[a-z]+([._][a-zA-Z0-9]+)+$"#, options: .regularExpression) != nil }
        report(english, "ko-english"); report(keys, "ko-keys")
        print("QAL10N ko screens=\(Set(seen.map { $0.screen }).sorted()) texts=\(seen.count)")
        XCTAssertTrue(english.isEmpty, "한국어 화면에 번역 안 된 영어가 보인다: \(english.prefix(8).map { "[\($0.screen)] \($0.text)" })")
        XCTAssertTrue(keys.isEmpty, "한국어 화면에 번역 키가 보인다: \(keys.prefix(8).map { $0.text })")
    }
}
