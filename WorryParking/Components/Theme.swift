import SwiftUI

/// 주차장 색. 값은 Assets.xcassets 의 colorset(보통 · 고대비)에 있다.
/// 앱은 늘 다크(아스팔트)라 라이트 칸에도 같은 값이 들어 있다.
enum Theme {
    /// 바닥 아스팔트
    static let asphalt = Color("Asphalt")
    /// 한 칸 올린 아스팔트 (카드 · 단추 바탕)
    static let asphaltLight = Color("AsphaltRaised")
    /// 노란 주차선 — 앱 색, 강조 글자, 꽉 찬 단추 바탕
    static let lineYellow = Color("LaneYellow")
    /// 주차권 종이
    static let ticketPaper = Color("TicketPaper")
    /// 종이 · 노란 선 위 글자
    static let ink = Color("Ink")
    /// 파란 P 표지판 (흰 글자 바탕)
    static let signBlue = Color("SignBlue")
    /// 출차 준비 · 안 일어남
    static let readyGreen = Color("ReadyGreen")
    /// 러버콘 주황 — 일부만 일어남 · 주의 글자
    static let cone = Color("Cone")
    /// 브레이크등 빨강 — 일어남 · 더 무거워짐
    static let brakeLight = Color("BrakeLight")
}

extension FearResult {
    var color: Color {
        switch self {
        case .happened: Theme.brakeLight
        case .partly: Theme.cone
        case .didNotHappen: Theme.readyGreen
        case .notYet: Color.gray
        }
    }
}

extension ExperienceFeeling {
    var color: Color {
        switch self {
        case .lighter: Theme.readyGreen
        case .same: Color.gray
        case .heavier: Theme.brakeLight
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.lineYellow

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.ink)
            .padding(.vertical, 16)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
            .background(tint, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// An outlined capsule for actions that should read as buttons but stay
/// quieter than the primary one.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.85))
            .padding(.vertical, 12)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(Theme.asphaltLight, in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// The blue "P" road sign used as the brand mark.
struct ParkingSign: View {
    var size: CGFloat = 44

    var body: some View {
        Text("P")
            .font(.system(size: size * 0.62, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Theme.signBlue, in: RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                    .strokeBorder(.white, lineWidth: max(1.5, size * 0.05))
                    .padding(size * 0.07)
            )
            .accessibilityHidden(true)
    }
}
