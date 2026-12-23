//
//  ParkingSnapshot.swift
//  앱이 적고 위젯이 읽는 주차장 한 장. **걱정 글은 절대 담지 않는다** — 출차 시각만 있다.
//

import Foundation

struct ParkingSnapshot: Codable, Equatable {
    /// 주차된 걱정마다의 출차 시각 (이른 것부터).
    var exits: [Date] = []

    static let kind = "ParkedWorries"
    static let group = "group.com.devkoan.worryparking"
    private static let key = "parkingSnapshot"

    func ready(at date: Date) -> Int { exits.filter { $0 <= date }.count }
    func nextExit(after date: Date) -> Date? { exits.filter { $0 > date }.min() }

    static func load(from defaults: UserDefaults? = UserDefaults(suiteName: group)) -> ParkingSnapshot {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(Self.self, from: $0) } ?? ParkingSnapshot()
    }

    /// 바뀌었을 때만 적고 true 를 돌려준다.
    func save(to defaults: UserDefaults? = UserDefaults(suiteName: group)) -> Bool {
        guard self != Self.load(from: defaults) else { return false }
        defaults?.set(try? JSONEncoder().encode(self), forKey: Self.key)
        return true
    }
}
