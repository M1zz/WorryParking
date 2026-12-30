//
//  ExitTally.swift
//  WorryParking
//
//  내 숫자 한 줄("걱정의 86%는 일어나지 않았어요")과, Pro 가 인사이트 아래에 더 보는 것.
//
//  **숫자 하나는 누구에게나 보인다.** 걱정이 얼마나 자주 틀리는지가 이 앱이 한 약속이라, 그 답은 무료다.
//  Pro 는 그 뒤를 본다: 이번 주, 결과별 갈래, 강도 변화, 계획으로 적은 한 걸음 챙기기.
//

import SwiftUI
import SwiftData
import LeeoKit

/// 내 숫자 한 줄. 출차 기록 맨 위와 주차장의 출차 직후 띠에 선다.
struct RateLine: View {
    let rate: Double

    var body: some View {
        Label {
            Text(InsightsSummary.rateLine(rate))
                .leeoRolling(rate)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "checkmark.seal.fill")
                .foregroundStyle(Theme.readyGreen)
        }
        .font(.body)
    }
}

/// 출차 직후 주차장 맨 위에 서는 띠. "일어나지 않았다" 로 내보낸 바로 뒤, 지금까지의 비율을 보여 준다.
/// 무료면 누르면 인사이트 안내가 열리고, Pro 면 누르면 물러난다. 다음 걱정을 꺼낼 때도 물러난다.
struct ExitTallyBanner: View {
    @Environment(StoreManager.self) private var store
    @State private var showingPaywall = false
    private let gate = ExitGate.shared

    var body: some View {
        if let rate = gate.tally {
            Button {
                if store.isPro { gate.tally = nil } else { showingPaywall = true }
            } label: {
                HStack(spacing: 12) {
                    RateLine(rate: rate)
                    if !store.isPro {
                        Image(systemName: "chevron.forward")
                            .foregroundStyle(.secondary)
                            .flipsForRightToLeftLayoutDirection(true)
                            .accessibilityHidden(true)
                    }
                }
                .padding(14)
                .background(Theme.asphaltLight, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(store.isPro ? Text(verbatim: "") : Text("Exit insights"))
            .sheet(isPresented: $showingPaywall, onDismiss: { gate.tally = nil }) {
                PaywallView(highlight: .insights, source: "after_exit")
            }
        }
    }
}

/// 숫자 셋: 출차한 수, 일어나지 않은 비율, 평균 강도 변화. 큰 글자에서는 세로로 쌓는다.
struct InsightTiles: View {
    let summary: InsightsSummary
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
    }

    var body: some View {
        layout {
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
    }
}

/// Pro 가 인사이트 카드 아래에 더 보는 것: 이번 주, 그리고 아직 하지 않은 한 걸음.
struct InsightsExtras: View {
    let history: [Worry]
    @Environment(\.modelContext) private var modelContext

    private var openPlans: [Worry] { history.filter(\.hasOpenPlan) }

    var body: some View {
        let week = InsightsSummary.thisWeek(history)
        VStack(alignment: .leading, spacing: 24) {
            if week.total > 0 {
                FormSection(title: "This week") {
                    InsightTiles(summary: week)
                        .padding(16)
                        .background(Theme.asphaltLight, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
            if !openPlans.isEmpty {
                FormSection(title: "Your next steps") {
                    VStack(spacing: 0) {
                        ForEach(openPlans) { worry in
                            Button {
                                withAnimation {
                                    worry.actionDoneAt = .now
                                    try? modelContext.save()
                                }
                            } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 12) {
                                    Image(systemName: "circle")
                                        .foregroundStyle(Theme.lineYellow)
                                        .accessibilityHidden(true)
                                    Text(worry.actionStep ?? "")
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .privacySensitive()
                                }
                                .font(.body)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(Text("Mark as done"))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(Theme.asphaltLight, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        }
    }
}
