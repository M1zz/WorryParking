import SwiftUI
import SwiftData
import Charts
import LeeoKit

struct ExitLogView: View {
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
                        // 출차한 걱정이 쌓였을 때, 이미 Pro 인 사람에게만 드물게 응원을 부탁한다.
                        // 아직 Pro 가 아닌 사람에게는 페이월이 맞는 길이다.
                        if store.isPro {
                            LeeoTipAskSlot<WorryParkingSpec>(tipJar: WorryParkingSpec.tipJar,
                                                             reached: tipMoments)
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        }
                        if !history.isEmpty {
                            Section {
                                InsightsCard(
                                    summary: InsightsSummary(worries: history),
                                    isUnlocked: store.isPro
                                ) { showingPaywall = true }
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                            }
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Read outside the chart, which is always laid out left to right.
    @Environment(\.layoutDirection) private var layoutDirection
    /// Arabic letters are taller than the axis expects and run into its grid lines,
    /// so right-to-left languages label each bar directly instead.
    private var usesBarLabels: Bool { layoutDirection == .rightToLeft }

    /// Three tiles side by side, stacked at accessibility text sizes.
    private var tileLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            tileLayout {
                StatTile(value: summary.total.formatted(), label: String(localized: "Exited"))
                StatTile(
                    value: summary.didNotHappenRate.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "–",
                    label: String(localized: "Didn't happen")
                )
                StatTile(
                    value: summary.averageDrop.map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "–",
                    label: String(localized: "Avg. level drop")
                )
            }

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
                    .font(.footnote)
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
                        Text("See how many of your worries actually happened")
                            .font(.subheadline.weight(.semibold))
                            .multilineTextAlignment(.center)
                        Text("Unlock Insights with Pro")
                            .font(.caption.weight(.bold))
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

struct ExitLogRow: View {
    let worry: Worry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("P\(worry.spotNumber) · #\(worry.ticketNumber)")
                    .font(.caption.monospaced())
                    .foregroundStyle(Theme.lineYellow)
                Spacer()
                if let reviewedAt = worry.reviewedAt {
                    Text(reviewedAt, format: .dateTime.month(.abbreviated).day())
                        .font(.caption)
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
                .font(.subheadline)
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

/// What the user said about postponing, played back to them.
struct ExperienceRow: View {
    let entry: ExperienceFeedback

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.moment.title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(entry.createdAt, format: .dateTime.month(.abbreviated).day())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { tags }
                VStack(alignment: .leading, spacing: 6) { tags }
            }
            if !entry.note.isEmpty {
                Text(entry.note)
                    .font(.subheadline)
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
