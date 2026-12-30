//
//  ParkedWorriesWidget.swift
//  홈 화면 · 잠금 화면 위젯 — 무료. 주차된 걱정 수와 다음 출차 시각만 보인다. 걱정 글은 보이지 않는다.
//

import SwiftUI
import WidgetKit

struct ParkedEntry: TimelineEntry {
    let date: Date
    let snapshot: ParkingSnapshot

    var ready: Int { snapshot.ready(at: date) }
    var parked: Int { snapshot.exits.count }
    var next: Date? { snapshot.nextExit(after: date) }
}

struct ParkedProvider: TimelineProvider {
    func placeholder(in context: Context) -> ParkedEntry { sample }

    func getSnapshot(in context: Context, completion: @escaping (ParkedEntry) -> Void) {
        completion(context.isPreview ? sample : ParkedEntry(date: .now, snapshot: .load()))
    }

    /// 출차 시각마다 한 장씩 — 앱을 열지 않아도 때가 되면 '출차 준비 완료' 로 바뀐다.
    func getTimeline(in context: Context, completion: @escaping (Timeline<ParkedEntry>) -> Void) {
        let snapshot = ParkingSnapshot.load(), now = Date.now
        let moments = [now] + Set(snapshot.exits.filter { $0 > now }).sorted().prefix(30)
        completion(Timeline(entries: moments.map { ParkedEntry(date: $0, snapshot: snapshot) }, policy: .never))
    }

    private var sample: ParkedEntry {
        let six = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now) ?? .now
        return ParkedEntry(date: six.addingTimeInterval(-3600), snapshot: ParkingSnapshot(exits: [six, six, six]))
    }
}

struct ParkedWorriesView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ParkedEntry

    /// 한 줄로 줄인 지금 상태: 비었음 → 출차 준비 → 다음 출차 시각.
    private var status: Text {
        if entry.parked == 0 { return Text("The lot is empty. No worries parked.") }
        if entry.ready > 0 { return Text("Ready for pickup") }
        if let next = entry.next { return Text("Parked until \(next.formatted(date: .omitted, time: .shortened))") }
        return Text("Parked Worries")
    }

    private var count: Int { entry.ready > 0 ? entry.ready : entry.parked }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label { entry.ready > 0 ? status : Text("\(entry.parked) parked") } icon: { Image(systemName: "parkingsign.circle") }
        case .accessoryCircular:
            VStack(spacing: 0) {
                Image(systemName: entry.ready > 0 ? "bell.fill" : "parkingsign")
                Text(verbatim: "\(count)").font(.title2.bold())
            }
            .widgetAccentable()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.ready > 0 ? status : Text("\(entry.parked) parked"))
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label { Text("\(entry.parked) parked") } icon: { Image(systemName: "parkingsign.circle.fill") }
                    .font(.headline)
                    .widgetAccentable()
                if entry.parked > 0 { status.font(.body).lineLimit(2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            // 숫자가 주인공. 상태 글은 줄이지 않고 여러 줄로 접히게 두려고 그림과 숫자를 한 줄에 놓는다
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Image(systemName: "parkingsign.square.fill")
                        .font(.largeTitle)
                        .foregroundStyle(.white, Color(red: 0.16, green: 0.42, blue: 0.85))
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                    if entry.parked > 0 {
                        Text(verbatim: "\(count)")
                            .font(.system(size: 44, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .accessibilityLabel(Text("\(entry.parked) parked"))
                    }
                }
                Spacer(minLength: 0)
                status
                    .font(.body.weight(.semibold))
                    .foregroundStyle(entry.ready > 0 ? Color(red: 0.45, green: 0.86, blue: 0.55) : Color(red: 1, green: 0.8, blue: 0.2))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .dynamicTypeSize(.large)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

@main
struct ParkedWorriesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ParkingSnapshot.kind, provider: ParkedProvider()) { entry in
            ParkedWorriesView(entry: entry)
                .containerBackground(Color(red: 0.13, green: 0.14, blue: 0.16), for: .widget)
        }
        .configurationDisplayName("Parked Worries")
        .description("How many are parked and when the next one leaves. Your worry text never shows.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
