import Foundation
import LeeoKit

/// 앱의 계약. Pro 는 LeeoKit `LeeoStore` 가 맡고(→ StoreManager.swift), 팁은 따로 둔다.
/// 켜는 것은 앱 시작의 `LeeoKit.bootstrap` 한 줄(→ WorryParkingApp): 백업 금고 · 실행 횟수(리뷰 요청의 근거) ·
/// 크래시 진단 · 사용 통계.
enum WorryParkingSpec: LeeoAppSpec {
    static let appName = "걱정주차장"
    static let developerEmail = "leeo@kakao.com"
    static let feedback = LeeoFeedbackConfig(
        containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
        appIdentifier: "com.devkoan.worryparking"
    )
    static let legal = LeeoLegalConfig(
        privacyURL: AppConfig.privacyURL,
        supportURL: URL(string: "https://m1zz.github.io/WorryParking/en/support.html")!
    )
    /// 무료 · Pro 두 칸. 걱정을 세워 두고 걱정 시간에 돌려받는 것은 전부 무료,
    /// 칸 무제한 · 출차 시간 지정 · 출차 인사이트만 Pro. 주 · 월 · 연 구독과 평생, 구독자에게만 보이는 졸업 평생가.
    /// 잠그는 자리는 `StoreManager.isPro` 하나만 본다 — 아래 게이트는 그 자리를 적어 둔 계약이다.
    static let monetization = LeeoMonetization.freemiumSubscription(
        LeeoSubscriptionConfig(
            productIDs: ProProduct.all,
            // 자체 약관이 없으므로 애플 표준 사용권 계약(EULA)을 건다. 구독을 파는 앱의 심사 필수 항목이다.
            termsURL: AppConfig.termsURL,
            gate: LeeoGatePolicy(
                freeLimits: [ProFeature.spots.rawValue: AppConfig.freeSpotLimit],
                proOnly: [ProFeature.customExit.rawValue, ProFeature.insights.rawValue]),
            // 선물하기 — Pro 1개월 · 1년 구독 선물. 보내는 사람이 소모성 선물 상품을 사면 허브 공개 DB 의
            // 오퍼 코드 묶음에서 한 장을 App Store 사용 링크로 보낸다. 여는 것은 App Store 다(지침 3.1.1).
            // ⚠️ 선물 상품은 productIDs 에 넣지 않는다. 넣으면 선물을 산 사람이 Pro 가 된다.
            moreGifts: [
                (ProProduct.giftMonthly, ProProduct.monthly, LeeoGiftTerm.month),
                (ProProduct.giftYearly, ProProduct.yearly, .year),
            ].map { gift, grants, term in
                LeeoGiftConfig(productID: gift, grantsProductID: grants,
                               containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
                               sellsGifts: true, term: term)
            }))
    /// 익명 사용 통계 — 하루 한 번 연 날 · 사용현황 · 페이월 퍼널을 피드백 허브로 (→ LeeoKit.bootstrap)
    static let analytics: any LeeoAnalytics = LeeoUsageAnalytics(spec: WorryParkingSpec.self)
    /// 앞으로 만들 것. 설정 ▸ 앞으로 만들 기능이 이 목록을 보여 준다.
    static var roadmap: [LeeoRoadmapItem] {[
        // 새 디자인 미리 써 보기 (기본 꺼짐). 모두에게 낼 때 이 줄과 Legacy… 파일을 지운다.
        .newDesign(),
    ]}
    /// 이미 다 가진 사람이 조금 더 내고 싶을 때 내는 곳. 소모성 상품 셋, 작은 것부터.
    /// ⚠️ 기능을 여는 상품이 아니다 — `ProProduct.all` 에 넣지 않는다.
    @MainActor static let tipJar = LeeoTipJar(config: LeeoTipJarConfig(productIDs: [
        "com.devkoan.worryparking.tip.small",
        "com.devkoan.worryparking.tip.medium",
        "com.devkoan.worryparking.tip.large",
    ]))
}

/// 팁을 부탁할 만한 순간 — 출차까지 마친 걱정 수. 출차 게이트에서 하나 돌아볼 때마다 는다.
enum WorryParkingTipMoments {
    /// 출차한 걱정 수. 큰 것부터.
    static let exited = [50, 20, 7]

    /// 넘어선 순간, 인상적인 것부터.
    static func reached(exitedCount count: Int) -> [LeeoTipMoment] {
        exited.filter { count >= $0 }.map { threshold in
            LeeoTipMoment(id: "exited.\(threshold)",
                          message: String(localized: "\(count) worries have left the lot so far",
                                          comment: "Tip ask card: how many worries the person has reviewed and driven out of the lot"))
        }
    }
}
