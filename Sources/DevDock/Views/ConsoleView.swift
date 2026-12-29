import DevDockCore
import SwiftUI

struct ConsoleView: View {
    let project: ProjectDefinition
    let rule: ServiceRule
    let model: WorkspaceModel
    @State private var search = ""
    @State private var severity = ""
    @State private var timestamps = false
    @State private var follow = true
    @State private var rendered = AttributedString()
    @State private var input = ""
    @State private var expanded = false

    private var key: ServiceRunKey { model.key(project: project, rule: rule) }
    private var snapshot: ServiceSnapshot { model.snapshot(project: project, rule: rule) }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                TextField(L10n.text("Search output"), text: $search)
                Picker(L10n.text("Level"), selection: $severity) {
                    Text(L10n.text("All levels")).tag("")
                    Text(verbatim: "ERROR").tag("ERROR")
                    Text(verbatim: "WARN").tag("WARN")
                }
                .labelsHidden().fixedSize()
            }
            ScrollViewReader { proxy in
                ScrollView {
                    Text(rendered.characters.isEmpty ? AttributedString(L10n.text("No matching output")) : rendered)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Color.clear.frame(height: 1).id("end")
                }
                .frame(height: expanded ? 340 : 150)
                .onChange(of: rendered) {
                    if follow { proxy.scrollTo("end", anchor: .bottom) }
                }
                .onChange(of: follow) {
                    if follow { proxy.scrollTo("end", anchor: .bottom) }
                }
            }
            if let session = snapshot.session, snapshot.state != .stopping {
                HStack {
                    TextField(L10n.text("Terminal input"), text: $input)
                        .onSubmit { send(input + "\n", session: session) }
                    Button(L10n.text("Send")) { send(input + "\n", session: session) }
                    Button("Ctrl+C") { send("\u{3}", session: session) }
                }
            }
            controls
        }
        .onChange(of: snapshot.session) { input = "" }
        .task(id: request) { [request] in
            let text = await request.format()
            if !Task.isCancelled { rendered = text }
        }
    }

    private var request: ConsoleRequest {
        ConsoleRequest(output: snapshot.output, times: snapshot.lineTimes, search: search,
                       severity: severity, timestamps: timestamps)
    }

    private var controls: some View {
        HStack {
            Toggle(L10n.text("Timestamps"), systemImage: "clock", isOn: $timestamps)
                .help(L10n.text("Timestamps"))
            Toggle(L10n.text("Follow output"), systemImage: "arrow.down.to.line", isOn: $follow)
                .help(L10n.text("Follow output"))
            Button(
                L10n.text(expanded ? "Collapse" : "Expand"),
                systemImage: expanded
                    ? "arrow.down.right.and.arrow.up.left"
                    : "arrow.up.left.and.arrow.down.right"
            ) {
                withAnimation(.easeInOut(duration: 0.16)) { expanded.toggle() }
            }
            .help(L10n.text(expanded ? "Collapse" : "Expand"))
            Spacer()
            CopyButton(
                title: L10n.text("Copy Output"),
                value: String(rendered.characters),
                iconOnly: true,
                disabled: rendered.characters.isEmpty
            )
            Button(L10n.text("Clear"), systemImage: "trash") {
                Task { await model.clearOutput(project: project, rule: rule) }
            }
            .disabled(snapshot.output.isEmpty)
            .help(L10n.text("Clear"))
        }
        .toggleStyle(.button)
        .labelStyle(.iconOnly)
    }

    private func send(_ value: String, session: UUID) {
        input = ""
        Task {
            if !(await model.supervisor.sendInput(value, key: key, session: session)) {
                model.message = L10n.text("Terminal input failed. Check the session and the 1024-byte limit.")
            }
        }
    }
}

private struct ConsoleRequest: Equatable, Sendable {
    let output: String
    let times: [Date]
    let search: String
    let severity: String
    let timestamps: Bool

    func format() async -> AttributedString {
        var result = AttributedString()
        let colors: [Color] = [.primary, .red, .green, .yellow, .blue, .purple, .cyan, .secondary]
        for (index, entry) in ConsoleLine.filtered(output, times: times, search: search, severity: severity)
            .enumerated() {
            if Task.isCancelled { return AttributedString() }
            if index > 0 { result += AttributedString("\n") }
            if timestamps, let time = entry.time {
                var stamp = AttributedString(time.formatted(date: .omitted, time: .standard) + "  ")
                stamp.foregroundColor = .secondary
                result += stamp
            }
            var line = AttributedString()
            for span in entry.spans {
                var segment = AttributedString(span.text)
                if let color = span.color { segment.foregroundColor = colors[color] }
                line += segment
            }
            for (range, url) in ConsoleLine.localURLs(in: entry.text) {
                if let range = Range(range, in: line) { line[range].link = url }
            }
            result += line
        }
        return result
    }
}
