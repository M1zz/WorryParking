import Foundation
import Observation
import SwiftData

/// 지금 출차 게이트에 선 걱정. 게이트를 여는 길(준비된 칸 · 일찍 꺼내기 · 알림)이 모두 여기로 온다.
@Observable
final class ExitGate {
    static let shared = ExitGate()

    /// 게이트에 선 걱정. 넣으면 열리고(→ MainTabView), 닫히면 비워진다.
    var worry: Worry?
    /// 알림에서 누른 주차권 번호. 앱이 꺼져 있었으면 화면이 설 때까지 여기서 기다린다.
    var requestedTicket: UUID?

    /// 알림이 가리킨 걱정을 찾아 연다. 이미 출차했거나 지운 걱정이면 주차장만 보인다.
    func openRequested(in context: ModelContext) {
        guard let ticketID = requestedTicket else { return }
        requestedTicket = nil
        let parked = WorryStatus.parked.rawValue
        let found = FetchDescriptor<Worry>(predicate: #Predicate { $0.ticketID == ticketID && $0.statusRaw == parked })
        if let target = try? context.fetch(found).first { worry = target }
    }
}
