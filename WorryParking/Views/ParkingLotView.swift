import SwiftUI
import SwiftData
import LeeoKit

/// 주차장 탭. 새 디자인 미리 써 보기(`design.new`)가 켜져 있으면 바닥 칸 번호 짜임, 아니면 지금 화면.
struct ParkingLotView: View {
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    var body: some View {
        if newDesign { BayLotView() } else { LegacyParkingLotView() }
    }
}

/// 새 짜임 "바닥 칸 번호": 주차장 바닥에 칠한 칸 번호처럼 한 줄에 한 칸.
/// - 차가 선 칸과, 다음 빈 칸 하나만 보인다. 빈 칸 여럿 · 맨 아래 큰 단추 · 머리의 사용 칸 수는 뺐다.
/// - 주차하기는 빈 칸 줄이 맡는다. 무료 칸이 다 차면 그 줄이 Pro 칸이 된다.
/// - 노랑은 누르면 주차가 시작되는 자리에만 쓴다. 칸 번호와 구분선은 바닥 페인트 흰색.
struct BayLotView: View {
    @Environment(StoreManager.self) private var store
    @Environment(ExitGate.self) private var exitGate

    @Query(filter: #Predicate<Worry> { $0.statusRaw == "parked" }, sort: \Worry.spotNumber)
    private var parked: [Worry]

    @State private var parkingRequest: ParkingRequest?
    @State private var inspecting: Worry?
    @State private var showingPaywall = false

    private var isAtFreeLimit: Bool {
        !store.isPro && parked.count >= AppConfig.freeSpotLimit
    }

    private enum Bay: Identifiable {
        case car(Worry)
        case free(Int)

        var id: String {
            switch self {
            case .car(let worry): worry.ticketID.uuidString
            case .free: "free"
            }
        }
    }

    /// 차가 선 칸들 사이, 번호 순서대로 다음 빈 칸 하나.
    private var bays: [Bay] {
        let free = Worry.nextFreeSpot(occupied: parked.map(\.spotNumber))
        var bays = parked.map(Bay.car)
        let index = parked.firstIndex { $0.spotNumber > free } ?? parked.count
        bays.insert(.free(free), at: index)
        return bays
    }

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 15)) { context in
                List(bays) { bay in
                    Button {
                        handleTap(bay, now: context.date)
                    } label: {
                        row(bay, now: context.date)
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparatorTint(Color.white.opacity(0.3))
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .contentMargins(.top, 12, for: .scrollContent)
            }
            .safeAreaInset(edge: .top) {
                ExitTallyBanner().padding(.horizontal, 20)
            }
            // 피사계 심도: 주차권 · 주차하기 · Pro 안내가 뜬 동안 주차장이 뒤로 물러난다.
            .leeoDepth(parkingRequest != nil || inspecting != nil || showingPaywall)
            .background(Theme.asphalt.ignoresSafeArea())
            // 펼친 아이폰 듀오의 탭 막대 자리 (NavigationStack 안에서 비운다)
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

    @ViewBuilder
    private func row(_ bay: Bay, now: Date) -> some View {
        switch bay {
        case .car(let worry):
            BayRow(number: worry.spotNumber, state: worry.exitAt <= now ? .ready : .parked(until: worry.exitAt))
        case .free(let number):
            BayRow(number: number, state: isAtFreeLimit ? .locked : .free)
        }
    }

    private func handleTap(_ bay: Bay, now: Date) {
        switch bay {
        case .car(let worry):
            if worry.exitAt <= now {
                exitGate.worry = worry
            } else {
                inspecting = worry
            }
        case .free(let number):
            if isAtFreeLimit {
                showingPaywall = true
            } else {
                parkingRequest = ParkingRequest(spot: number)
            }
        }
    }
}

/// 한 칸: 바닥 번호, 그 칸의 상태, 선 차.
private struct BayRow: View {
    enum State {
        case parked(until: Date)
        case ready
        case free
        case locked
    }

    let number: Int
    let state: State

    private var isOccupied: Bool {
        switch state {
        case .parked, .ready: true
        case .free, .locked: false
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            Text("P\(number)")
                .font(.title.weight(.heavy).monospaced())
                .foregroundStyle(Color.white.opacity(isOccupied ? 0.92 : 0.45))
                .frame(minWidth: 64, alignment: .leading)

            caption
                .frame(maxWidth: .infinity, alignment: .leading)

            symbol
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder
    private var caption: some View {
        switch state {
        case .parked(let until):
            Text("Parked until \(WorryTime.describe(until))")
                .foregroundStyle(.secondary)
        case .ready:
            Text("Ready for pickup")
                .fontWeight(.semibold)
                .foregroundStyle(Theme.readyGreen)
        case .free:
            Text("Park a worry")
                .fontWeight(.semibold)
                .foregroundStyle(Theme.lineYellow)
        case .locked:
            Text("Pro spot")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var symbol: some View {
        switch state {
        case .parked:
            Image(systemName: "car.side.fill")
                .font(.title2)
                .foregroundStyle(Color.white.opacity(0.9))
        case .ready:
            Image(systemName: "car.side.fill")
                .font(.title2)
                .foregroundStyle(Theme.readyGreen)
        case .free:
            EmptyView()
        case .locked:
            Image(systemName: "lock.fill")
                .foregroundStyle(.secondary)
        }
    }

    private var accessibilityText: String {
        switch state {
        case .parked(let until):
            String(localized: "Spot \(number). Worry parked until \(WorryTime.describe(until)).")
        case .ready:
            String(localized: "Spot \(number). Worry ready for pickup.")
        case .free:
            String(localized: "Spot \(number). Empty. Park a worry here.")
        case .locked:
            String(localized: "Spot \(number). Pro spot, locked.")
        }
    }
}
