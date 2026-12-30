import SwiftUI
import SwiftData
import Charts
import LeeoKit

/// 출차 기록 탭. 새 디자인 미리 써 보기(`design.new`)가 켜져 있으면 장부 짜임, 아니면 지금 화면.
struct ExitLogView: View {
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    var body: some View {
        if newDesign { LedgerExitLogView() } else { LegacyExitLogView() }
    }
}

/// 새 짜임 "출차 장부": 한 줄에 날짜 · 걱정 · 결과만.
/// - 늘 떠 있던 인사이트 카드(숫자 셋 + 막대)는 맨 위 한 줄 안으로 옮겼다.
/// - 칸 번호 · 주차권 번호, 알약 딱지는 뺐다. 결과는 글 한 줄로 읽힌다.
/// - 노랑은 누를 수 있는 것에만 쓴다.
struct LedgerExitLogView: View {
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
                    list
                }
            }
            // 피사계 심도: Pro 안내가 뜬 동안 장부가 뒤로 물러난다.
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

    private var list: some View {
        List {
            if !history.isEmpty {
                Section {
                    // 내 숫자 한 줄은 누구에게나 보인다.
                    if let rate = InsightsSummary(worries: history).didNotHappenRate {
                        RateLine(rate: rate)
                            .listRowBackground(Color.clear)
                    }
                    insightsRow
                        .listRowBackground(Color.clear)
                }

                // 출차한 걱정이 쌓였을 때, 이미 Pro 인 사람에게만 드물게 응원을 부탁한다.
                // 내 숫자와 인사이트로 가는 줄을 밀어내지 않도록 그 아래에 둔다.
                if store.isPro {
                    LeeoTipAskSlot<WorryParkingSpec>(tipJar: WorryParkingSpec.tipJar, reached: tipMoments)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                Section("History") {
                    ForEach(history) { worry in
                        LedgerRow(worry: worry)
                            .listRowBackground(Color.clear)
                            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    }
                    .onDelete(perform: delete)
                }
            }

            if !feedback.isEmpty {
                Section("Your experience") {
                    ForEach(feedback) { entry in
                        LedgerExperienceRow(entry: entry)
                            .listRowBackground(Color.clear)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    /// 인사이트는 한 단계 안에 있다. Pro 가 아니면 같은 줄이 요금제를 연다.
    @ViewBuilder
    private var insightsRow: some View {
        if store.isPro {
            NavigationLink("Exit insights") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        // 컷의 호흡: 핵심 숫자가 먼저, 이번 주와 다음 한 걸음이 뒤따라 들어온다.
                        InsightsCard(summary: InsightsSummary(worries: history), isUnlocked: true) {}
                            .leeoStagger(0)
                        InsightsExtras(history: history)
                            .leeoStagger(1)
                    }
                    .padding(20)
                }
                .background(Theme.asphalt.ignoresSafeArea())
                .navigationTitle("Exit insights")
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(Theme.asphalt, for: .navigationBar)
            }
        } else {
            Button {
                showingPaywall = true
            } label: {
                HStack {
                    Text("Exit insights")
                    Spacer()
                    Image(systemName: "lock.fill")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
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

/// 장부 한 줄: 날짜, 걱정, 결과.
private struct LedgerRow: View {
    let worry: Worry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let reviewedAt = worry.reviewedAt {
                Text(reviewedAt, format: .dateTime.month(.abbreviated).day())
                    .font(.body.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Text(worry.text)
                .font(.body)
                .lineLimit(3)
                .privacySensitive()

            // 한 줄에 안 들어가면(큰 글씨) 아래로 내린다.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { result }
                VStack(alignment: .leading, spacing: 2) { result }
            }
            .font(.body)

            if let step = worry.actionStep, !step.isEmpty {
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
    private var result: some View {
        if let fear = worry.fearResult {
            Text(fear.title)
                .fontWeight(.semibold)
                .foregroundStyle(fear == .notYet ? Color.secondary : fear.color)
        }
        if let after = worry.intensityAfter {
            Text("Level \(worry.intensityBefore) → \(after)")
                .foregroundStyle(.secondary)
        }
        if let outcome = worry.outcome {
            Text(outcome.title)
                .foregroundStyle(.secondary)
        }
    }
}

/// 미루기를 해 보고 남긴 말. 장부와 같은 모양으로.
private struct LedgerExperienceRow: View {
    let entry: ExperienceFeedback

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.createdAt, format: .dateTime.month(.abbreviated).day())
                .font(.body.monospacedDigit())
                .foregroundStyle(.secondary)
            Text(entry.moment.title)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { result }
                VStack(alignment: .leading, spacing: 2) { result }
            }
            .font(.body)
            if !entry.note.isEmpty {
                Text(entry.note)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .privacySensitive()
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var result: some View {
        Text(entry.feeling.title(for: entry.moment))
            .fontWeight(.semibold)
            .foregroundStyle(entry.feeling == .same ? Color.secondary : entry.feeling.color)
        Text("Level \(entry.levelBefore) → \(entry.levelAfter)")
            .foregroundStyle(.secondary)
    }
}

/// 출차 기록을 그대로 읽히는 글로. 메모 · 메일 · 상담 때 보여 주기 좋게, 최근 것부터.
enum ExitLogExport {
    static func text(_ worries: [Worry]) -> String {
        let entries = worries.map { worry -> String in
            var lines: [String] = []
            let date = (worry.reviewedAt ?? worry.parkedAt).formatted(date: .abbreviated, time: .omitted)
            lines.append("\(date) · P\(worry.spotNumber.formatted()) · #\(worry.ticketNumber)")
            lines.append(worry.text)
            if let result = worry.fearResult {
                lines.append(result.title)
            }
            if let after = worry.intensityAfter {
                lines.append(String(localized: "Level \(worry.intensityBefore) → \(after)"))
            }
            if let outcome = worry.outcome {
                lines.append(outcome.title)
            }
            if let step = worry.actionStep, !step.isEmpty {
                lines.append(String(localized: "Next step: \(step)"))
            }
            return lines.joined(separator: "\n")
        }
        return ([String(localized: "Worry Parking · Exit Log")] + entries).joined(separator: "\n\n")
    }
}

struct InsightsCard: View {
    let summary: InsightsSummary
    let isUnlocked: Bool
    let onUnlock: () -> Void
    /// Read outside the chart, which is always laid out left to right.
    @Environment(\.layoutDirection) private var layoutDirection
    /// Arabic letters are taller than the axis expects and run into its grid lines,
    /// so right-to-left languages label each bar directly instead.
    private var usesBarLabels: Bool { layoutDirection == .rightToLeft }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            InsightTiles(summary: summary)

            Chart(summary.resultCounts) { item in
                BarMark(
                    x: .value("Count", item.count),
                    y: .value("Result", item.result.title),
                    height: usesBarLabels ? .fixed(12) : .automatic
                )
                .foregroundStyle(item.result.color)
                .annotation(position: .trailing) {
                    Text("\(item.count)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .annotation(position: .top, alignment: .leading) {
                    if usesBarLabels {
                        Text(item.result.title)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(usesBarLabels ? .hidden : .automatic)
            .frame(height: 150)
            // Bar lengths are amounts, not reading order: keep the chart left to right in every language.
            .environment(\.layoutDirection, .leftToRight)

            // The tile and the bars already say the rate; the line only speaks while there is none yet.
            if summary.didNotHappenRate == nil {
                Text("Keep parking. Patterns show up after a few exits.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .blur(radius: isUnlocked ? 0 : 8)
        .accessibilityHidden(!isUnlocked)
        .overlay {
            if !isUnlocked {
                Button(action: onUnlock) {
                    VStack(spacing: 8) {
                        Image(systemName: "lock.fill")
                            .font(.title2)
                        Text("See your week, your patterns and the plans you made")
                            .font(.body.weight(.semibold))
                            .multilineTextAlignment(.center)
                        Text("Unlock Insights with Pro")
                            .font(.body.weight(.bold))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Theme.lineYellow, in: Capsule())
                    }
                    .padding(20)
                }
                .buttonStyle(.plain)
            }
        }
        .background(Theme.asphaltLight, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// What the user said about postponing, played back to them.
struct ExperienceRow: View {
    let entry: ExperienceFeedback

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.moment.title)
                    .font(.body.weight(.semibold))
                Spacer()
                Text(entry.createdAt, format: .dateTime.month(.abbreviated).day())
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { tags }
                VStack(alignment: .leading, spacing: 6) { tags }
            }
            if !entry.note.isEmpty {
                Text(entry.note)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .privacySensitive()
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var tags: some View {
        Tag(text: entry.feeling.title(for: entry.moment), color: entry.feeling.color)
        Tag(text: String(localized: "Level \(entry.levelBefore) → \(entry.levelAfter)"), color: .gray)
    }
}
