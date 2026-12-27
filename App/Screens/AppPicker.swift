import CoachCore
import SwiftUI

/// Lets the person choose which apps are behind the gate.
struct AppPicker: View {
    private let store = ProbeStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.state.apps) { app in
                        HStack {
                            Text(app.name)
                            Spacer()
                            Button("Remove \(app.name)", systemImage: "minus.circle") { store.removeApp(app) }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.borderless)
                        }
                    }
                } header: {
                    Text("Your apps")
                } footer: {
                    Text("Choose the same apps in both Shortcuts automations. iPhone does not let this app do that for you.")
                }
                Section("Add an app") {
                    if let typed = newApp {
                        addButton(typed)
                    }
                    ForEach(suggestions, content: addButton)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.sand)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Any app name")
            .autocorrectionDisabled()
            .navigationTitle("Choose apps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Color.forest)
    }

    private func addButton(_ app: GatedApp) -> some View {
        Button("Add \(app.name)", systemImage: "plus.circle") {
            store.addApp(app)
            search = ""
        }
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
