import SwiftUI
import SwiftData
import LeeoKit

/// 지금 화면(인사이트 카드 + 딱지 달린 줄). 새 디자인 미리 써 보기(`design.new`)를 켜지 않았을 때 보인다.
/// 새 짜임을 모두에게 낼 때 이 파일을 지운다.
struct LegacyExitLogView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(StoreManager.self) private var store

    @Query(filter: #Predicate<Worry> { $0.statusRaw == "reviewed" })
    private var reviewedWorries: [Worry]

    @Query(sort: \ExperienceFeedback.createdAt)
    private var feedback: [ExperienceFeedback]

    @State private var showingPaywall = false

    private var history: [Worry] {
        reviewedWorries.sorted { ($0.reviewedAt ?? .distantPast) > ($1.reviewedAt ?? .distantPast) }
    }

    /// Tip-ask moments; App Store screenshots show the log itself instead.
    private var tipMoments: [LeeoTipMoment] {
        #if DEBUG
        if ScreenshotScene.current != nil { return [] }
        #endif
        return WorryParkingTipMoments.reached(exitedCount: history.count)
    }

    var body: some View {
        NavigationStack {
            Group {
                if history.isEmpty && feedback.isEmpty {
                    ContentUnavailableView(
                        "No exits yet",
                        systemImage: "car.side",
                        description: Text("Worries you review at the exit gate land here. Over time you'll see how many of them actually happened.")
                    )
                } else {
                    List {
                        if !history.isEmpty {
                            Section {
                                // 내 숫자 한 줄은 누구에게나 보인다.
                                if let rate = InsightsSummary(worries: history).didNotHappenRate {
                                    RateLine(rate: rate)
                                        .listRowBackground(Theme.asphaltLight)
                                }
                                InsightsCard(
                                    summary: InsightsSummary(worries: history),
                                    isUnlocked: store.isPro
                                ) { showingPaywall = true }
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                                if store.isPro {
                                    InsightsExtras(history: history)
                                        .listRowInsets(EdgeInsets(top: 16, leading: 0, bottom: 0, trailing: 0))
                                        .listRowBackground(Color.clear)
                                        .listRowSeparator(.hidden)
                                }
                            }
                        }

                        // 출차한 걱정이 쌓였을 때, 이미 Pro 인 사람에게만 드물게 응원을 부탁한다.
                        // 이번 주 돌아보기 · 다음 행동이 첫 화면에 보이도록 그 아래에 둔다.
                        // 아직 Pro 가 아닌 사람에게는 페이월이 맞는 길이다.
                        if store.isPro {
                            LeeoTipAskSlot<WorryParkingSpec>(tipJar: WorryParkingSpec.tipJar,
                                                             reached: tipMoments)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        }

                        if !feedback.isEmpty {
                            Section("Your experience") {
                                ForEach(feedback) { entry in
                                    ExperienceRow(entry: entry)
                                        .listRowBackground(Theme.asphaltLight)
                                }
                            }
                        }

                        if !history.isEmpty {
                            Section("History") {
                                ForEach(history) { worry in
                                    ExitLogRow(worry: worry)
                                        .listRowBackground(Theme.asphaltLight)
                                }
                                .onDelete(perform: delete)
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            // 피사계 심도: Pro 안내가 뜬 동안 기록이 뒤로 물러난다.
            .leeoDepth(showingPaywall)
            .background(Theme.asphalt.ignoresSafeArea())
            .navigationTitle("Exit Log")
            .toolbarBackground(Theme.asphalt, for: .navigationBar)
            .toolbar {
                // 기본 내보내기 — 누구에게나 연다. 내가 적은 것은 내가 가져갈 수 있어야 한다.
                if !history.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: ExitLogExport.text(history)) {
                            Label("Export as text", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .sheet(isPresented: $showingPaywall) {
                PaywallView(highlight: .insights)
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        let items = history
        for index in offsets {
            modelContext.delete(items[index])
        }
        try? modelContext.save()
    }
}

struct ExitLogRow: View {
    let worry: Worry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("P\(worry.spotNumber) · #\(worry.ticketNumber)")
                    .font(.body.monospaced())
                    .foregroundStyle(Theme.lineYellow)
                Spacer()
                if let reviewedAt = worry.reviewedAt {
                    Text(reviewedAt, format: .dateTime.month(.abbreviated).day())
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }

            Text(worry.text)
                .font(.body)
                .lineLimit(3)
                .privacySensitive()

            // Tags stack when they don't fit on one line (large text sizes).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { tags }
                VStack(alignment: .leading, spacing: 6) { tags }
            }

            if let step = worry.actionStep {
                Label {
                    Text(step)
                } icon: {
                    Image(systemName: "arrow.turn.down.right")
                        .flipsForRightToLeftLayoutDirection(true)
                }
                .font(.body)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var tags: some View {
        if let result = worry.fearResult {
            Tag(text: result.title, color: result.color)
        }
        if let after = worry.intensityAfter {
            Tag(text: String(localized: "Level \(worry.intensityBefore) → \(after)"), color: .gray)
        }
        if let outcome = worry.outcome {
            Tag(text: outcome.title, color: Theme.signBlue)
        }
    }
}
