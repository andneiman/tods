import SwiftUI

// MARK: - Liquid Glass

extension View {
    /// Liquid Glass capsule on iOS 26 / macOS 26, a quiet material capsule before that.
    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            self
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        }
    }

    /// Glass with a light white frost, for a floating field over busy content.
    @ViewBuilder
    func frostedGlassCapsule() -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(.clear.interactive(), in: Capsule())   // see-through, like ChatGPT's bar
        } else {
            self.background(.regularMaterial, in: Capsule())
        }
    }

    /// Content fades softly under floating glass controls (iPhone: as tuned in the add-field panel).
    func softScrollEdges() -> some View { modifier(BottomEdgeEffect()) }

    /// The list draws its own large title on the Mac, so the window toolbar stays clean.
    @ViewBuilder
    func hidesToolbarTitle() -> some View {
        #if os(macOS)
        if #available(macOS 15.0, *) {
            self.toolbar(removing: .title)
        } else {
            self
        }
        #else
        self
        #endif
    }
}

// MARK: - Controls

/// The round completion button used by tasks and steps.
struct CheckButton: View {
    let done: Bool
    var size: CGFloat = 19
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: size, weight: .light))
                .foregroundStyle(done ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: size + 6, height: size + 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(done ? "Mark as not completed" : "Mark as completed")
    }
}

/// Large title at the top of a list on the Mac, in the spirit of Reminders.
struct ListHeader: View {
    let title: String
    var subtitle: String?
    var count: Int?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 26, weight: .bold))
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            if let count, count > 0 {
                Text("\(count)")
                    .font(.system(size: 26, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 10)
        .listRowSeparator(.hidden)
        .selectionDisabled()
    }
}

// MARK: - Sync status

extension Store {
    var syncSymbol: String {
        switch syncStatus {
        case .notConfigured: return "exclamationmark.icloud"
        case .offline: return "icloud.slash"
        case .syncing: return "arrow.clockwise.icloud"
        case .idle: return "icloud"
        case .ok: return pendingCount > 0 ? "arrow.clockwise.icloud" : "checkmark.icloud"
        }
    }

    var syncText: String {
        switch syncStatus {
        case .notConfigured: return "Sync is not set up"
        case .offline: return pendingCount > 0 ? "Offline · \(pendingCount) waiting to upload" : "Offline"
        case .syncing: return "Syncing…"
        case .idle: return "Waiting to sync"
        case .ok(let date):
            return pendingCount > 0 ? "Syncing…" : "Up to date · \(date.formatted(date: .omitted, time: .shortened))"
        }
    }

    var syncNeedsAttention: Bool {
        switch syncStatus {
        case .notConfigured, .offline: return true
        default: return false
        }
    }
}

// MARK: - Task row

struct TaskRow: View {
    @Environment(Store.self) private var store
    let task: Record
    /// The screen the row is on; `nil` in search results.
    let scope: Scope?
    /// Mac: selects this row (a first click on the title; a second one edits it).
    var onEditTitle: (() -> Void)? = nil
    /// Mac: whether this row is the selected one (a click on its title then edits it).
    var isSelected = false

    @State private var hovering = false
    @State private var titleDraft = ""
    @State private var editingTitle = false
    @State private var caret: CGPoint? = nil   // Mac: where the title was clicked, for the cursor
    /// Checked but not yet moved away: the row shows the tick for a beat, then leaves smoothly.
    @State private var completing = false

    private var shownDone: Bool { task.isDone || completing }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            CheckButton(done: shownDone) { complete() }

            VStack(alignment: .leading, spacing: 2) {
                titleView
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !task.isDone {
                    ForEach(store.starredSteps(of: task.id)) { step in
                        StarredStepLine(step: step)
                    }
                }

            }

            Spacer(minLength: 2)   // text runs right up to the icons

            // Star, then the sun (in My Day, outline orange — instead of a "My Day" caption; not shown
            // inside My Day itself), a ray's width apart.
            HStack(spacing: 3) {
                if task.isImportant || hovering {
                    Button {
                        store.star(task.id)
                    } label: {
                        BrandStar(filled: task.isImportant)
                            .foregroundStyle(task.isImportant ? AnyShapeStyle(Color.brand) : AnyShapeStyle(.tertiary))
                    }
                    .buttonStyle(.borderless)
                    .help(task.isImportant ? "Remove from Important" : "Mark as Important")
                    .transition(.opacity)   // appears and disappears with a fade, never slides
                }
                if task.isMyDay && scope != .myDay && !task.isDone {
                    Image(systemName: "sun.max")
                        .foregroundStyle(Color.brand)
                        .accessibilityLabel("In My Day")
                        .transition(.opacity)
                }
            }
        }
        .padding(.vertical, rowPadding)
        .opacity(store.liftingID == task.id ? 0 : (completing ? 0.6 : 1))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onChange(of: task.isDone) { _, _ in completing = false }
        #if os(iOS)
        // iPhone, icons only: swipe left — My Day (sun, or a crossed-out sun to remove);
        // swipe right — star (filled, or crossed out to unstar; it also lifts the task to the top).
        .swipeActions(edge: .trailing) {
            Button { store.myDay(task.id) } label: {
                Label { Text(task.isMyDay ? "Remove from My Day" : "Add to My Day") } icon: {
                    task.isMyDay ? Image.sunSlash : Image(systemName: "sun.max")
                }
                .labelStyle(.iconOnly)
            }
            .tint(.brand)
        }
        .swipeActions(edge: .leading) {
            Button { store.star(task.id) } label: {
                Label { Text(task.isImportant ? "Unstar" : "Star") } icon: {
                    Image(task.isImportant ? "StarSlashFill" : "StarFill")
                }
                .labelStyle(.iconOnly)
            }
            .tint(.brand)
        }
        #else
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) {
                withAnimation(.taskLeave) { store.deleteTask(task.id) }
            }
        }
        .swipeActions(edge: .leading) {
            Button(task.isMyDay ? "Remove from My Day" : "Add to My Day", systemImage: "sun.max") {
                store.myDay(task.id)
            }
            .tint(.brand)
        }
        #endif
        #if os(macOS)
        .contextMenu { TaskMenu(task: task) }
        #else
        // iPhone: hold and move to drag; hold still a bit longer for the menu (like lists in the sidebar).
        .contextMenu { PhoneTaskMenu(task: task) }
        #endif
    }

    /// iPhone: plain text (tap opens the task). Mac: edit the title right in the row.
    @ViewBuilder private var titleView: some View {
        #if os(macOS)
        if editingTitle {
            // Single-line plain field: no white box inside the highlighted row.
            InlineTextField(text: $titleDraft, caret: caret) {
                commitTitle()
                editingTitle = false
            }
        } else {
            titleText
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in
                    // First click selects the task; a click on the title of the selected task edits it,
                    // with the cursor where you clicked.
                    if let select = onEditTitle, !isSelected { select(); return }
                    onEditTitle?()
                    guard !task.isDone else { return }
                    titleDraft = task.title
                    caret = tap.location
                    editingTitle = true
                })
        }
        #else
        titleText
        #endif
    }

    /// Title, then the step count in light gray: "Cyprus  3/12".
    private var titleText: some View {
        var t = Text(task.title).foregroundColor(shownDone ? .secondary : Color.label)
        if let p = store.stepProgress(of: task.id) {
            t = t + Text("  \(p.done)/\(p.total)").foregroundColor(Color.secondary.opacity(0.5))
        }
        return t.strikethrough(completing, color: .secondary)
    }

    private func commitTitle() {
        let t = titleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty || t == task.title { return }
        store.rename(task.id, to: t)
    }

    /// Completing: tick + strike-through first, then the row glides out of the list.
    /// Reopening a completed task moves it back right away.
    private func complete() {
        guard !completing else { return }
        guard !task.isDone else {
            withAnimation(.taskLeave) { store.toggleDone(task.id) }
            return
        }
        withAnimation(.snappy(duration: 0.2)) { completing = true }
        let id = task.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            withAnimation(.taskLeave) { store.toggleDone(id) }
        }
    }

    private var rowPadding: CGFloat {
        #if os(macOS)
        return 5
        #else
        return 1
        #endif
    }

    private var subtitle: String? {
        var parts: [String] = []
        var showsList = true
        if let scope {
            if case .inbox = scope { showsList = false }
            if case .list = scope { showsList = false }
            // My Day is a plan for today; which list a task lives in is noise there.
            if case .myDay = scope { showsList = false }
        }
        if showsList { parts.append(store.listName(task.data.listId)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// Shared by the context menu of task rows.
struct TaskMenu: View {
    @Environment(Store.self) private var store
    let task: Record

    var body: some View {
        Button(task.isDone ? "Mark as Not Completed" : "Mark as Completed", systemImage: "checkmark.circle") {
            withAnimation(.taskLeave) { store.toggleDone(task.id) }
        }
        Button(task.isMyDay ? "Remove from My Day" : "Add to My Day", systemImage: "sun.max") {
            store.myDay(task.id)
        }
        Button { store.star(task.id) } label: {
            Label { Text(task.isImportant ? "Remove from Important" : "Mark as Important") } icon: { Image("StarOutline") }
        }
        Menu("Move to", systemImage: "folder") {
            Button(store.inboxName) { withAnimation(.taskLeave) { store.moveTask(task.id, toList: Store.inboxID) } }
            ForEach(store.lists) { list in
                Button(list.title) { withAnimation(.taskLeave) { store.moveTask(task.id, toList: list.id) } }
            }
        }
        Divider()
        Button("Delete Task", systemImage: "trash", role: .destructive) {
            withAnimation(.taskLeave) { store.deleteTask(task.id) }
        }
    }
}

#if os(iOS)
/// iPhone long-press menu on a task: My Day, star, the AI agent link, delete.
struct PhoneTaskMenu: View {
    @Environment(Store.self) private var store
    let task: Record

    var body: some View {
        Button(task.isMyDay ? "Remove from My Day" : "Add to My Day", systemImage: task.isMyDay ? "sun.min" : "sun.max") {
            store.myDay(task.id)
        }
        Button { store.star(task.id) } label: {
            Label { Text(task.isImportant ? "Remove Star" : "Star") } icon: {
                Image(task.isImportant ? "StarSlashOutline" : "StarOutline")
            }
        }
        Button("Copy Link for AI Agent", systemImage: "link") {
            if let config = Config.current {
                UIPasteboard.general.string = config.agentLink(forTask: task.id).absoluteString
            }
        }
        .disabled(Config.current == nil)
        Divider()
        Button("Delete Task", systemImage: "trash", role: .destructive) {
            withAnimation(.taskLeave) { store.deleteTask(task.id) }
        }
    }
}
#endif

// MARK: - Selection

/// A quiet, rounded highlight for the selected task instead of the heavy system selection.
struct SelectableRow: ViewModifier {
    let id: String
    @Binding var selection: String?

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { selection = id }
            .listRowBackground(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selection == id ? Color.primary.opacity(0.035) : Color.clear)
                    .padding(.horizontal, 6)
            )
    }
}

extension View {
    func selectable(_ id: String, selection: Binding<String?>) -> some View {
        modifier(SelectableRow(id: id, selection: selection))
    }
}

// MARK: - Section colors

enum SectionColor: String, CaseIterable, Identifiable {
    case black, gray, red, orange, green, teal, blue, indigo, purple, pink, brown

    var id: String { rawValue }
    var name: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .black: return .primary
        case .gray: return .secondary
        case .red: return .red
        case .orange: return .brand
        case .green: return .green
        case .teal: return .teal
        case .blue: return .blue
        case .indigo: return .indigo
        case .purple: return .purple
        case .pink: return .pink
        case .brown: return .brown
        }
    }

    init(stored: String?) {
        self = stored.flatMap(SectionColor.init(rawValue:)) ?? .black
    }
}

// MARK: - Inspector

/// Shows the selected task's details: a trailing inspector on the Mac, a sheet on iPhone.
/// The sheet keeps its own copy of the task id, so it never goes blank while being swiped away.
struct TaskInspector: ViewModifier {
    @Environment(Store.self) private var store
    @Binding var selection: String?

    func body(content: Content) -> some View {
        #if os(macOS)
        content.inspector(isPresented: shown) {
            Group {
                if let id = selection {
                    TaskDetailView(taskID: id) { selection = nil }
                        .id(id)
                }
            }
            .inspectorColumnWidth(min: 308, ideal: 352, max: 484)
            // White like the list, set apart by a thin line on its left (like Notes and Mail).
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Color.white.ignoresSafeArea())
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Color.black.opacity(0.12))
                    .frame(width: 0.5)
                    .ignoresSafeArea()
            }
        }
        #else
        content.sheet(item: sheetItem) { ref in
            TaskDetailView(taskID: ref.id) { selection = nil }
        }
        #endif
    }

    private var sheetItem: Binding<TaskRef?> {
        Binding(
            get: {
                guard let id = selection, let task = store.record(id), !task.isSection else { return nil }
                return TaskRef(id: id)
            },
            set: { selection = $0?.id }
        )
    }

    private var shown: Binding<Bool> {
        Binding(
            get: {
                guard let id = selection, let task = store.record(id) else { return false }
                return !task.isSection
            },
            set: { if !$0 { selection = nil } }
        )
    }
}

// MARK: - Search

struct SearchResultsView: View {
    @Environment(Store.self) private var store
    let query: String
    @State private var selectedTask: String?

    var body: some View {
        let results = store.search(query)
        List {
            ListHeader(title: "Search", subtitle: results.count == 1 ? "1 result" : "\(results.count) results")
            ForEach(results) { task in
                TaskRow(task: task, scope: nil)
                    .selectable(task.id, selection: $selectedTask)
            }
        }
        .listStyle(.inset)
        .overlay {
            if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .navigationTitle("Search")
        .hidesToolbarTitle()
        .modifier(TaskInspector(selection: $selectedTask))
    }
}

extension Animation {
    /// How a task leaves (or joins) a list: completed, moved, unstarred, removed from My Day, deleted.
    static let taskLeave: Animation = .easeInOut(duration: 0.35)
}

extension Store {
    /// Star / unstar with a tidy animation. Starring lifts the task to the top: the row
    /// fades out where it is, the other rows slide down to make room, then it fades in at the top.
    func star(_ id: String) {
        guard let task = record(id), !task.isImportant, !task.isDone, liftingID == nil else {
            // Unstarring: the star just fades out (in Important the row fades away).
            withAnimation(.easeOut(duration: 0.25)) { toggleImportant(id) }
            return
        }
        lift(id) { self.toggleImportant(id) }
    }

    /// Add to / remove from My Day. Adding lifts the task to the top of its list, same tidy animation as starring.
    func myDay(_ id: String) {
        guard let task = record(id), !task.isMyDay, !task.isDone, liftingID == nil else {
            withAnimation(.taskLeave) { toggleMyDay(id) }
            return
        }
        lift(id) { self.toggleMyDay(id) }
    }

    private func lift(_ id: String, change: @escaping () -> Void) {
        withAnimation(.easeOut(duration: 0.15)) { liftingID = id }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.easeInOut(duration: 0.35)) { change() }
            self.scrollTarget = id
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                withAnimation(.easeIn(duration: 0.25)) { self.liftingID = nil }
            }
        }
    }
}

/// A starred step shown right under its task in a list: small circle to tick it off, quiet text.
struct StarredStepLine: View {
    @Environment(Store.self) private var store
    let step: Record
    @State private var ticking = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Button {
                guard !ticking else { return }
                withAnimation(.snappy(duration: 0.2)) { ticking = true }
                let id = step.id
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    withAnimation(.taskLeave) { store.toggleStep(id) }
                }
            } label: {
                Image(systemName: ticking ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13, weight: .light))
                    .foregroundStyle(ticking ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 18, height: Self.lineHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Complete step")
            Text(step.title)
                .font(Self.font)
                .strikethrough(ticking, color: .secondary)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)   // whole text, wrapping onto as many lines as needed
        }
        .padding(.top, Self.gap)
        .padding(.leading, 5)   // a touch to the right of the task text
    }

    // Mac: a point bigger and about 20% tighter than the iPhone sizes.
    #if os(macOS)
    static let font = Font.system(size: 12)
    static let lineHeight: CGFloat = 16.5
    static let gap: CGFloat = 0.5
    #else
    static let font = Font.subheadline
    static let lineHeight: CGFloat = 18
    static let gap: CGFloat = 1
    #endif
}

#if os(macOS)
import AppKit

/// A bare text field for renaming in place on the Mac: just a cursor in the text, no white editing box.
struct InlineTextField: NSViewRepresentable {
    @Binding var text: String
    /// Wrap long text onto more lines (as the text looked before clicking) instead of one scrolling line.
    var wraps = false
    /// Where the text was clicked (in its own top-left coordinates): the cursor goes there. Nil: at the end.
    var caret: CGPoint? = nil
    let onEnd: () -> Void

    func makeNSView(context: Context) -> NSTextField {
        let f = Field(string: text)
        f.caret = caret
        f.isBordered = false
        f.drawsBackground = false
        f.backgroundColor = .clear
        f.focusRingType = .none
        f.font = .systemFont(ofSize: NSFont.systemFontSize)
        if wraps {
            f.lineBreakMode = .byWordWrapping
            f.cell?.usesSingleLineMode = false
            f.cell?.wraps = true
            f.cell?.isScrollable = false
            f.maximumNumberOfLines = 0
        } else {
            f.lineBreakMode = .byTruncatingTail
            f.cell?.usesSingleLineMode = true
        }
        f.delegate = context.coordinator
        DispatchQueue.main.async { f.window?.makeFirstResponder(f) }
        return f
    }

    /// A text field whose editor never paints the white box, and that puts the cursor where you clicked.
    final class Field: NSTextField {
        var caret: CGPoint?
        override class var cellClass: AnyClass? { get { ClearCell.self } set {} }

        override func becomeFirstResponder() -> Bool {
            guard super.becomeFirstResponder(), let editor = currentEditor() as? NSTextView else { return false }
            editor.drawsBackground = false
            editor.backgroundColor = .clear
            let length = (stringValue as NSString).length
            var index = length
            if let p = caret {
                // SwiftUI gives top-left coordinates; the field itself isn't flipped.
                let inWindow = convert(NSPoint(x: p.x, y: bounds.height - p.y), to: nil)
                index = min(editor.characterIndexForInsertion(at: editor.convert(inWindow, from: nil)), length)
            }
            editor.selectedRange = NSRange(location: index, length: 0)
            return true
        }
    }

    /// The shared field editor takes its background from the cell each time editing starts: keep it clear.
    final class ClearCell: NSTextFieldCell {
        override func setUpFieldEditorAttributes(_ textObj: NSText) -> NSText {
            let editor = super.setUpFieldEditorAttributes(textObj)
            editor.drawsBackground = false
            editor.backgroundColor = .clear
            return editor
        }
    }

    func updateNSView(_ f: NSTextField, context: Context) {
        if f.stringValue != text, f.currentEditor() == nil { f.stringValue = text }
    }

    /// Wrapping: as tall as the current text needs at the offered width (grows while typing).
    func sizeThatFits(_ proposal: ProposedViewSize, nsView f: NSTextField, context: Context) -> CGSize? {
        guard wraps, let width = proposal.width, width > 0, let cell = f.cell?.copy() as? NSCell else { return nil }
        cell.stringValue = text.isEmpty ? " " : text
        let h = cell.cellSize(forBounds: NSRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude)).height
        return CGSize(width: width, height: ceil(h))
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: InlineTextField
        init(_ p: InlineTextField) { parent = p }
        func controlTextDidChange(_ n: Notification) {
            if let f = n.object as? NSTextField { parent.text = f.stringValue }
        }
        func controlTextDidEndEditing(_ n: Notification) { parent.onEnd() }
        func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
            if sel == #selector(NSResponder.cancelOperation(_:)) {
                control.window?.makeFirstResponder(nil)
                return true
            }
            return false
        }
    }
}
#endif

extension Color {
    /// The system text color. On the Mac this is the same softened black as text fields,
    /// so plain labels don't look darker or heavier than editable ones.
    static var label: Color {
        #if os(macOS)
        Color(nsColor: .labelColor)
        #else
        Color(uiColor: .label)
        #endif
    }
}

/// Look of the add field on iPhone and Mac (glass, rim, shadow, edge effect).
/// The defaults are the chosen design (glass=0 edge=1 frost=0.16 rim=0.05/0.75 shadow=0.05/5.0).
/// The hidden iPhone tuning panel can still change them on a device.
struct AddBarTuning {
    @AppStorage("tune.glass") var glass = 0          // 0 regular, 1 clear, 2 material
    @AppStorage("tune.tint") var tint = 0.16         // white frost 0…1
    @AppStorage("tune.rim") var rim = 0.05           // rim opacity 0…0.4
    @AppStorage("tune.rimWidth") var rimWidth = 0.75
    @AppStorage("tune.shadow") var shadow = 0.05     // shadow opacity 0…0.3
    @AppStorage("tune.radius") var radius = 5.0      // shadow blur 0…24
    @AppStorage("tune.edge") var edge = 1            // bottom edge: 0 none, 1 soft, 2 hard
}

struct BottomEdgeEffect: ViewModifier {
    @AppStorage("tune.edge") private var edge = 1
    func body(content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            #if os(iOS)
            switch edge {
            case 1: content.scrollEdgeEffectStyle(.soft, for: .bottom)
            case 2: content.scrollEdgeEffectStyle(.hard, for: .bottom)
            default: content.scrollEdgeEffectHidden(true, for: .bottom)
            }
            #else
            content.scrollEdgeEffectStyle(.soft, for: .bottom)
            #endif
        } else {
            content
        }
    }
}

struct TunedAddBarBackground: ViewModifier {
    @AppStorage("tune.glass") private var glass = 0
    @AppStorage("tune.tint") private var tint = 0.16
    @AppStorage("tune.rim") private var rim = 0.05
    @AppStorage("tune.rimWidth") private var rimWidth = 0.75
    @AppStorage("tune.shadow") private var shadow = 0.05
    @AppStorage("tune.radius") private var radius = 5.0

    func body(content: Content) -> some View {
        styled(content)
            .overlay(Capsule().strokeBorder(Color.black.opacity(rim), lineWidth: rimWidth))
            .shadow(color: .black.opacity(shadow), radius: radius, y: radius / 4)
    }

    @ViewBuilder private func styled(_ content: Content) -> some View {
        if #available(iOS 26.0, macOS 26.0, *), glass != 2 {
            let base: Glass = glass == 1 ? .clear : .regular
            content.glassEffect(base.tint(.white.opacity(tint)).interactive(), in: Capsule())
        } else {
            content.background(.regularMaterial, in: Capsule())
        }
    }
}

#if os(iOS)
/// Panel to tune the add field live (its button is hidden: see `TaskListView.showsAddBarTuning`).
struct AddBarTuningPanel: View {
    @Binding var isShown: Bool
    @AppStorage("tune.glass") private var glass = 0
    @AppStorage("tune.tint") private var tint = 0.16
    @AppStorage("tune.rim") private var rim = 0.05
    @AppStorage("tune.rimWidth") private var rimWidth = 0.75
    @AppStorage("tune.shadow") private var shadow = 0.05
    @AppStorage("tune.radius") private var radius = 5.0
    @AppStorage("tune.edge") private var edge = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Add field look").font(.headline)
                Spacer()
                Button("Reset") { glass = 0; tint = 0.16; rim = 0.05; rimWidth = 0.75; shadow = 0.05; radius = 5; edge = 1 }
                Button("Done") { isShown = false }.bold()
            }
            Picker("Glass", selection: $glass) {
                Text("Regular").tag(0); Text("Clear").tag(1); Text("Material").tag(2)
            }.pickerStyle(.segmented)
            Picker("Under the field", selection: $edge) {
                Text("No fade").tag(0); Text("Soft fade").tag(1); Text("Hard").tag(2)
            }.pickerStyle(.segmented)
            row("Frost", $tint, 0...1)
            row("Rim", $rim, 0...0.4)
            row("Rim width", $rimWidth, 0...2)
            row("Shadow", $shadow, 0...0.3)
            row("Shadow blur", $radius, 0...24)
            Text(summary).font(.caption.monospaced()).foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 12)
    }

    private func row(_ name: String, _ v: Binding<Double>, _ r: ClosedRange<Double>) -> some View {
        HStack {
            Text(name).font(.subheadline).frame(width: 92, alignment: .leading)
            Slider(value: v, in: r)
            Text(String(format: "%.2f", v.wrappedValue)).font(.caption.monospaced()).frame(width: 40)
        }
    }

    /// Send this line to Claude to lock the look in.
    private var summary: String {
        String(format: "glass=%d edge=%d frost=%.2f rim=%.2f/%.2f shadow=%.2f/%.1f", glass, edge, tint, rim, rimWidth, shadow, radius)
    }
}
#endif

#if os(macOS)
/// A right-click menu for sidebar rows that doesn't make the list draw its blue
/// "menu target" outline: the click is caught here and never reaches the table.
enum MacMenuItem {
    case button(String, () -> Void)
    case submenu(String, [MacMenuItem])
    case separator
}

struct MacContextMenu: NSViewRepresentable {
    let items: [MacMenuItem]

    func makeNSView(context: Context) -> Catcher { Catcher() }
    func updateNSView(_ view: Catcher, context: Context) { view.items = items }

    final class Catcher: NSView {
        var items: [MacMenuItem] = []

        /// Only right-clicks (and control-clicks) land here; everything else passes through.
        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let e = NSApp.currentEvent else { return nil }
            let menuClick = e.type == .rightMouseDown
                || (e.type == .leftMouseDown && e.modifierFlags.contains(.control))
            return menuClick ? super.hitTest(point) : nil
        }

        override func rightMouseDown(with event: NSEvent) { show(event) }
        override func mouseDown(with event: NSEvent) { show(event) }

        private func show(_ event: NSEvent) {
            NSMenu.popUpContextMenu(Self.build(items), with: event, for: self)
        }

        private static func build(_ items: [MacMenuItem]) -> NSMenu {
            let menu = NSMenu()
            for item in items {
                switch item {
                case .separator:
                    menu.addItem(.separator())
                case .button(let title, let run):
                    let action = Action(run)
                    let mi = NSMenuItem(title: title, action: #selector(Action.fire), keyEquivalent: "")
                    mi.target = action
                    mi.representedObject = action   // keeps the (weak) target alive
                    menu.addItem(mi)
                case .submenu(let title, let children):
                    let mi = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                    mi.submenu = build(children)
                    menu.addItem(mi)
                }
            }
            return menu
        }
    }

    final class Action: NSObject {
        let run: () -> Void
        init(_ run: @escaping () -> Void) { self.run = run }
        @objc func fire() { run() }
    }
}
#endif

#if os(iOS)
extension Image {
    /// The sun with a slash through it, drawn like SF Symbols' ".slash" icons (there's no sun slash symbol).
    static let sunSlash: Image = {
        let config = UIImage.SymbolConfiguration(pointSize: 19, weight: .medium)
        guard let sun = UIImage(systemName: "sun.max", withConfiguration: config) else { return Image(systemName: "sun.max") }
        let size = sun.size
        let drawn = UIGraphicsImageRenderer(size: size).image { ctx in
            sun.draw(at: .zero)
            let c = ctx.cgContext
            let from = CGPoint(x: size.width * 0.1, y: size.height * 0.1)
            let to = CGPoint(x: size.width * 0.9, y: size.height * 0.9)
            c.setLineCap(.round)
            // A clear gap around the slash, then the slash itself.
            c.setBlendMode(.clear)
            c.setLineWidth(5)
            c.move(to: from); c.addLine(to: to); c.strokePath()
            c.setBlendMode(.normal)
            c.setStrokeColor(UIColor.black.cgColor)
            c.setLineWidth(1.9)
            c.move(to: from); c.addLine(to: to); c.strokePath()
        }
        return Image(uiImage: drawn.withRenderingMode(.alwaysTemplate))
    }()
}
#endif

extension Color {
    /// Tods orange ("Flame", #FF6B2C): stars, My Day suns, swipe buttons, the app icon.
    static let brand = Color(red: 1, green: 107 / 255, blue: 44 / 255)
}

/// The Tods star (rounded, from the app icon) at the size of the text around it.
struct BrandStar: View {
    var filled = true
    #if os(macOS)
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 14
    #else
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 19
    #endif

    var body: some View {
        Image(filled ? "StarFill" : "StarOutline")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

#if os(macOS)
// MARK: - Mac drag to reorder

extension View {
    /// Mac drag to reorder, as on the iPhone: the whole row lifts as one solid card,
    /// its place stays an empty gap that moves through the list, and the others make room live.
    func macReorderable<Preview: View>(
        _ id: String,
        dragging: Binding<String?>,
        move: @escaping (_ id: String, _ target: String) -> Void,
        @ViewBuilder preview: @escaping () -> Preview
    ) -> some View {
        modifier(MacReorderRow(id: id, dragging: dragging, move: move, preview: preview))
    }

    /// Ends a reorder drag that was dropped outside any row (the button is up but no drop arrived),
    /// so the lifted row never stays hidden.
    func endsMacReorder(_ dragging: Binding<String?>) -> some View {
        task(id: dragging.wrappedValue) {
            guard dragging.wrappedValue != nil else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(150))
                if NSEvent.pressedMouseButtons & 1 == 0 {
                    withAnimation(.snappy) { dragging.wrappedValue = nil }
                    return
                }
            }
        }
    }
}

private struct MacReorderRow<Preview: View>: ViewModifier {
    @Environment(Store.self) private var store
    let id: String
    @Binding var dragging: String?
    let move: (_ id: String, _ target: String) -> Void
    let preview: () -> Preview
    @State private var size: CGSize = .zero

    func body(content: Content) -> some View {
        content
            .background(GeometryReader { g in
                Color.clear
                    .onAppear { size = g.size }
                    .onChange(of: g.size) { _, new in size = new }
            })
            .opacity(dragging == id ? 0 : 1)   // the row's place stays as a gap while it is lifted
            .onDrag {
                dragging = id
                return NSItemProvider(object: id as NSString)
            } preview: {
                preview()
                    .environment(store)
                    .frame(width: max(size.width, 120), height: max(size.height, 20), alignment: .leading)
                    .padding(.horizontal, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5)
                    )
            }
            .onDrop(of: [.text], delegate: MacReorderDrop(target: id, dragging: $dragging, move: move))
    }
}

private struct MacReorderDrop: DropDelegate {
    let target: String
    @Binding var dragging: String?
    let move: (_ id: String, _ target: String) -> Void

    func dropEntered(info: DropInfo) {
        guard let id = dragging, id != target else { return }
        withAnimation(.snappy) { move(id, target) }
    }

    /// A move, not a copy: no green "+" on the cursor.
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        withAnimation(.snappy) { dragging = nil }
        return true
    }
}
#endif

#if os(macOS)
// MARK: - Mac: keep the list still while a task is picked

/// Holds a list's scroll position for a moment while its rows redraw (picking another task),
/// so the table never jumps. Scrolling by the user later is untouched.
@MainActor
final class ScrollKeeper {
    weak var scrollView: NSScrollView? {
        didSet {
            if let token { NotificationCenter.default.removeObserver(token) }
            guard let clip = scrollView?.contentView else { return }
            clip.postsBoundsChangedNotifications = true
            token = NotificationCenter.default.addObserver(
                forName: NSView.boundsDidChangeNotification, object: clip, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.restoreIfHeld() }
            }
        }
    }
    private var token: NSObjectProtocol?
    private var saved: NSPoint?
    private var until = Date.distantPast

    /// Call right before the selection changes.
    func hold(for seconds: TimeInterval = 0.4) {
        guard let clip = scrollView?.contentView else { return }
        saved = clip.bounds.origin
        until = Date().addingTimeInterval(seconds)
        // Also put it back after the redraw has settled, in case no bounds change was posted.
        for delay in [0.0, 0.05, 0.2] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.restoreIfHeld() }
        }
    }

    private func restoreIfHeld() {
        guard let saved, Date() < until, let scroll = scrollView else { return }
        let clip = scroll.contentView
        let maxY = max(0, (scroll.documentView?.frame.height ?? 0) - clip.bounds.height)
        let target = NSPoint(x: saved.x, y: min(saved.y, maxY))
        guard abs(clip.bounds.origin.y - target.y) > 0.5 else { return }
        clip.setBoundsOrigin(target)
        scroll.reflectScrolledClipView(clip)
    }
}

/// Placed behind a List: finds the list's scroll view (same frame on screen) for its ScrollKeeper.
struct ScrollKeeperAnchor: NSViewRepresentable {
    let keeper: ScrollKeeper

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { attach(view) }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        if keeper.scrollView == nil { DispatchQueue.main.async { attach(view) } }
    }

    private func attach(_ view: NSView) {
        guard keeper.scrollView == nil, view.window != nil else { return }
        let frame = view.convert(view.bounds, to: nil)
        var ancestor = view.superview
        while let a = ancestor {
            if let found = Self.scrollView(in: a, matching: frame) {
                keeper.scrollView = found
                return
            }
            ancestor = a.superview
        }
    }

    /// The scroll view whose frame on screen matches the list's best (the list's own).
    private static func scrollView(in root: NSView, matching frame: NSRect) -> NSScrollView? {
        var best: (NSScrollView, CGFloat)?
        var stack = [root]
        while let v = stack.popLast() {
            if let sv = v as? NSScrollView {
                let f = sv.convert(sv.bounds, to: nil)
                let overlap = f.intersection(frame)
                let shared = overlap.isNull ? 0 : overlap.width * overlap.height
                let score = shared - (f.width * f.height - shared)   // closest match, not an outer scroll view
                if score > 0, score > (best?.1 ?? 0) { best = (sv, score) }
            }
            stack.append(contentsOf: v.subviews)
        }
        return best?.0
    }
}
#endif
