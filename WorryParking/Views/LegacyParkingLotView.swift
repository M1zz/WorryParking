import SwiftUI
import SwiftData
import LeeoKit

struct ParkingRequest: Identifiable {
    let spot: Int
    var id: Int { spot }
}

/// 지금 화면(바둑판 주차장). 설정 ▸ 앞으로 만들 기능 ▸ 새 디자인 미리 써 보기(`design.new`)를 켜지 않았을 때 보인다.
/// 새 짜임을 모두에게 낼 때 이 파일을 지운다(`ParkingRequest` 는 ParkingLotView.swift 로 옮긴다).
struct LegacyParkingLotView: View {
    @Environment(StoreManager.self) private var store
    @Environment(ExitGate.self) private var exitGate
    @AppStorage(SettingsKey.worryHour) private var worryHour = WorryTime.defaultHour
    @AppStorage(SettingsKey.worryMinute) private var worryMinute = WorryTime.defaultMinute

    @Query(filter: #Predicate<Worry> { $0.statusRaw == "parked" }, sort: \Worry.exitAt)
    private var parked: [Worry]

    @State private var parkingRequest: ParkingRequest?
    @State private var inspecting: Worry?
    @State private var showingPaywall = false

    private var isAtFreeLimit: Bool {
        !store.isPro && parked.count >= AppConfig.freeSpotLimit
    }

    private var spotCount: Int {
        let highest = parked.map(\.spotNumber).max() ?? 0
        let needed: Int
        if store.isPro {
            needed = max(6, parked.count + 2, highest)
        } else {
            // Free lot shows its spots plus one locked "Pro" teaser spot.
            needed = max(AppConfig.freeSpotLimit + 1, highest)
        }
        return needed + (needed % 2)
    }

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 15)) { context in
                lotContent(now: context.date)
            }
            .background(Theme.asphalt.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) { parkButton }
            // 피사계 심도: 주차권 · 주차하기 · Pro 안내가 뜬 동안 주차장이 뒤로 물러난다. 물러난 가장자리는 같은 아스팔트로 채운다.
            .leeoDepth(parkingRequest != nil || inspecting != nil || showingPaywall)
            .background(Theme.asphalt.ignoresSafeArea())
            // 펼친 아이폰 듀오의 탭 막대 자리. NavigationStack 안에서 비워야 주차하기 버튼이 막대 위로 올라간다.
            .foldTabBarRoom()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $parkingRequest) { request in
                ParkWorryView(spot: request.spot)
            }
            .sheet(item: $inspecting) { worry in
                ParkedTicketSheet(worry: worry)
            }
            // 게이트가 열리면(일찍 꺼내기 · 알림) 위에 떠 있던 주차권과 Pro 안내는 비켜 준다.
            .onChange(of: exitGate.worry) { _, worry in
                guard worry != nil else { return }
                inspecting = nil
                showingPaywall = false
            }
            .sheet(isPresented: $showingPaywall) {
                PaywallView(highlight: .spots, isLotFull: isAtFreeLimit,
                            freeable: isAtFreeLimit ? ExitGate.worryToFree(in: parked) : nil)
            }
        }
    }

    // MARK: - Sections

    private func lotContent(now: Date) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header(now: now)
                ExitTallyBanner()
                lotGrid(now: now)
            }
            .padding(20)
        }
    }

    private func header(now: Date) -> some View {
        let next = WorryTime.next(hour: worryHour, minute: worryMinute, after: now, minimumLead: 0)
        let usage: String = store.isPro
            ? String(localized: "\(parked.count) parked")
            : String(localized: "\(parked.count) of \(AppConfig.freeSpotLimit) spots used")
        return HStack(spacing: 14) {
            ParkingSign(size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(usage)
                    .font(.headline)
                    .leeoRolling(parked.count)
                Text("Next Worry Time: \(WorryTime.describe(next))")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func lotGrid(now: Date) -> some View {
        let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        return LazyVGrid(columns: columns, spacing: 18) {
            ForEach(1...spotCount, id: \.self) { number in
                let worry = parked.first { $0.spotNumber == number }
                let locked = worry == nil && !store.isPro && number > AppConfig.freeSpotLimit
                Button {
                    handleTap(spot: number, worry: worry, locked: locked, now: now)
                } label: {
                    ParkingSpotView(number: number, worry: worry, isLocked: locked, now: now)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var parkButton: some View {
        Button {
            startParking(at: nil)
        } label: {
            Label("Park a worry", systemImage: "parkingsign")
        }
        .buttonStyle(PrimaryButtonStyle())
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Theme.asphalt.opacity(0), Theme.asphalt], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
    }

    // MARK: - Actions

    private func handleTap(spot: Int, worry: Worry?, locked: Bool, now: Date) {
        if let worry {
            if worry.exitAt <= now {
                exitGate.worry = worry
            } else {
                inspecting = worry
            }
        } else if locked {
            showingPaywall = true
        } else {
            startParking(at: spot)
        }
    }

    private func startParking(at spot: Int?) {
        guard !isAtFreeLimit else {
            showingPaywall = true
            return
        }
        let target = spot ?? Worry.nextFreeSpot(occupied: parked.map(\.spotNumber))
        parkingRequest = ParkingRequest(spot: target)
    }
}

struct ParkingSpotView: View {
    let number: Int
    let worry: Worry?
    let isLocked: Bool
    let now: Date

    var body: some View {
        VStack(spacing: 10) {
            Text("P\(number)")
                .font(.body.weight(.heavy).monospaced())
                .foregroundStyle(Theme.lineYellow)
            content
        }
        .frame(maxWidth: .infinity, minHeight: 150)
        .padding(.horizontal, 10)
        .overlay(SpotLines().stroke(Theme.lineYellow.opacity(0.85), lineWidth: 3))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var content: some View {
        if let worry {
            let ready = worry.exitAt <= now
            Image(systemName: "car.side.fill")
                .font(.system(size: 40))
                .foregroundStyle(ready ? Theme.readyGreen : Color.white.opacity(0.9))
                .symbolEffect(.pulse, isActive: ready)
            if ready {
                Text("Ready for pickup")
                    .font(.body.weight(.bold))
                    .foregroundStyle(Theme.readyGreen)
            } else {
                Text("Exits in \(Text(worry.exitAt, style: .relative))")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        } else if isLocked {
            Image(systemName: "lock.fill")
                .font(.title2)
                .foregroundStyle(Color.white.opacity(0.4))
            Text("Pro spot")
                .font(.body)
                .foregroundStyle(.secondary)
        } else {
            Image(systemName: "plus")
                .font(.title2)
                .foregroundStyle(Color.white.opacity(0.3))
            Text("Empty")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var accessibilityText: String {
        if let worry {
            if worry.exitAt <= now {
                return String(localized: "Spot \(number). Worry ready for pickup.")
            }
            return String(localized: "Spot \(number). Worry parked until \(WorryTime.describe(worry.exitAt)).")
        }
        return isLocked
            ? String(localized: "Spot \(number). Pro spot, locked.")
            : String(localized: "Spot \(number). Empty. Park a worry here.")
    }
}
