import Foundation
import SwiftData

struct ResultCount: Identifiable {
    let result: FearResult
    let count: Int
    var id: FearResult { result }
}

struct InsightsSummary {
    let total: Int
    let didNotHappenRate: Double?
    /// 일어났는지 아닌지 판가름이 난 걱정 수 ("아직 모름" 은 뺀다).
    let decidedCount: Int
    let averageDrop: Double?
    let resultCounts: [ResultCount]

    init(worries: [Worry]) {
        total = worries.count

        let results = worries.compactMap(\.fearResult)
        resultCounts = FearResult.allCases.map { result in
            ResultCount(result: result, count: results.filter { $0 == result }.count)
        }

        let decided = results.filter { $0 != .notYet }
        decidedCount = decided.count
        if decided.isEmpty {
            didNotHappenRate = nil
        } else {
            didNotHappenRate = Double(decided.filter { $0 == .didNotHappen }.count) / Double(decided.count)
        }

        let drops: [Double] = worries.compactMap { worry in
            guard let after = worry.intensityAfter else { return nil }
            return Double(worry.intensityBefore - after)
        }
        averageDrop = drops.isEmpty ? nil : drops.reduce(0, +) / Double(drops.count)
    }
}

extension InsightsSummary {
    /// 내 숫자 한 줄: "86% of the worries you checked didn't happen." 누구에게나 보인다.
    static func rateLine(_ rate: Double) -> String {
        let percent = rate.formatted(.percent.precision(.fractionLength(0)))
        return String(localized: "\(percent) of the worries you checked didn't happen.",
                      comment: "The user's own tally. %@ = a percentage such as 86%")
    }

    /// 출차 직후 보여 줄 비율. 판가름 난 걱정이 셋은 돼야 숫자가 말이 된다.
    static func tally(in context: ModelContext) -> Double? {
        let reviewed = WorryStatus.reviewed.rawValue
        let exited = FetchDescriptor<Worry>(predicate: #Predicate { $0.statusRaw == reviewed })
        let summary = InsightsSummary(worries: (try? context.fetch(exited)) ?? [])
        return summary.decidedCount >= 3 ? summary.didNotHappenRate : nil
    }

    /// 지난 이레 동안 내보낸 걱정만.
    static func thisWeek(_ worries: [Worry], now: Date = .now) -> InsightsSummary {
        let start = now.addingTimeInterval(-7 * 24 * 60 * 60)
        return InsightsSummary(worries: worries.filter { ($0.reviewedAt ?? .distantPast) > start })
    }
}
