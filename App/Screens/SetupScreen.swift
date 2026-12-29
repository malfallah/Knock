import CoachCore
import SwiftUI

/// The choices, one on each screen. The settings open the same screens later.
enum SetupStep: Int, CaseIterable {
    case welcome, names, knock, apps, time, night, alarm, door, done

    static let key = "setupStep"
    static let numbered: [SetupStep] = [.names, .knock, .apps, .time, .night, .alarm, .door]
}

/// What is typed or turned before it is saved.
struct Draft: Equatable {
    var userName: String
    var keeperName: String
    var minutes: Int
    var night: Night

    @MainActor
    init() {
        let settings = CoachStore.shared.state.settings
        userName = settings.userName
        keeperName = settings.keeperName
        minutes = settings.freeMinutes
        night = settings.nextNight ?? settings.night
    }

    @MainActor
    func save(_ step: SetupStep) {
        CoachStore.shared.change { state in
            switch step {
            case .names:
                state.setUserName(userName)
                state.setKeeperName(keeperName)
            case .time: state.setFreeMinutes(minutes, now: Clock.now.date)
            case .night: state.setNight(night)
            default: break
            }
        }
    }
}

/// The first start. It remembers the step, because the way leads through Shortcuts.
struct SetupScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    private let door = Door.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SetupStep.key) private var saved = 0
    @State private var draft = Draft()
    /// A choice opened from the last screen leads back there.
    @State private var isChanging = false

    private var step: SetupStep { SetupStep(rawValue: saved) ?? .welcome }

    var body: some View {
        switch step {
        case .welcome: welcome
        case .done: summary
        default:
            StepPage(step: step, draft: $draft) {
                Button("Back") { move(to: isChanging ? .done : SetupStep(rawValue: saved - 1) ?? .welcome) }
                Spacer()
                dots
                Spacer()
                // As wide as the other side, so the dots are in the middle.
                Button("Back") {}.hidden()
            } bottom: {
                Button(nextTitle, action: next)
                    .buttonStyle(BigButton(kind: step == .night ? .outline : .main))
                    .disabled((step == .apps && store.state.apps.isEmpty) || (step == .night && !draft.night.isAllowed))
            }
            .id(step)
            .transition(.opacity)
        }
    }

    private var nextTitle: String {
        if isChanging { return "Done" }
        return switch step {
        case .alarm where door.signal != .alarm: "Next without alarms"
        case .door where store.state.doorProblem != nil: "Do this later"
        default: "Next"
        }
    }

    private func next() {
        draft.save(step)
        move(to: isChanging ? .done : SetupStep(rawValue: saved + 1) ?? .done)
    }

    private func move(to next: SetupStep) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) {
            if next == .done { isChanging = false }
            // Going back does not keep what was not saved.
            draft = Draft()
            saved = next.rawValue
        }
    }

    private var dots: some View {
        HStack(spacing: 7) {
            ForEach(SetupStep.numbered, id: \.self) { other in
                Capsule()
                    .fill(
                        other.rawValue > step.rawValue ? (step == .night ? Color.nightFrame : .soft)
                            : step == .night ? .sun : .forest
                    )
                    .frame(width: other == step ? 24 : 8, height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(step.rawValue) of \(SetupStep.numbered.count)")
    }

    private var welcome: some View {
        Page {} content: {
            VStack(spacing: 10) {
                Spacer(minLength: 8)
                Knox().frame(maxHeight: 300)
                Spacer(minLength: 8)
                Text("Hi, I'm Knox.")
                    .font(.heading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                Text("Your apps are free for a while each day. After that, you knock and tell me why.")
                    .font(.lead)
                    .foregroundStyle(Color.muted)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .padding(.bottom, 16)
        } bottom: {
            Button("Start") {
                Sounds.play(.knock)
                move(to: .names)
            }
            .buttonStyle(BigButton())
        }
    }

    private var summary: some View {
        let state = store.state
        return Page {} content: {
            VStack(alignment: .leading, spacing: 4) {
                Text(state.settings.userName.isEmpty ? "You're all set" : "You're all set, \(state.settings.userName)")
                    .font(.heading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                Text("Tap anything to change it.").foregroundStyle(Color.muted).padding(.bottom, 14)
                Card {
                    choice("Gatekeeper", state.settings.keeperName, .names)
                    choice("Knock", state.settings.neededKnock == nil ? "Not learned" : "Learned", .knock)
                    choice("Apps", state.apps.map(\.name).formatted(), .apps)
                    choice("Free time", hours(state.settings.freeMinutes) + " a day", .time)
                    choice("Bedtime", state.settings.night.text, .night)
                    choice("Alarm", door.signal == .alarm ? "On" : "Off", .alarm)
                    choice("Door", state.doorProblem == nil ? "Working" : "Not finished", .door)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
        } bottom: {
            Button("Close the door") {
                Sounds.play(.key)
                store.change { $0.finishSetup(now: Clock.now) }
                saved = 0
                go(.home)
            }
            .buttonStyle(BigButton())
        }
    }

    private func choice(_ title: String, _ value: String, _ step: SetupStep) -> some View {
        SettingRow(title: title, value: value) {
            isChanging = true
            draft = Draft()
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { saved = step.rawValue }
        }
    }
}

/// One choice, opened from the settings.
struct EditScreen: View {
    let step: SetupStep
    let go: (RootScreen.Place) -> Void

    @State private var draft = Draft()
    @State private var original = Draft()

    var body: some View {
        StepPage(step: step, draft: $draft) {
            Button("Back") { go(.settings) }
            Spacer()
        } bottom: {
            if [.names, .time, .night].contains(step) {
                Button("Save") {
                    draft.save(step)
                    go(.settings)
                }
                .buttonStyle(BigButton(kind: step == .night ? .outline : .main))
                .disabled(draft == original || !draft.night.isAllowed)
            }
        }
    }
}

/// The content of one step.
private struct StepPage<Top: View, Bottom: View>: View {
    let step: SetupStep
    @Binding var draft: Draft
    @ViewBuilder let top: Top
    @ViewBuilder let bottom: Bottom

    private var isNight: Bool { step == .night }

    var body: some View {
        Page(background: isNight ? .night : .sand, ink: isNight ? .sand : .ink) {
            top
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                switch step {
                case .names: NamesStep(draft: $draft)
                case .knock: KnockStep()
                case .apps: AppsStep()
                case .time: TimeStep(minutes: $draft.minutes)
                case .night: NightStep(night: $draft.night)
                case .alarm: AlarmStep()
                default: DoorStep()
                }
                // There the whole screen listens.
                if step != .knock { Spacer(minLength: 0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 8)
        } bottom: {
            bottom
        }
        .buttonStyle(LinkButton(color: isNight ? .sand : .muted))
        .scrollDismissesKeyboard(.interactively)
    }
}

private struct Title: View {
    let text: String
    var detail: String?
    var color = Color.muted

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text)
                .font(.number(31))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("title")
            if let detail { Text(detail).foregroundStyle(color) }
        }
        .padding(.bottom, 18)
    }
}

/// A rounded text field.
private struct Field: View {
    let prompt: String
    @Binding var text: String

    var body: some View {
        TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Color.muted))
            .autocorrectionDisabled()
            .submitLabel(.done)
            .padding(.horizontal, 22)
            .frame(minHeight: 56)
            .background(Color.field, in: .rect(cornerRadius: 28))
    }
}

// MARK: Steps

private struct NamesStep: View {
    @Binding var draft: Draft

    var body: some View {
        Knox().frame(height: 130).frame(maxWidth: .infinity).padding(.bottom, 14)
        Title(text: "Who is who?", detail: "Your name stays on this phone.")
        Text("Your name").font(.label).padding(.bottom, 8)
        Field(prompt: "What should I call you?", text: limited($draft.userName))
            .textContentType(.givenName)
            .padding(.bottom, 20)
        Text("Your gatekeeper").font(.label).padding(.bottom, 8)
        Flow {
            ForEach(Rules.keeperNames, id: \.self) { name in
                Button { draft.keeperName = name } label: { Chip(text: name, isOn: draft.keeperName == name) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(draft.keeperName == name ? .isSelected : [])
            }
        }
        .padding(.bottom, 10)
        Field(prompt: "Or your own", text: Binding {
            Rules.keeperNames.contains(draft.keeperName) ? "" : draft.keeperName
        } set: { draft.keeperName = String($0.prefix(Rules.nameLimit)) })
    }

    private func limited(_ text: Binding<String>) -> Binding<String> {
        Binding { text.wrappedValue } set: { text.wrappedValue = String($0.prefix(Rules.nameLimit)) }
    }
}

private struct KnockStep: View {
    private let store = CoachStore.shared
    @State private var sensor = KnockSensor()
    @State private var hasLearned = false

    var body: some View {
        VStack(spacing: 0) {
            Title(text: "Knock 3 times", detail: "With your knuckle, here on the screen. I learn how strong you knock.")
                .frame(maxWidth: .infinity, alignment: .leading)
            Knox(mood: hasLearned && sensor.count == 0 ? .yes : .listening, showsLock: true)
                .modifier(Knocked(count: sensor.count))
                .frame(height: 230)
                .padding(.vertical, 18)
            KnockDots(count: hasLearned && sensor.count == 0 ? KnockDetector.needed : sensor.count)
            Text(hasLearned ? "Got it. Knock again if you want to change it." : "No luck? Knock a little harder. There is always a button too.")
                .foregroundStyle(Color.muted)
                .multilineTextAlignment(.center)
                .padding(.top, 18)
                .accessibilityIdentifier("knock-note")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onKnocks(sensor, learns: true) { strengths in
            store.change { $0.learnKnock(strengths) }
            Sounds.play(.yes)
            withAnimation(.smooth) { hasLearned = true }
        }
    }
}

private struct AppsStep: View {
    private let store = CoachStore.shared
    @State private var search = ""

    var body: some View {
        Title(text: "Which apps need a door?")
        if !store.state.apps.isEmpty {
            Flow {
                ForEach(store.state.apps) { app in
                    Button { store.change { $0.removeApp(app) } } label: { Chip(text: app.name, symbol: "xmark") }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove \(app.name)")
                }
            }
            .padding(.bottom, 14)
        }
        Field(prompt: "Any app name", text: $search).padding(.bottom, 6)
        if let typed = newApp { row(typed) }
        ForEach(suggestions, content: row)
        if store.state.isSetUp {
            Text("Choose the same apps when you hang the door. iPhone does not let me do that for you.")
                .font(.small)
                .foregroundStyle(Color.muted)
                .padding(.top, 12)
        }
    }

    private func row(_ app: GatedApp) -> some View {
        Button {
            store.change { $0.addApp(app) }
            search = ""
        } label: {
            HStack {
                Text(app.name).font(.lead)
                Spacer()
                Image(systemName: "plus.circle").imageScale(.large).foregroundStyle(Color.forest)
            }
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add \(app.name)")
    }

    private var suggestions: [GatedApp] {
        GatedApp.popular.filter { !isChosen($0) && (search.isEmpty || $0.name.localizedStandardContains(search)) }
    }

    /// The typed name, when it is not in one of the lists already.
    private var newApp: GatedApp? {
        guard let app = GatedApp(named: search), !isChosen(app), !suggestions.contains(app) else { return nil }
        return app
    }

    private func isChosen(_ app: GatedApp) -> Bool { store.state.apps.contains { $0.id == app.id } }
}

private struct TimeStep: View {
    @Binding var minutes: Int

    private let store = CoachStore.shared

    var body: some View {
        let state = store.state
        let now = Clock.now.date
        let most = state.isSetUp ? state.settings.mostFreeMinutes(now: now) : Rules.freeMinutes.upperBound
        Title(text: "How much time is free each day?", detail: "For all these apps together. I count, and stay out of your way.")
        Window(sunHeight: Double(minutes) / Double(Rules.freeMinutes.upperBound), growth: 0)
            .frame(height: 190)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        HStack {
            turn("minus", "Less", by: -Rules.freeStep).disabled(minutes <= Rules.freeMinutes.lowerBound)
            Text(hours(minutes))
                .font(.number(34))
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("minutes")
            turn("plus", "More", by: Rules.freeStep).disabled(minutes >= most)
        }
        Text(note(state.settings, now: now))
            .foregroundStyle(Color.muted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
    }

    private func turn(_ symbol: String, _ label: String, by step: Int) -> some View {
        Button { withAnimation(.snappy) { minutes += step } } label: {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.ink)
                .frame(width: 58, height: 58)
                .background(Color.soft, in: .circle)
        }
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }

    private func note(_ settings: Choices, now: Date) -> String {
        guard store.state.isSetUp else { return "Then the door closes, and you get 3 short passes." }
        if minutes < settings.freeMinutes { return "Less counts right away. You can take it back until tomorrow." }
        if minutes > settings.freeMinutes, minutes <= settings.mostToday { return "Back to what it was, right away." }
        if minutes > settings.freeMinutes { return "More starts tomorrow." }
        if let next = settings.nextFreeMinutes { return "\(hours(next)) from tomorrow." }
        if settings.canUndo { return "It was \(hours(settings.mostToday)). You can go back to that until tomorrow." }
        if let date = settings.nextRaise(now: now) {
            return "You can add more again on \(date.formatted(.dateTime.weekday(.wide).day().month()))."
        }
        return "Less counts right away. More starts tomorrow, 15 minutes at a time, once a week."
    }
}

private struct NightStep: View {
    @Binding var night: Night

    private let store = CoachStore.shared

    var body: some View {
        Title(text: "When do you sleep?", detail: "The door stays shut all night, even with free time left.", color: .soft)
        MoonDrawing().frame(maxWidth: .infinity).frame(height: 160).padding(.vertical, 18)
        HStack(spacing: 12) {
            clock("Bedtime", $night.start)
            clock("Wake up", $night.end)
        }
        Text(note)
            .foregroundStyle(Color.soft)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
    }

    private var note: String {
        if !night.isAllowed { return "Choose between 1 and 16 hours." }
        let quiet = hours(night.length) + " of quiet"
        guard store.state.isSetUp, night != store.state.settings.night else { return quiet }
        return quiet + ", from tomorrow. Tonight stays as it is."
    }

    private func clock(_ title: String, _ minute: Binding<Int>) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.small).foregroundStyle(Color.soft)
            DatePicker(title, selection: Binding { Night.date(minute.wrappedValue) } set: {
                let time = Calendar.current.dateComponents([.hour, .minute], from: $0)
                minute.wrappedValue = (time.hour ?? 0) * 60 + (time.minute ?? 0)
            }, displayedComponents: .hourAndMinute)
            .labelsHidden()
            .tint(.sun)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color.nightSky, in: .rect(cornerRadius: 22))
    }
}

private struct AlarmStep: View {
    private let door = Door.shared
    @Environment(\.openURL) private var openURL
    @State private var wasAsked = false

    var body: some View {
        Title(text: "Let it ring when time is up", detail: "First comes a notice, then I do. If I can't, the alarm rings, also in silent mode.")
        ClockDrawing().frame(height: 190).frame(maxWidth: .infinity).padding(.vertical, 26)
        if door.signal == .alarm {
            Label("Notices and alarms are on", systemImage: "checkmark.circle.fill")
                .font(.label)
                .foregroundStyle(Color.forest)
                .frame(maxWidth: .infinity)
        } else if wasAsked {
            Text(
                door.signal == .alarmOnly ? "Notifications are off. Without them, I can't come when your time is up."
                    : "Alarms are off. Without them, nothing may tell you that your time is up."
            )
                .foregroundStyle(Color.muted)
                .padding(.bottom, 12)
            Button("Open iPhone Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(BigButton(kind: .soft))
        } else {
            Button("Allow both") {
                Task {
                    await EndSignal.askPermission()
                    await door.checkSignal()
                    await Refresh.remind()
                    wasAsked = true
                }
            }
            .buttonStyle(BigButton(kind: .soft))
        }
    }
}

/// The part that iPhone does not let an app do: three automations in Shortcuts.
private struct DoorStep: View {
    /// iCloud links to the two finished automations. Without them, the steps are shown.
    private static let openingLink: URL? = nil
    private static let closingLink: URL? = nil

    private let store = CoachStore.shared
    @Environment(\.openURL) private var openURL
    @State private var shown: Int?
    @State private var note: String?

    var body: some View {
        let state = store.state
        Title(text: "Hang the door", detail: "Shortcuts tells me when you open and close these apps. Make three automations there.")
        Flow {
            ForEach(state.apps) { Chip(text: $0.name) }
        }
        .padding(.bottom, 14)
        Card {
            part(1, "When an app opens", isDone: state.hasSeenOpening, link: Self.openingLink, steps: [
                Step("setup-plus", "In Shortcuts, make a new shortcut with the plus sign. Tap Search and choose Automation."),
                Step("setup-app", "Under Apps, choose App."),
                Step("setup-when-opened", "Add your apps with the plus sign. Choose Opened. Turn Automation on, and Notify off."),
                Step("setup-find-opened", "Tap Search again and type Knock. Add Check the Gate."),
                Step("setup-input-opened", "If App is empty, tap it and choose Shortcut Input."),
                Step("setup-done-opened", "It should look like this, with all your apps. Leave Open When Run on."),
            ])
            part(2, "When an app closes", isDone: state.hasSeenClosing && !state.isClosingWrong, link: Self.closingLink, steps: [
                Step("setup-plus", "Now a second shortcut. Tap Search and choose Automation."),
                Step("setup-app", "Under Apps, choose App."),
                Step("setup-when-closed", "Add the same apps. Choose Closed. Turn Automation on, and Notify off."),
                Step("setup-find-closed", "Tap Search again and type Knock. Add Record Leaving."),
                Step("setup-input-closed", "If App is empty, tap it and choose Shortcut Input."),
                Step("setup-done-closed", "It should look like this, with all your apps."),
            ])
            part(3, "When your time is up", isDone: state.hasSeenNotice == true, link: nil, steps: [
                Step("setup-plus", "A third shortcut. Tap Search and choose Automation."),
                Step("setup-notice", "Choose Notification."),
                Step("setup-when-notice", "Tap App and choose Knock. Turn Automation on, and Notify off. It needs no filter."),
                Step("setup-find-notice", "Tap Search again and type Knock. Add Check the Time."),
                Step("setup-done-notice", "It should look like this. Leave Open When Run on."),
            ])
        }
        if state.isClosingWrong {
            Text("The closing automation also runs when an app opens. Open it in Shortcuts and choose Closed only.")
                .font(.label)
                .foregroundStyle(Color.alert)
                .padding(.top, 14)
                .accessibilityIdentifier("door-problem")
        }
        Text(
            state.doorProblem == nil ? "The door works."
                : "Then try it: open \(state.apps.first?.name ?? "one of the apps"), close it, and come back. The ticks appear by themselves."
        )
        .foregroundStyle(Color.muted)
        .padding(.vertical, 14)
        Button("Open Shortcuts") {
            if let url = URL(string: "shortcuts://") { openURL(url) }
        }
        .buttonStyle(BigButton(kind: .soft))
    }

    private var tryNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button("Send a test") {
                Task {
                    note = await EndSignal.sendTest() ? "Go to the Home Screen now. It comes in 5 seconds."
                        : "Notifications are off. Turn them on in the iPhone settings."
                }
            }
            .buttonStyle(LinkButton(color: .forest))
            .fontWeight(.semibold)
            if let note { Text(note).font(.small).foregroundStyle(Color.muted) }
        }
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private func part(_ number: Int, _ title: String, isDone: Bool, link: URL?, steps: [Step]) -> some View {
        let next = !store.state.hasSeenOpening ? 1 : !store.state.hasSeenClosing ? 2 : 3
        let isOpen = shown.map { $0 == number } ?? (number == next)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Button { withAnimation(.snappy) { shown = isOpen ? 0 : number } } label: {
                    HStack {
                        Text(title).font(.label)
                        Spacer(minLength: 4)
                        if isDone {
                            Image(systemName: "checkmark.circle.fill")
                                .imageScale(.large)
                                .foregroundStyle(Color.forest)
                                .accessibilityLabel("Done")
                        } else {
                            Image(systemName: isOpen ? "chevron.up" : "chevron.down").foregroundStyle(Color.muted)
                        }
                    }
                    .frame(minHeight: 54)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                if let link, !isDone {
                    Button("Add") { openURL(link) }.buttonStyle(LinkButton(color: .forest)).fontWeight(.semibold)
                }
            }
            if isOpen {
                PictureSteps(steps: steps).padding(.bottom, 10)
                if number == 3 { tryNotice }
            }
        }
    }
}

private struct Step {
    let picture: String
    let text: String

    init(_ picture: String, _ text: String) {
        self.picture = picture
        self.text = text
    }
}

/// One picture and one sentence at a time. docs/art/setup.js draws the pictures.
private struct PictureSteps: View {
    let steps: [Step]
    @State private var index = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(steps[index].picture)
                .resizable()
                .aspectRatio(320 / 290, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 16))
                // The sentence below says the same.
                .accessibilityHidden(true)
            // All sentences take their place, so the buttons stay where they are.
            ZStack(alignment: .topLeading) {
                ForEach(steps.indices, id: \.self) { i in
                    Text(steps[i].text).opacity(i == index ? 1 : 0).accessibilityHidden(i != index)
                }
            }
            .font(.custom("Outfit-Regular", size: 16, relativeTo: .body))
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                turn("chevron.left", "Previous picture", by: -1)
                Spacer()
                Text("\(index + 1) of \(steps.count)")
                    .font(.small)
                    .foregroundStyle(Color.muted)
                    .accessibilityIdentifier("picture-number")
                Spacer()
                turn("chevron.right", "Next picture", by: 1)
            }
        }
    }

    private func turn(_ symbol: String, _ label: String, by change: Int) -> some View {
        let isOn = steps.indices.contains(index + change)
        return Button { index += change } label: {
            Image(systemName: symbol)
                .foregroundStyle(Color.forest)
                .frame(width: 44, height: 44)
                .background(Color.soft, in: .circle)
        }
        .buttonStyle(.plain)
        .opacity(isOn ? 1 : 0.35)
        .disabled(!isOn)
        .accessibilityLabel(label)
    }
}

// MARK: Small drawings

private struct MoonDrawing: View {
    var body: some View {
        Drawing(size: CGSize(width: 250, height: 160)) {
            Path { path in
                path.addArc(center: point(125, 140), radius: 110, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            }
            .stroke(Color.nightFrame, style: StrokeStyle(lineWidth: 10, lineCap: .round))
            ForEach([15.0, 235.0], id: \.self) { x in
                Circle().fill(Color.sun).frame(width: 26, height: 26).position(x: x, y: 140)
            }
            Circle().fill(Color.sun).frame(width: 68, height: 68).position(x: 120, y: 100)
            Circle().fill(Color.night).frame(width: 62, height: 62).position(x: 141, y: 88)
            ForEach([point(74, 84), point(182, 76), point(168, 124)], id: \.x) { star in
                Circle().fill(Color.sand).frame(width: 5, height: 5).position(star)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct ClockDrawing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRinging = false

    var body: some View {
        Drawing(size: CGSize(width: 170, height: 170)) {
            Circle().fill(Color.field).stroke(Color.forest, lineWidth: 9).frame(width: 116, height: 116).position(x: 85, y: 92)
            Path { path in path.addLines([point(85, 60), point(85, 94), point(107, 108)]) }
                .stroke(Color.forest, style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
            Path { path in
                path.move(to: point(22, 52))
                path.addQuadCurve(to: point(52, 24), control: point(28, 30))
                path.move(to: point(148, 52))
                path.addQuadCurve(to: point(118, 24), control: point(142, 30))
            }
            .stroke(Color.sun, style: StrokeStyle(lineWidth: 11, lineCap: .round))
        }
        .rotationEffect(.degrees(isRinging ? 3 : reduceMotion ? 0 : -3))
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.12).repeatForever(autoreverses: true)) { isRinging = true }
        }
        .accessibilityHidden(true)
    }
}
