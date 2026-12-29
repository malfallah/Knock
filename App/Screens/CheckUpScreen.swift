import CoachCore
import SwiftUI

/// Shows whether everything works on this phone, and what happened.
struct CheckUpScreen: View {
    let go: (RootScreen.Place) -> Void

    private let store = CoachStore.shared
    @State private var test = AITest()

    var body: some View {
        Page {
            Button("Back") { go(.settings) }.buttonStyle(LinkButton(color: .ink))
            Spacer()
            ShareLink("Share log", item: report).buttonStyle(LinkButton())
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                Text("Check-up")
                    .font(.heading)
                    .padding(.vertical, 12)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("title")
                Text("Gate closed \(count(store.state.gateCount, "time")), came to the front \(count(store.state.frontCount, "time"))")
                Text(version)
                if let expiry = Refresh.expiry {
                    Text("Refresh this app before \(expiry.formatted(date: .abbreviated, time: .shortened))")
                }
                Text(Gatekeeper.problem ?? "The gatekeeper is ready").accessibilityIdentifier("ai-state")
                Button(test.isRunning ? "Asking… \(test.rows.count) of \(GatekeeperTest.all.count)" : "Test the gatekeeper") {
                    Task { await test.run() }
                }
                .buttonStyle(BigButton(kind: .soft))
                .disabled(test.isRunning)
                if let summary = test.summary { Text(summary).font(.label).accessibilityIdentifier("ai-summary") }
                ForEach(test.rows.filter { $0.isRight != true }) { row in
                    Text("\(row.reason)\n\(row.answer)").font(.small)
                }
                Text("What happened").font(.label).padding(.top, 14)
                ForEach(store.state.log) { entry in
                    Text("\(entry.date.formatted(date: .omitted, time: .standard))  \(entry.text)")
                        .font(.small)
                        .foregroundStyle(Color.muted)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
        } bottom: {}
    }

    private var report: String {
        ([version] + store.state.log.map { "\($0.date.formatted(date: .numeric, time: .standard)) \($0.text)" })
            .joined(separator: "\n")
    }

    /// "Knock 2.0, build 16"
    private var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        return "Knock \(info["CFBundleShortVersionString"] ?? "?"), build \(info["CFBundleVersion"] ?? "?")"
    }
}
