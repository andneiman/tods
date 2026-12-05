import SwiftUI
import UniformTypeIdentifiers

struct TaskDetailView: View {
    @Environment(Store.self) private var store
    let taskID: String
    let onClose: () -> Void

    var body: some View {
        #if os(iOS)
        NavigationStack {
            content
                .navigationTitle("Details")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", action: onClose)
                    }
                }
        }
        .presentationDetents([.large])   // a task opens full height right away
        #else
        // No toolbar button: Esc, or a click on empty space, closes the details.
        content
            .onExitCommand(perform: onClose)
        #endif
    }

    @ViewBuilder
    private var content: some View {
        if let task = store.record(taskID) {
            #if os(macOS)
            MacTaskPane(task: task, onClose: onClose)
            #else
            TaskForm(task: task, onClose: onClose)
            #endif
        } else {
            ContentUnavailableView("Task Deleted", systemImage: "trash")
        }
    }
}

private struct TaskForm: View {
    @Environment(Store.self) private var store
    let task: Record
    let onClose: () -> Void

    @State private var title = ""
    @State private var newStep = ""
    @State private var showDoneSteps = true
    @FocusState private var stepFocused: Bool

    private var openSteps: [Record] { store.steps(of: task.id).filter { !$0.isDone } }
    private var doneSteps: [Record] { store.steps(of: task.id).filter(\.isDone) }

    var body: some View {
        Form {
            Section {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    CheckButton(done: task.isDone, size: 19) {
                        withAnimation(.taskLeave) { store.toggleDone(task.id) }
                    }
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 6 }
                    TextField("Title", text: $title, prompt: Text("Title"), axis: .vertical)
                        .labelsHidden()
                        .textFieldStyle(.plain)
                        .font(.title3.weight(.semibold))
                        .strikethrough(task.isDone, color: .secondary)
                }
                .padding(.vertical, 2)

                ForEach(openSteps) { step in
                    StepRow(step: step)
                }
                // Press and hold a step, then drag it up or down.
                .onMove { store.reorderSteps(of: task.id, from: $0, to: $1) }

                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .foregroundStyle(.secondary)
                        .frame(width: 22)
                    // Return adds the step and the keyboard stays up (no close-and-reopen jump of the sheet).
                    // Return on an empty field closes the keyboard.
                    TextField("Add Step", text: $newStep, prompt: Text("Add Step"), axis: .vertical)
                        .labelsHidden()
                        .textFieldStyle(.plain)
                        .lineLimit(1...4)
                        .focused($stepFocused)
                        .submitLabel(.return)
                        .noAutoCapitals()   // steps start small unless you press Shift
                        .onChange(of: newStep) { _, new in
                            guard new.contains("\n") else { return }
                            newStep = new.replacingOccurrences(of: "\n", with: "")
                            if newStep.trimmingCharacters(in: .whitespaces).isEmpty {
                                stepFocused = false
                            } else {
                                store.addStep(to: task.id, title: newStep)
                                newStep = ""
                            }
                        }
                }
            }

            // Completed steps get their own block, like completed tasks in a list.
            if !doneSteps.isEmpty {
                Section {
                    if showDoneSteps {
                        ForEach(doneSteps) { step in
                            StepRow(step: step)
                        }
                    }
                } header: {
                    CompletedStepsHeader(count: doneSteps.count, shown: $showDoneSteps)
                }
            }

            Section {
                NoteField(task: task)
            }

            Section {
                Toggle(isOn: Binding(get: { task.isMyDay }, set: { _ in store.myDay(task.id) })) {
                    Label("My Day", systemImage: "sun.max")
                }
                Toggle(isOn: Binding(get: { task.isImportant }, set: { _ in store.star(task.id) })) {
                    Label { Text("Important") } icon: { BrandStar(filled: false).foregroundStyle(.tint) }
                }
                Picker(selection: listBinding) {
                    Text(store.inboxName).tag(Store.inboxID)
                    ForEach(store.lists) { list in
                        Text(list.title).tag(list.id)
                    }
                } label: {
                    Label("List", systemImage: "list.bullet")
                }
                CopyAgentLinkButton(taskID: task.id) { copied in
                    Label(copied ? "Link Copied" : "Copy Link for AI Agent", systemImage: copied ? "checkmark" : "link")
                }
            }

            Section {
                LabeledContent {
                    Button(role: .destructive) {
                        store.deleteTask(task.id)
                        onClose()
                    } label: {
                        Label("Delete Task", systemImage: "trash")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderless)
                    .help("Delete Task")
                } label: {
                    Text(createdText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { title = task.title }
        // A typed step is kept even without pressing return: on close, on Done, on switching tasks, on tapping away.
        .onDisappear { saveDraftStep(for: task.id) }
        .onChange(of: task.id) { old, _ in saveDraftStep(for: old) }
        .onChange(of: stepFocused) { _, focused in if !focused { saveDraftStep(for: task.id) } }
        .onChange(of: title) { _, new in
            let flat = new.replacingOccurrences(of: "\n", with: " ")
            if flat != new {
                title = flat
                return
            }
            store.rename(task.id, to: flat)
        }
    }

    private var createdText: String {
        guard let created = task.data.createdAt else { return "" }
        let date = Date(timeIntervalSince1970: created / 1000)
        return "Created \(date.formatted(date: .abbreviated, time: .shortened))"
    }

    private var listBinding: Binding<String> {
        Binding(
            get: {
                guard let id = task.data.listId, store.record(id) != nil else { return Store.inboxID }
                return id
            },
            set: { id in withAnimation(.taskLeave) { store.moveTask(task.id, toList: id) } }
        )
    }

    private func addStep() {
        store.addStep(to: task.id, title: newStep)
        newStep = ""
        DispatchQueue.main.async { stepFocused = true }
    }

    private func saveDraftStep(for id: String) {
        let text = newStep.trimmingCharacters(in: .whitespacesAndNewlines)
        newStep = ""
        guard !text.isEmpty, store.record(id) != nil else { return }
        store.addStep(to: id, title: text)
    }
}

private struct StepRow: View {
    @Environment(Store.self) private var store
    let step: Record
    @State private var text = ""
    @State private var hovering = false
    @FocusState private var editing: Bool
    @State private var macEditing = false
    @State private var confirmDelete = false
    @State private var caret: CGPoint? = nil   // Mac: where the step was clicked, for the cursor   // Mac: deleting a step asks first

    #if os(macOS)
    static let circle: CGFloat = 14.5   // a touch smaller in the Mac pane
    static let alwaysField = false
    static let doneStyle = HierarchicalShapeStyle.secondary
    #else
    static let circle: CGFloat = 16
    static let alwaysField = true
    static let doneStyle = HierarchicalShapeStyle.tertiary   // clearly lighter than open steps
    #endif

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            CheckButton(done: step.isDone, size: Self.circle) { withAnimation(.snappy) { store.toggleStep(step.id) } }
                // The circle's middle lines up with the middle of the first text line.
                .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 4.5 }
            if step.isDone {
                // Completed steps read gray (text fields ignore the color on the Mac).
                Text(step.title)
                    .foregroundStyle(Self.doneStyle)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if Self.alwaysField {
                // iPhone: long steps wrap onto new lines; Return just ends editing.
                TextField("Step", text: $text, axis: .vertical)
                    .labelsHidden()
                    .textFieldStyle(.plain)
                    .lineLimit(1...)
                    .focused($editing)
                    .noAutoCapitals()
            } else if macEditing {
                #if os(macOS)
                // Mac: a bare field (no stray empty line, no white box) while renaming.
                InlineTextField(text: $text, wraps: true, caret: caret) {
                    commit()
                    macEditing = false
                }
                #endif
            } else {
                // Mac: plain text until clicked (a wrapping text field adds a stray empty line on the Mac).
                Text(step.title)
                    .foregroundStyle(Color.label)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .gesture(SpatialTapGesture().onEnded { tap in
                        text = step.title
                        caret = tap.location
                        macEditing = true
                    })
            }
            HStack(spacing: 2) {
                #if os(macOS)
                // Always laid out, only shown on hover, so the row never changes size.
                Button { askDelete() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.borderless)
                .help("Delete Step")
                .opacity(hovering ? 1 : 0)
                .allowsHitTesting(hovering)
                #endif
                Button {
                    withAnimation(.snappy) { store.toggleStepStar(step.id) }
                } label: {
                    Image(systemName: step.isImportant ? "eye.fill" : "eye")
                        .font(.system(size: 13))
                        .foregroundStyle(step.isImportant ? AnyShapeStyle(Color.primary.opacity(0.7)) : AnyShapeStyle(.tertiary))
                        .frame(width: 26, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(step.isImportant ? "Hide from the list" : "Show under the task in the list")
                // Always laid out (hidden when not needed), so hovering never shifts the row.
                .opacity(showsStar ? 1 : 0)
                .allowsHitTesting(showsStar)
            }
            .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 4.5 }
        }
        .onHover { hovering = $0 }
        .onAppear { text = step.title }
        .onChange(of: step.title) { _, new in if !editing { text = new } }
        .onChange(of: text) { _, new in
            if new.contains("\n") {
                text = new.replacingOccurrences(of: "\n", with: "")
                editing = false
            }
        }
        // Saved when editing ends (Return, tapping another step, closing): an emptied step is deleted.
        .onChange(of: editing) { _, now in if !now { commit(); macEditing = false } }
        .onDisappear { commit() }
        #if os(macOS)
        .contextMenu {
            Button(step.isImportant ? "Hide from List" : "Show in List", systemImage: step.isImportant ? "eye.slash" : "eye") {
                withAnimation(.snappy) { store.toggleStepStar(step.id) }
            }
            Button("Delete Step…", systemImage: "trash", role: .destructive) { askDelete() }
        }
        .alert("Delete this step?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { store.deleteStep(step.id) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(step.title)
        }
        #endif
        // iPhone: swipe left — delete; swipe right — show / hide under the task in the list. Icons only.
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) { askDelete() } label: {
                Label("Delete", systemImage: "trash.fill").labelStyle(.iconOnly)
            }
        }
        .swipeActions(edge: .leading) {
            Button { withAnimation(.snappy) { store.toggleStepStar(step.id) } } label: {
                Label(step.isImportant ? "Hide" : "Show", systemImage: step.isImportant ? "eye.slash.fill" : "eye.fill")
                    .labelStyle(.iconOnly)
            }
            .tint(Color(white: 0.35))
        }
    }

    /// Mac: confirm first (the hover × is easy to hit by accident). iPhone: delete right away.
    private func askDelete() {
        #if os(macOS)
        confirmDelete = true
        #else
        store.deleteStep(step.id)
        #endif
    }

    private func commit() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard store.record(step.id) != nil else { return }
        if t.isEmpty { store.deleteStep(step.id) }
        else if t != step.title { store.rename(step.id, to: t) }
    }

    /// iPhone: always (no hover). Mac: when starred or under the pointer.
    private var showsStar: Bool {
        guard !step.isDone else { return false }   // completed steps have no eye
        #if os(iOS)
        return step.isImportant   // iPhone: only the "on" eye shows; swipe left to switch it
        #else
        return step.isImportant || hovering
        #endif
    }
}

#if os(macOS)
/// The Mac details pane: one quiet column in the spirit of Microsoft To Do and Reminders,
/// without grouped cards or switches.
private struct MacTaskPane: View {
    @Environment(Store.self) private var store
    let task: Record
    let onClose: () -> Void
    @State private var paneHeight: CGFloat = 0

    @State private var title = ""
    @State private var newStep = ""
    @State private var draggingStep: String?
    @State private var showDoneSteps = true

    private var openSteps: [Record] { store.steps(of: task.id).filter { !$0.isDone } }
    private var doneSteps: [Record] { store.steps(of: task.id).filter(\.isDone) }
    @FocusState private var stepFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        CheckButton(done: task.isDone, size: 18) {
                            withAnimation(.taskLeave) { store.toggleDone(task.id) }
                        }
                        .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 5 }
                        TextField("Title", text: $title, prompt: Text("Title"), axis: .vertical)
                            .labelsHidden()
                            .textFieldStyle(.plain)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(task.isDone ? .secondary : .primary)
                    }
                    .padding(.bottom, 12)

                    ForEach(openSteps) { step in
                        StepRow(step: step)
                            .padding(.vertical, 3)
                            // Drag to reorder: the whole step lifts as a card and the others make room live.
                            .macReorderable(step.id, dragging: $draggingStep, move: { store.moveStep($0, to: $1) }) {
                                StepRow(step: step).padding(.vertical, 3)
                            }
                    }

                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.tint)
                            .frame(width: 22)
                        TextField("Add Step", text: $newStep, prompt: Text("Add Step"))
                            .labelsHidden()
                            .textFieldStyle(.plain)
                            .focused($stepFocused)
                            .onSubmit(addStep)
                    }
                    .padding(.vertical, 5)

                    // Completed steps get their own block, like completed tasks in a list.
                    if !doneSteps.isEmpty {
                        CompletedStepsHeader(count: doneSteps.count, shown: $showDoneSteps)
                            .padding(.top, 10)
                            .padding(.bottom, 4)
                        if showDoneSteps {
                            ForEach(doneSteps) { step in
                                StepRow(step: step)
                                    .padding(.vertical, 3)
                            }
                        }
                    }

                    // The note reads as text, not as one more menu row: a soft gray box right under the steps.
                    NoteField(task: task)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(white: 0.96))
                        )
                        .padding(.top, 14)

                    Divider()
                        .padding(.vertical, 14)

                    PaneRow(
                        icon: task.isMyDay ? "sun.max.fill" : "sun.max",
                        title: task.isMyDay ? "Added to My Day" : "Add to My Day",
                        tint: task.isMyDay ? .accentColor : nil
                    ) {
                        store.myDay(task.id)
                    }
                    PaneRow(
                        icon: task.isImportant ? "StarFill" : "StarOutline",
                        title: task.isImportant ? "Important" : "Mark as Important",
                        tint: task.isImportant ? .brand : nil
                    ) {
                        store.star(task.id)
                    }
                    Menu {
                        Button(store.inboxName) { withAnimation(.taskLeave) { store.moveTask(task.id, toList: Store.inboxID) } }
                        if !store.lists.isEmpty { Divider() }
                        ForEach(store.lists) { list in
                            Button(list.title) { withAnimation(.taskLeave) { store.moveTask(task.id, toList: list.id) } }
                        }
                    } label: {
                        PaneLabel(icon: "list.bullet", title: store.listName(task.data.listId), tint: nil, trailing: "chevron.up.chevron.down")
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .menuIndicator(.hidden)
                    CopyAgentLinkButton(taskID: task.id) { copied in
                        PaneLabel(icon: copied ? "checkmark" : "link", title: copied ? "Link Copied" : "Copy Link for AI Agent",
                                  tint: copied ? .green : nil, trailing: nil)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 20)
                .frame(maxWidth: .infinity, minHeight: paneHeight, alignment: .topLeading)
                // Clicking empty space in the pane closes it.
                .background(Color.clear.contentShape(Rectangle()).onTapGesture { onClose() })
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { paneHeight = $0 }

            Divider()
            HStack {
                Text(createdText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    store.deleteTask(task.id)
                    onClose()
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
                .help("Delete Task (⌘Z to undo)")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        // Clicking empty space in the pane closes it.
        .background(Color.clear.contentShape(Rectangle()).onTapGesture { onClose() })
        // Close button up in the title-bar row, level with the window buttons and the sidebar toggle.
        .overlay(alignment: .topTrailing) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)   // big, forgiving click area
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Close (Esc)")
            .padding(.top, 7)
            .padding(.trailing, 8)
            .ignoresSafeArea(.container, edges: .top)
        }
        .onAppear { title = task.title }
        .endsMacReorder($draggingStep)
        // A typed step is kept even without pressing return: on close, on Done, on switching tasks, on tapping away.
        .onDisappear { saveDraftStep(for: task.id) }
        .onChange(of: task.id) { old, _ in saveDraftStep(for: old) }
        .onChange(of: stepFocused) { _, focused in if !focused { saveDraftStep(for: task.id) } }
        .onChange(of: title) { _, new in
            let flat = new.replacingOccurrences(of: "\n", with: " ")
            if flat != new {
                title = flat
                return
            }
            store.rename(task.id, to: flat)
        }
    }

    private var createdText: String {
        guard let created = task.data.createdAt else { return "" }
        let date = Date(timeIntervalSince1970: created / 1000)
        return "Created \(date.formatted(date: .abbreviated, time: .shortened))"
    }

    private func addStep() {
        store.addStep(to: task.id, title: newStep)
        newStep = ""
        DispatchQueue.main.async { stepFocused = true }
    }

    private func saveDraftStep(for id: String) {
        let text = newStep.trimmingCharacters(in: .whitespacesAndNewlines)
        newStep = ""
        guard !text.isEmpty, store.record(id) != nil else { return }
        store.addStep(to: id, title: text)
    }
}

/// One action line in the Mac details pane: icon, text, a soft highlight on hover.
private struct PaneRow: View {
    let icon: String
    let title: String
    let tint: Color?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PaneLabel(icon: icon, title: title, tint: tint, trailing: nil)
        }
        .buttonStyle(.plain)
    }
}

private struct PaneLabel: View {
    let icon: String
    let title: String
    let tint: Color?
    let trailing: String?
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            Group {
                // Our own star comes from the asset catalog; everything else is an SF Symbol.
                if icon.hasPrefix("Star") { BrandStar(filled: icon == "StarFill") } else { Image(systemName: icon) }
            }
            .foregroundStyle(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.secondary))
            .frame(width: 22)
            Text(title)
                .foregroundStyle(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.primary))
            Spacer(minLength: 8)
            if let trailing {
                Image(systemName: trailing)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(hovering ? 0.06 : 0))
        )
        .padding(.horizontal, -6)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}
#endif


// MARK: - Note and AI link

/// Free-form note of a task. Saved as you type.
private struct NoteField: View {
    @Environment(Store.self) private var store
    let task: Record
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("Note", text: $text, prompt: Text("Add Note"), axis: .vertical)
            .labelsHidden()
            .textFieldStyle(.plain)
            .lineLimit(2...)
            .focused($focused)
            .onAppear { text = task.data.note ?? "" }
            .onChange(of: task.id) { _, _ in text = task.data.note ?? "" }
            // A note written elsewhere (the other device, an AI agent) shows up while the task is open,
            // unless you are typing in the field right now.
            .onChange(of: task.data.note) { _, new in
                if !focused, (new ?? "") != text { text = new ?? "" }
            }
            .onChange(of: text) { _, new in store.setNote(task.id, to: new) }
    }
}

/// Copies a link an AI agent (ChatGPT, Claude…) can open to read everything about the task: title, list, steps, note.
private struct CopyAgentLinkButton<Label: View>: View {
    let taskID: String
    @ViewBuilder let label: (_ copied: Bool) -> Label
    @State private var copied = false

    var body: some View {
        Button {
            guard let config = Config.current else { return }
            let link = config.agentLink(forTask: taskID).absoluteString
            #if os(macOS)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(link, forType: .string)
            #else
            UIPasteboard.general.string = link
            #endif
            withAnimation(.snappy) { copied = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation(.snappy) { copied = false } }
        } label: {
            label(copied)
        }
        .disabled(Config.current == nil)
        .help("Copies a link that ChatGPT or Claude can open to read this task")
    }
}

/// "Completed 3" over the finished steps, with Show / Hide.
struct CompletedStepsHeader: View {
    let count: Int
    @Binding var shown: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("Completed").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            Text("\(count)").font(.subheadline).foregroundStyle(.tertiary)
            Spacer()
            Button(shown ? "Hide" : "Show") { withAnimation(.snappy) { shown.toggle() } }
                .buttonStyle(.plain)
                .font(.subheadline)
                .foregroundStyle(.tint)
        }
        .textCase(nil)
    }
}

extension View {
    /// iPhone keyboard: don't capitalize the first letter on its own (Shift still works). No-op on the Mac.
    func noAutoCapitals() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.never)
        #else
        self
        #endif
    }
}
