import SwiftUI
import SwiftData
import LeeoKit

/// Worry Time review: reveal the worry, reality-check it, then decide.
struct ExitGateView: View {
    let worry: Worry

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(StoreManager.self) private var store
    @AppStorage(SettingsKey.worryHour) private var worryHour = WorryTime.defaultHour
    @AppStorage(SettingsKey.worryMinute) private var worryMinute = WorryTime.defaultMinute
    @AppStorage(SettingsKey.askedFirstExitFeedback) private var askedFirstExitFeedback = false

    @State private var session = Date.now...Date.now.addingTimeInterval(TimeInterval(AppConfig.worrySessionMinutes * 60))
    @State private var fearResult: FearResult?
    @State private var intensityNow = 3
    @State private var decision: ExitDecision?
    @State private var nextStep = ""
    @State private var finished = false
    @State private var askingFeedback = false
    // 놓아 보낸 걱정은 주차권이 타서 사라진다 (LeeoKit 효과).
    @State private var burn: Double = 0
    @State private var scrollTarget: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum ExitDecision: CaseIterable, Identifiable {
        case letGo
        case plan
        case repark

        var id: Self { self }

        var title: String {
            switch self {
            case .letGo: String(localized: "Let it go")
            case .plan: String(localized: "Make a plan")
            case .repark: String(localized: "Park it again")
            }
        }

        var detail: String {
            switch self {
            case .letGo: String(localized: "It's out of the lot. Drive away.")
            case .plan: String(localized: "Turn it into one small next step.")
            case .repark: String(localized: "Not ready yet. Bring it back at the next Worry Time.")
            }
        }
    }

    private var trimmedStep: String {
        nextStep.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canFinish: Bool {
        guard let decision else { return false }
        switch decision {
        case .repark: return true
        case .letGo: return fearResult != nil
        case .plan: return fearResult != nil && !trimmedStep.isEmpty
        }
    }

    private var finishTitle: String {
        decision == .repark ? String(localized: "Park it again") : String(localized: "Drive out")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    sessionBanner

                    TicketView(worry: worry, isRevealed: true)
                        .leeoBurnAway(progress: burn)
                        .id("ticket")

                    FormSection(title: "Did what you feared actually happen?") {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(FearResult.allCases) { result in
                                ChoiceChip(
                                    title: result.title,
                                    systemImage: result.symbol,
                                    isSelected: fearResult == result
                                ) { fearResult = result }
                            }
                        }
                    }

                    FormSection(title: "How loud is it now?") {
                        IntensityPicker(value: $intensityNow, range: 0...5)
                    }

                    FormSection(title: "What do you want to do with it?") {
                        VStack(spacing: 10) {
                            // Pro: 자꾸 돌아오는 걱정은 미루기보다 한 걸음이 잘 듣는다.
                            if store.isPro && worry.keepsComingBack {
                                Label("This worry keeps coming back. One small next step often helps it leave.",
                                      systemImage: "arrow.triangle.2.circlepath")
                                    .font(.body)
                                    .foregroundStyle(Theme.lineYellow)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            ForEach(ExitDecision.allCases) { option in
                                SelectableRow(
                                    title: option.title,
                                    detail: option.detail,
                                    isSelected: decision == option
                                ) { decision = option }
                            }
                            if decision == .plan {
                                TextField("One small next step", text: $nextStep, axis: .vertical)
                                    .lineLimit(2...4)
                                    .padding(14)
                                    .background(Theme.asphaltLight, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }
                    }

                    Button(action: finish) {
                        Label(finishTitle, systemImage: "arrow.up.forward")
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: Theme.readyGreen))
                    .disabled(!canFinish)
                    .opacity(canFinish ? 1 : 0.4)
                }
                .padding(20)
                .scrollTargetLayout()
            }
            .scrollPosition(id: $scrollTarget, anchor: .top)
            #if !os(visionOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
            // 피사계 심도: 첫 출차 소감을 묻는 동안 게이트가 뒤로 물러난다.
            .leeoDepth(askingFeedback)
            .background(Theme.asphalt.ignoresSafeArea())
            .navigationTitle("Exit Gate · P\(worry.spotNumber)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Later", systemImage: "xmark") }
                }
            }
            .onAppear { intensityNow = worry.intensityBefore }
            #if !os(visionOS)
            .sensoryFeedback(.success, trigger: finished)
            #endif
            .sheet(isPresented: $askingFeedback) {
                FirstExitFeedbackView(worry: worry) {
                    askingFeedback = false
                    dismiss()
                }
            }
        }
    }

    private var sessionBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "timer")
                .font(.title2)
                .foregroundStyle(Theme.lineYellow)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Worry Time")
                    .font(.headline)
                Text("Give it your full attention. It's the only thing to do right now.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(timerInterval: session, countsDown: true)
                .font(.title3.monospacedDigit().weight(.semibold))
                .foregroundStyle(Theme.lineYellow)
        }
        .padding(14)
        .background(Theme.asphaltLight, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// 방금 내보낸 것이 이 사람의 첫 출차인가. 기록은 iCloud 로 따라오므로, 다시 깔거나 새 기기로 옮긴
    /// 사람에게 "첫 출차" 를 또 묻지 않으려면 기기에만 남는 표시가 아니라 기록을 봐야 한다.
    /// 이 기기에서 한 번 첫 출차로 센 뒤에는(`askedFirstExitFeedback`) 기록을 지워 하나만 남아도 다시 세지 않는다.
    private var isFirstExit: Bool {
        guard !askedFirstExitFeedback else { return false }
        let reviewed = WorryStatus.reviewed.rawValue
        let exited = FetchDescriptor<Worry>(predicate: #Predicate { $0.statusRaw == reviewed })
        return (try? modelContext.fetchCount(exited)) == 1
    }

    private func finish() {
        guard canFinish, !finished, let decision else { return }
        let ticketID = worry.ticketID
        let spot = worry.spotNumber

        switch decision {
        case .repark:
            let next = WorryTime.next(hour: worryHour, minute: worryMinute, minimumLead: 2 * 60 * 60)
            worry.exitAt = next
            worry.reparkCount += 1
            Task {
                await NotificationManager.scheduleExit(ticketID: ticketID, spot: spot, at: next)
            }
        case .letGo, .plan:
            worry.fearResult = fearResult
            worry.intensityAfter = intensityNow
            worry.outcome = decision == .plan ? .plan : .letGo
            worry.actionStep = decision == .plan ? trimmedStep : nil
            worry.reviewedAt = .now
            worry.status = .reviewed
            NotificationManager.cancel(ticketID: ticketID)
            // 걱정 하나를 돌아보고 출차시켰다 — 리뷰를 물어도 되는 때의 근거
            LeeoEngagement.shared.registerSignificantEvent()
        }

        try? modelContext.save()
        finished = true
        // 두려워한 일이 일어나지 않았다 — 가장 고마운 순간에 내 숫자를 주차장 맨 위에 올린다.
        if decision != .repark, fearResult == .didNotHappen {
            ExitGate.shared.tally = InsightsSummary.tally(in: modelContext)
        }

        // 놓아 보낸 걱정만 태운다 — 주차권을 화면에 올리고, 다 탄 뒤에 닫는다.
        // 계획으로 바꿨거나 다시 주차한 걱정은 남아 있으니 태우지 않는다.
        guard decision == .letGo, !reduceMotion else {
            wrapUp(decision)
            return
        }
        Task {
            withAnimation(.easeInOut(duration: 0.3)) { scrollTarget = "ticket" }
            try? await Task.sleep(for: .seconds(0.35))
            withAnimation(.easeIn(duration: 1.1)) { burn = 1 }
            try? await Task.sleep(for: .seconds(1.25))
            wrapUp(decision)
        }
    }

    private func wrapUp(_ decision: ExitDecision) {
        if decision != .repark && isFirstExit {
            askedFirstExitFeedback = true
            // 핵심 행동: 처음으로 걱정을 빼냈다. 첫 출차 소감과 같은 판정 하나로 사람마다 한 번만 나간다.
            LeeoAnalyticsCenter.track(.coreAction("exit"))
            askingFeedback = true
        } else {
            dismiss()
        }
    }
}

#if DEBUG
extension ExitGateView {
    /// Screenshot mode: a review already in progress.
    init(worry: Worry, fearResult: FearResult) {
        self.worry = worry
        _fearResult = State(initialValue: fearResult)
    }
}
#endif
