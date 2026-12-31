import SwiftUI
import SwiftData

struct ParkWorryView: View {
    let spot: Int

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(StoreManager.self) private var store
    @AppStorage(SettingsKey.worryHour) private var worryHour = WorryTime.defaultHour
    @AppStorage(SettingsKey.worryMinute) private var worryMinute = WorryTime.defaultMinute

    @State private var text = ""
    @State private var intensity = 3
    @State private var exitChoice: ExitChoice = .nextWorryTime
    @State private var customExit = Date.now.addingTimeInterval(3 * 60 * 60)
    @State private var issued: Worry?
    @State private var showingPaywall = false
    @FocusState private var isEditorFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private static let ticketID = "ticket"
    private var focusesOnAppear = true

    enum ExitChoice: Hashable {
        case nextWorryTime
        case followingWorryTime
        case custom
    }

    private var nextWorryTime: Date {
        WorryTime.next(hour: worryHour, minute: worryMinute)
    }

    private var followingWorryTime: Date {
        WorryTime.sameTimeNextDay(after: nextWorryTime)
    }

    private var exitDate: Date {
        switch exitChoice {
        case .nextWorryTime: nextWorryTime
        case .followingWorryTime: followingWorryTime
        case .custom: customExit
        }
    }

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canPark: Bool {
        !trimmedText.isEmpty && exitDate > .now
    }

    private var title: String {
        issued == nil ? String(localized: "Park at P\(spot)") : ""
    }

    var body: some View {
        NavigationStack {
            Group {
                if let issued {
                    TicketIssuedView(worry: issued) { dismiss() }
                        .transition(.opacity)
                } else {
                    form
                }
            }
            .background(Theme.asphalt.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if issued == nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: { Label("Cancel", systemImage: "xmark") }
                    }
                }
            }
            .sheet(isPresented: $showingPaywall) {
                PaywallView(highlight: .customExit)
            }
        }
        .interactiveDismissDisabled(!trimmedText.isEmpty && issued == nil)
        #if !os(visionOS)
        .sensoryFeedback(.success, trigger: issued != nil)
        #endif
    }

    private var form: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    FormSection(title: "What's circling in your head?") {
                        ZStack(alignment: .topLeading) {
                            if text.isEmpty {
                                Text("Write it exactly the way it sounds in your head.")
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 8)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }
                            TextEditor(text: $text)
                                .focused($isEditorFocused)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 130)
                                .accessibilityLabel("Your worry")
                        }
                        .padding(12)
                        .background(Theme.asphaltLight, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    FormSection(title: "How loud is it right now?") {
                        IntensityPicker(value: $intensity, range: 1...5)
                    }

                    FormSection(title: "When should it come back?") {
                        VStack(spacing: 10) {
                            SelectableRow(
                                title: String(localized: "Next Worry Time"),
                                detail: WorryTime.describe(nextWorryTime).capitalizedFirst,
                                isSelected: exitChoice == .nextWorryTime
                            ) { exitChoice = .nextWorryTime }

                            SelectableRow(
                                title: String(localized: "The Worry Time after"),
                                detail: WorryTime.describe(followingWorryTime).capitalizedFirst,
                                isSelected: exitChoice == .followingWorryTime
                            ) { exitChoice = .followingWorryTime }

                            SelectableRow(
                                title: String(localized: "Custom time"),
                                detail: store.isPro ? WorryTime.describe(customExit).capitalizedFirst : String(localized: "Worry Parking Pro"),
                                isSelected: exitChoice == .custom,
                                isLocked: !store.isPro
                            ) {
                                if store.isPro {
                                    exitChoice = .custom
                                } else {
                                    showingPaywall = true
                                }
                            }

                            if exitChoice == .custom {
                                DatePicker(
                                    "Exit time",
                                    selection: $customExit,
                                    in: Date.now.addingTimeInterval(5 * 60)...,
                                    displayedComponents: [.date, .hourAndMinute]
                                )
                                .padding(.horizontal, 4)
                            }
                        }
                    }

                    TearOffTicket(spot: spot, exitAt: exitDate, isEnabled: canPark, onTear: park)
                        .padding(.top, 4)
                        .id(Self.ticketID)
                }
                .padding(20)
            }
        #if !os(visionOS)
            .scrollDismissesKeyboard(.interactively)
        #endif
            .onAppear { if focusesOnAppear { isEditorFocused = true } }
            .onChange(of: intensity) { showTicket(proxy) }
            .onChange(of: exitChoice) { showTicket(proxy) }
        }
    }

    /// Picking a loudness or a time means the writing is done. The keyboard was covering the ticket,
    /// and on smaller phones its dotted line sat on the very edge of the screen.
    private func showTicket(_ proxy: ScrollViewProxy) {
        guard isEditorFocused else { return }
        isEditorFocused = false
        // At accessibility sizes the ticket is far below: jumping there would skip the questions in between.
        guard canPark, !dynamicTypeSize.isAccessibilitySize else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(300))   // once the keyboard is out of the way
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
                proxy.scrollTo(Self.ticketID, anchor: .bottom)
            }
        }
    }

    private func park() {
        guard canPark else { return }
        let worry = Worry(
            text: trimmedText,
            spotNumber: spot,
            intensityBefore: intensity,
            exitAt: exitDate
        )
        modelContext.insert(worry)
        try? modelContext.save()

        let ticketID = worry.ticketID
        let spotNumber = worry.spotNumber
        let exit = worry.exitAt
        Task {
            await NotificationManager.scheduleExit(ticketID: ticketID, spot: spotNumber, at: exit)
        }

        isEditorFocused = false
        withAnimation(.easeInOut(duration: 0.3)) {
            issued = worry
        }
    }
}

#if DEBUG
extension ParkWorryView {
    /// Screenshot mode: a pre-filled form with the keyboard down.
    init(spot: Int, draft: String, intensity: Int) {
        self.spot = spot
        _text = State(initialValue: draft)
        _intensity = State(initialValue: intensity)
        focusesOnAppear = false
    }
}
#endif

/// Shown right after parking: the barrier lifts and the ticket slides in, text hidden.
struct TicketIssuedView: View {
    let worry: Worry
    let onDone: () -> Void

    @State private var gateOpen = false
    @State private var ticketShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    #if os(iOS)
    /// Parked around bedtime (8 pm to 5 am)? A worry parked at noon gets no talk of sleep.
    private let isBedtime: Bool = {
        let hour = Calendar.current.component(.hour, from: .now)
        return hour >= 20 || hour < 5
    }()
    #endif

    var body: some View {
        VStack(spacing: 28) {
            GateBarrier(isOpen: gateOpen)
                .frame(maxWidth: .infinity, alignment: .leading)

            if ticketShown {
                TicketView(worry: worry, isRevealed: false)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }

            Text("Parked at P\(worry.spotNumber)")
                .font(.title2.weight(.bold))

            Spacer(minLength: 0)

            #if os(iOS)
            // Parked at night: start the sound in Dalbit (our sleep-sound app). If it isn't installed, open its App Store page.
            if isBedtime {
                Button {
                    let store = URL(string: "https://apps.apple.com/app/id1626715109")!
                    UIApplication.shared.open(URL(string: "com.leeo.lullabyrecipe://handoff/play")!) { opened in
                        if !opened { UIApplication.shared.open(store) }
                    }
                    onDone()
                } label: {
                    Text("Fall asleep to Dalbit sounds")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            #endif

            Button(action: onDone) {
                Text("Done")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
        .task {
            try? await Task.sleep(for: .milliseconds(250))
            // Reduce Motion: the barrier just opens, the ticket fades in.
            withAnimation(reduceMotion ? nil : .spring(duration: 0.8)) { gateOpen = true }
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(duration: 0.6)) { ticketShown = true }
        }
    }
}
