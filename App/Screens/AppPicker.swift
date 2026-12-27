import CoachCore
import SwiftUI

/// Lets the person choose which apps are behind the gate.
struct AppPicker: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @State private var search = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        Page {
            Button("Back") {
                isTyping = false
                go(UserDefaults.standard.bool(forKey: "didSetUp") ? .home : .setup)
            }
                .buttonStyle(LinkButton(color: .ink))
            Spacer()
        } content: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your apps")
                    .font(.heading)
                    .padding(.vertical, 12)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                Text(
                    Variant.usesFoqos
                        ? "Choose the same apps in Foqos and in both automations. iPhone does not let this app do that for you."
                        : "Choose the same apps in both automations. iPhone does not let this app do that for you."
                )
                .foregroundStyle(Color.muted)
                .padding(.bottom, 10)
                ForEach(store.state.apps) { app in
                    row("Remove \(app.name)", app.name, symbol: "minus.circle") { store.change { $0.removeApp(app) } }
                }
                Text("Add an app").font(.label).padding(.top, 20)
                TextField("Any app name", text: $search, prompt: Text("Any app name").foregroundStyle(Color.muted))
                    .focused($isTyping)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 58)
                    .background(Color.field, in: .rect(cornerRadius: 29))
                    .padding(.vertical, 8)
                if let typed = newApp { addRow(typed) }
                ForEach(suggestions, content: addRow)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
        } bottom: {}
        .scrollDismissesKeyboard(.interactively)
    }

    private func addRow(_ app: GatedApp) -> some View {
        row("Add \(app.name)", app.name, symbol: "plus.circle") {
            store.change { $0.addApp(app) }
            search = ""
        }
    }

    private func row(_ label: String, _ name: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(name).font(.lead)
                Spacer()
                Image(systemName: symbol).imageScale(.large).foregroundStyle(Color.forest)
            }
            .frame(minHeight: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var suggestions: [GatedApp] {
        GatedApp.popular.filter { app in
            !isChosen(app) && (search.isEmpty || app.name.localizedStandardContains(search))
        }
    }

    /// The typed name, when it is not in one of the lists already.
    private var newApp: GatedApp? {
        guard let app = GatedApp(named: search), !isChosen(app), !suggestions.contains(app) else { return nil }
        return app
    }

    private func isChosen(_ app: GatedApp) -> Bool {
        store.state.apps.contains { $0.id == app.id }
    }
}
