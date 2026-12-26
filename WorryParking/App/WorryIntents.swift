//
//  WorryIntents.swift
//  WorryParking
//
//  "Siri, park a worry in Worry Parking" — 앱을 열지 않고 걱정을 주차한다.
//  앱에서 주차할 때와 같다: 다음 빈 자리, 다음 걱정 시간에 출차, 그때 알림.
//  무료 자리 수 제한도 앱과 똑같이 지킨다.
//
//  "주차한 걱정 몇 개야" — 지금 주차된 걱정 수와 그중 출차할 때가 된 수. 걱정 글은 읽지 않는다(칸 번호만 쓰는 알림과 같은 원칙).
//  "다음 걱정 시간 언제야" — 설정한 걱정 시간의 다음 차례를 말하고 그 시각을 돌려준다.
//

import AppIntents
import Foundation
import SwiftData

struct ParkWorryIntent: AppIntent {
    static let title = LocalizedStringResource("Park a Worry", comment: "Siri: park (set aside) a worry until worry time")
    static let description = IntentDescription(
        LocalizedStringResource("Parks a worry until your next Worry Time.", comment: "Siri: park worry description")
    )

    @Parameter(title: LocalizedStringResource("Worry", comment: "Siri: worry text parameter"),
               description: LocalizedStringResource("The worry to set aside. It stays hidden until your Worry Time.", comment: "Siri: what the worry parameter is for"),
               requestValueDialog: IntentDialog(LocalizedStringResource("What’s on your mind?", comment: "Siri: ask for the worry")))
    var worry: String

    @Dependency private var container: ModelContainer

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let text = worry.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw $worry.needsValueError(IntentDialog(LocalizedStringResource("What’s on your mind?", comment: "Siri: ask for the worry")))
        }
        let said = try await WorryParker.park(text, in: container)
        return .result(dialog: IntentDialog(stringLiteral: said))
    }
}

struct ParkedWorryCountIntent: AppIntent {
    static let title = LocalizedStringResource("Parked Worries", comment: "Siri: how many worries are parked")
    static let description = IntentDescription(
        LocalizedStringResource("Tells you how many worries are parked and how many are ready to come out. It never reads the worries aloud.", comment: "Siri: parked worry count description")
    )

    @Dependency private var container: ModelContainer

    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let worries = (try? ModelContext(container).fetch(FetchDescriptor<Worry>())) ?? []
        let parked = worries.filter { $0.status == .parked }
        let ready = parked.filter { $0.isReady() }.count
        guard !parked.isEmpty else {
            return .result(value: 0, dialog: IntentDialog(LocalizedStringResource("The lot is empty. No worries parked.", comment: "Siri: no parked worries")))
        }
        guard ready > 0 else {
            return .result(value: parked.count, dialog: IntentDialog(LocalizedStringResource("Parked worries: \(parked.count).", comment: "Siri: number of parked worries")))
        }
        return .result(value: parked.count, dialog: IntentDialog(LocalizedStringResource("Parked worries: \(parked.count). Ready to come out: \(ready).", comment: "Siri: parked worries and how many are ready. Arguments: parked count, ready count")))
    }
}

struct NextWorryTimeIntent: AppIntent {
    static let title = LocalizedStringResource("Next Worry Time", comment: "Siri: when the next worry time is")
    static let description = IntentDescription(
        LocalizedStringResource("Tells you when your next Worry Time is.", comment: "Siri: next worry time description")
    )

    func perform() async throws -> some IntentResult & ReturnsValue<Date> & ProvidesDialog {
        let next = WorryTime.nextFromSettings(minimumLead: 0)
        return .result(value: next, dialog: IntentDialog(LocalizedStringResource("Your next Worry Time is \(WorryTime.describe(next)).", comment: "Siri: next worry time. Argument is when, e.g. 'today at 6:00 PM'")))
    }
}

/// 걱정 하나를 주차한다 — Siri 와 애플워치가 같은 길로 온다(앱 화면의 주차와 같은 규칙).
/// 다음 빈 자리, 다음 걱정 시간에 출차, 그때 알림. 무료 자리 수 제한도 앱과 똑같이 지킨다.
/// 돌려주는 것은 사람에게 그대로 보여 줄 한 줄이다.
enum WorryParker {
    static func park(_ text: String, in container: ModelContainer) async throws -> String {
        let context = ModelContext(container)
        let parked = ((try? context.fetch(FetchDescriptor<Worry>())) ?? []).filter { $0.status == .parked }
        if parked.count >= AppConfig.freeSpotLimit, await !isPro() {
            return String(localized: LocalizedStringResource("The lot is full. Let one worry out in the app first.", comment: "Siri: free spots used up"))
        }

        let exit = WorryTime.nextFromSettings()
        let spot = Worry.nextFreeSpot(occupied: parked.map(\.spotNumber))

        let new = Worry(text: text, spotNumber: spot, intensityBefore: 3, exitAt: exit)
        context.insert(new)
        try context.save()
        await NotificationManager.scheduleExit(ticketID: new.ticketID, spot: spot, at: exit)

        return String(localized: LocalizedStringResource("Parked in spot \(spot). It’ll come back \(WorryTime.describe(exit)).", comment: "Siri: worry parked. Arguments: spot number, when it comes back"))
    }

    /// 앱의 화면과 같은 기준 (→ StoreManager.isPro). 아직 살 수 있는 Pro 상품이 없으면 막지 않는다.
    @MainActor private static func isPro() async -> Bool {
        await StoreManager.shared.currentlyUnlocked()
    }
}

struct WorryParkingShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ParkWorryIntent(),
            phrases: [
                "I have a worry to park in \(.applicationName)",
                "Park a worry in \(.applicationName)",
                "Park a worry with \(.applicationName)"
            ],
            shortTitle: "Park a Worry",
            systemImageName: "parkingsign"
        )
        AppShortcut(
            intent: ParkedWorryCountIntent(),
            phrases: [
                "Show my parked worries in \(.applicationName)",
                "How many worries are parked in \(.applicationName)",
                "\(.applicationName) parked worries"
            ],
            shortTitle: "Parked Worries",
            systemImageName: "car.2"
        )
        AppShortcut(
            intent: NextWorryTimeIntent(),
            phrases: [
                "What time is my next worry time in \(.applicationName)",
                "When is my worry time in \(.applicationName)",
                "\(.applicationName) next worry time"
            ],
            shortTitle: "Next Worry Time",
            systemImageName: "clock"
        )
    }
}
