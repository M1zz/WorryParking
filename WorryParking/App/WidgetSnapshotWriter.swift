//
//  WidgetSnapshotWriter.swift
//  주차장이 바뀔 때마다 위젯이 읽을 한 장을 다시 적는다 (→ WorryParkingWidget/ParkingSnapshot.swift).
//  위젯은 아이폰에만 있다 — visionOS 에서는 아무것도 하지 않는다.
//

import Foundation
import SwiftData
import WidgetKit

enum WidgetSnapshotWriter {
    @MainActor static func refresh(_ container: ModelContainer) {
        #if os(iOS)
        let parked = WorryStatus.parked.rawValue
        let found = FetchDescriptor<Worry>(predicate: #Predicate { $0.statusRaw == parked },
                                           sortBy: [SortDescriptor(\.exitAt)])
        // 새 컨텍스트로 읽는다 — Siri · 워치가 다른 컨텍스트에 적은 것도 보이게.
        guard let worries = try? ModelContext(container).fetch(found) else { return }
        if ParkingSnapshot(exits: worries.map(\.exitAt)).save() {
            WidgetCenter.shared.reloadTimelines(ofKind: ParkingSnapshot.kind)
        }
        #endif
    }
}
