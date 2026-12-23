//
//  AppLock.swift
//  WorryParking
//
//  앱 잠금 — 무료. 켜 두면 앱을 떠났다 돌아올 때 Face ID · Touch ID · 기기 암호로 연다.
//  잠금 판은 앱 창 위의 **따로 뜬 창**이다. 출차 게이트 · 시트까지 가리고, 적던 걱정은 뒤에 그대로 남는다.
//  앱을 떠나는 순간에도 가려서 앱 전환 화면에 걱정이 비치지 않는다.
//

import LocalAuthentication
import SwiftUI
import UIKit

@MainActor
@Observable
final class AppLock {
    static let shared = AppLock()

    /// 설정의 스위치. 화면은 이 값을, 저장은 UserDefaults 를 쓴다.
    private(set) var isOn = UserDefaults.standard.bool(forKey: SettingsKey.appLock)
    private(set) var isLocked: Bool
    private(set) var isAsking = false

    /// 잠길 때마다 한 번만 저절로 묻는다. 취소하면 단추로 다시 연다(묻기가 되풀이되지 않게).
    @ObservationIgnored private var asksByItself: Bool
    @ObservationIgnored private var window: UIWindow?

    private init() {
        let on = UserDefaults.standard.bool(forKey: SettingsKey.appLock)
        isLocked = on
        asksByItself = on
    }

    /// 켤 때는 정말 열 수 있는지 먼저 확인한다. 기기 암호가 없으면 켜지지 않는다.
    func turnOn() async -> Bool {
        guard Self.canAsk, await ask() else { return false }
        set(true)
        return true
    }

    func turnOff() { set(false) }

    private func set(_ on: Bool) {
        isOn = on
        isLocked = false
        UserDefaults.standard.set(on, forKey: SettingsKey.appLock)
    }

    static var canAsk: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    func phaseChanged(_ phase: ScenePhase) {
        guard isOn else { return cover(false) }
        switch phase {
        case .background:
            isLocked = true
            asksByItself = true
            cover(true)
        case .active:
            cover(isLocked)
            if isLocked, asksByItself { Task { await unlock() } }
        default:
            cover(true)
        }
    }

    func unlock() async {
        guard isLocked, !isAsking else { return }
        asksByItself = false
        // 기기 암호를 없앴으면 잠글 방법이 없다 — 주인을 내쫓지 않고 연다.
        let opened = Self.canAsk ? await ask() : true
        if opened {
            isLocked = false
            cover(false)
        }
    }

    private func ask() async -> Bool {
        isAsking = true
        defer { isAsking = false }
        return (try? await LAContext().evaluatePolicy(
            .deviceOwnerAuthentication, localizedReason: String(localized: "Unlock your parked worries"))) ?? false
    }

    private func cover(_ shows: Bool) {
        guard shows else {
            window?.isHidden = true
            window = nil
            return
        }
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let new = UIWindow(windowScene: scene)
        new.windowLevel = .alert + 1
        new.overrideUserInterfaceStyle = .dark
        new.rootViewController = UIHostingController(rootView: AppLockView().tint(Theme.lineYellow))
        new.isHidden = false
        window = new
    }
}

private struct AppLockView: View {
    private let lock = AppLock.shared

    var body: some View {
        ZStack {
            Theme.asphalt.ignoresSafeArea()
            VStack(spacing: 24) {
                ParkingSign(size: 72)
                if lock.isLocked {
                    Text("The lot is locked")
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    Button {
                        Task { await lock.unlock() }
                    } label: {
                        Label("Unlock", systemImage: "lock.open.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(maxWidth: 280)
                    .disabled(lock.isAsking)
                }
            }
            .padding(32)
        }
    }
}

/// 설정의 앱 잠금 스위치.
struct AppLockRow: View {
    private let lock = AppLock.shared
    @State private var needsPasscode = false

    var body: some View {
        Toggle(isOn: Binding(get: { lock.isOn }, set: { on in
            guard on else { return lock.turnOff() }
            needsPasscode = !AppLock.canAsk
            Task { _ = await lock.turnOn() }
        })) {
            Label("App Lock", systemImage: "lock.fill")
        }
        .disabled(lock.isAsking)
        if needsPasscode {
            Text("Set a device passcode in iOS Settings first.")
                .foregroundStyle(.secondary)
        }
    }
}
