import Foundation
import Observation
import SwiftData

/// 지금 출차 게이트에 선 걱정. 게이트를 여는 길(준비된 칸 · 일찍 꺼내기 · 알림)이 모두 여기로 온다.
@Observable
final class ExitGate {
    static let shared = ExitGate()

    /// 게이트에 선 걱정. 넣으면 열리고(→ MainTabView), 닫히면 비워진다.
    var worry: Worry? {
        // 다음 걱정을 꺼내면 지난 출차의 숫자 한 줄은 물러난다.
        didSet { if worry != nil, oldValue == nil { tally = nil } }
    }
    /// 방금 "일어나지 않았다" 로 내보냈을 때, 지금까지 일어나지 않은 비율. 주차장 맨 위에 한 줄로 선다.
    var tally: Double?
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

extension ExitGate {
    /// 무료 칸이 다 찼을 때 돈을 내지 않고 비울 칸: 꺼낼 때가 된 걱정이 있으면 그것, 없으면 가장 오래 세워 둔 걱정.
    static func worryToFree(in parked: [Worry], now: Date = .now) -> Worry? {
        parked.filter { $0.isReady(at: now) }.min { $0.exitAt < $1.exitAt }
            ?? parked.min { $0.parkedAt < $1.parkedAt }
    }

    /// 걱정을 게이트로 보낸다. 아직 때가 안 됐으면 일찍 꺼낸다.
    func retrieve(_ worry: Worry, in context: ModelContext) {
        if !worry.isReady() {
            // 조금 지난 시각으로 둬서 주차장이 곧바로 '출차 준비' 로 본다.
            worry.exitAt = Date.now.addingTimeInterval(-60)
            NotificationManager.cancel(ticketID: worry.ticketID)
            try? context.save()
        }
        self.worry = worry
    }
}
