import SwiftUI
import UIKit
import LeeoKit
import UserNotifications

struct SettingsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.worryHour) private var worryHour = WorryTime.defaultHour
    @AppStorage(SettingsKey.worryMinute) private var worryMinute = WorryTime.defaultMinute

    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        NavigationStack {
            Form {
                // 요금제와 응원: Pro 줄 · 내 회원 카드 · 개발자 응원하기 · 선물하기 · 복원
                ProSettingsSection {
                    LeeoMemberCardRow<WorryParkingSpec>()
                    LeeoTipJarLink<WorryParkingSpec>(tipJar: WorryParkingSpec.tipJar)
                    if let first = StoreManager.shared.store.gifts.first, let last = StoreManager.shared.store.gifts.last {
                        GiftLink(first: first, last: last, gifts: StoreManager.shared.store.gifts)
                    }
                }

                Section {
                    DatePicker(
                        "Worry Time",
                        selection: WorryTime.dateBinding(hour: $worryHour, minute: $worryMinute),
                        displayedComponents: .hourAndMinute
                    )
                } footer: {
                    Text("Choose a time a few hours before bed. New worries are parked until then. Already-parked worries keep their exit time.")
                }

                Section("Reminders") {
                    notificationRow
                }

                // 걱정은 가장 사적인 글이다 — 앱 잠금은 누구에게나 무료 (→ AppLock.swift)
                Section {
                    AppLockRow()
                } footer: {
                    Text("Asks for Face ID, Touch ID or your passcode each time you come back.")
                        .font(.body)
                }

                Section("About") {
                    // 피드백 · 보낸 의견 · 리뷰 · Siri와 단축어 · 백업 · 버전 (LeeoKit). 약관 링크는 아래에 따로 둔다.
                    LeeoSupportSection<WorryParkingSpec>(showLegalLinks: false)
                    LeeoShareAppLink<WorryParkingSpec>()
                    NavigationLink(LeeoRoadmapText.entry) { LeeoRoadmapView<WorryParkingSpec>() }
                    NavigationLink {
                        WhyItWorksView()
                            .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        Label("Why it works", systemImage: "brain.head.profile")
                    }
                    Text("What you write is saved on this device and in your own iCloud, where only you can read it. Notifications never include your worry text.")
                        .font(.footnote)
                    Text("Worry Parking is a self-help tool, not a medical device or a substitute for professional care. If you're struggling, please reach out to a mental health professional or local emergency services.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    // 안전 안내 — 누구에게나 연다. 나라마다 맞는 상담 전화를 모아 둔 곳으로 보낸다.
                    Link(destination: AppConfig.helplineURL) {
                        Label("Find a helpline near you", systemImage: "phone.bubble")
                    }
                    Link("Terms of Use", destination: AppConfig.termsURL)
                    Link("Privacy Policy", destination: AppConfig.privacyURL)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.asphalt.ignoresSafeArea())
            // 펼친 아이폰 듀오의 탭 막대 자리 (NavigationStack 안에서 비운다)
            .foldTabBarRoom()
            .navigationTitle("Settings")
            .toolbarBackground(Theme.asphalt, for: .navigationBar)
            .task { await refreshNotificationStatus() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task { await refreshNotificationStatus() }
                }
            }
        }
    }

    @ViewBuilder
    private var notificationRow: some View {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            Label("We'll tell you when a worry is ready for pickup.", systemImage: "bell.fill")
        case .denied:
            VStack(alignment: .leading, spacing: 8) {
                Label("Notifications are off", systemImage: "bell.slash.fill")
                Text("Without them, parked worries wait silently in the lot.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Open iOS Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            }
        default:
            Button("Allow pickup reminders") {
                Task {
                    await NotificationManager.requestAuthorization()
                    await refreshNotificationStatus()
                }
            }
        }
    }

    private func refreshNotificationStatus() async {
        notificationStatus = await NotificationManager.authorizationStatus()
    }
}

// MARK: - 선물하기

/// 설정 ▸ Pro 선물하기. 들어가면 기간(1개월 · 1년)을 고르고 선물하는 한 화면이다(LeeoKit `LeeoGiftPickerView`).
/// ⚠️ 상품이 App Store 에서 와야 줄이 선다(`isAvailable`). 이미 보냈거나 결제만 되고 코드를 못 받은 선물이 있으면 늘 선다.
/// ⚠️ 선물 엔진은 따로 지켜본다 — 상품은 앱이 뜬 뒤에 온다. 적힌 순서대로 불러오므로 마지막이 오면 다 온 것이다.
/// ⚠️ 문구는 모두 LeeoKit 카탈로그(`LeeoGiftText`)에 있다.
private struct GiftLink: View {
    @ObservedObject var first: LeeoGiftStore
    @ObservedObject var last: LeeoGiftStore
    let gifts: [LeeoGiftStore]
    @State private var showSupport = false

    private var senders: [LeeoGiftStore] {
        gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
    }

    var body: some View {
        let senders = self.senders
        if !senders.isEmpty {
            NavigationLink {
                LeeoGiftPickerView<WorryParkingSpec>(gifts: senders, showsRedeemLink: false,
                                                     onContactSupport: { showSupport = true })
                    .sheet(isPresented: $showSupport) {
                        NavigationStack {
                            LeeoFeedbackView<WorryParkingSpec>(initialType: .bug,
                                                               extraInfo: gifts.flatMap(\.supportLines),
                                                               initialCategory: .purchase)
                        }
                    }
            } label: {
                Label(LeeoGiftText.sendEntry, systemImage: "gift")
            }
        }
    }
}
