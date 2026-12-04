import AppKit
import DiffEngine
import SwiftUI

struct DiffCompareView: View {
    @ObservedObject var viewModel: DiffViewModel

    var body: some View {
        if !viewModel.hasAnyText {
            emptyStateView
        } else if viewModel.showOnlyChanges && viewModel.visibleHunks.isEmpty {
            identicalFilteredStateView
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(viewModel.visibleHunks) { hunk in
                            DiffHunkView(
                                hunk: hunk,
                                isActive: hunk.id == viewModel.activeHunkID,
                                viewModel: viewModel,
                                onSelect: {
                                    if hunk.isChange {
                                        viewModel.activeHunkID = hunk.id
                                    }
                                },
                                onMerge: { direction in
                                    viewModel.mergeHunk(hunk, direction: direction)
                                }
                            )
                            .id(hunk.id)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .background(Color(nsColor: .textBackgroundColor))
                .onChange(of: viewModel.activeHunkID) { _, newID in
                    if let newID {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            proxy.scrollTo(newID, anchor: .center)
                        }
                    }
                }
                .onChange(of: viewModel.activeFindMatch) { _, match in
                    if let match, viewModel.isFindPresented, viewModel.mode == .compare {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            proxy.scrollTo(match.hunkID, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.on.doc")
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(.secondary)

            VStack(spacing: 6) {
                Text("Compare Two Texts")
                    .font(.headline)
                Text("Paste text into Original and Modified, drop files onto either side, or switch to Edit Text.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
            }

            HStack(spacing: 10) {
                Button("Edit Text") {
                    viewModel.setMode(.edit)
                }
                .buttonStyle(.borderedProminent)
                .help("Open side-by-side plain text editors to type or paste freely (⌘E)")
                .onHover { viewModel.setHoverHint("Open side-by-side plain text editors (⌘E)", isHovering: $0) }

                Button("Load Sample") {
                    viewModel.loadSample()
                }
                .buttonStyle(.bordered)
                .help("Load an example comparison to test word-level highlights and merging")
                .onHover { viewModel.setHoverHint("Load sample Original and Modified texts to try DiffChecker", isHovering: $0) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var identicalFilteredStateView: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(.green)

            VStack(spacing: 4) {
                Text("No Differences Found")
                    .font(.headline)
                Text("Original and Modified are identical under the current comparison options.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button("Show All Lines") {
                viewModel.showOnlyChanges = false
            }
            .buttonStyle(.bordered)
            .help("Turn off 'Show Only Changes' to view the full identical text")
            .onHover { viewModel.setHoverHint("Disable 'Show Only Changes' filter to see all lines", isHovering: $0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }
}

final class HoverState: ObservableObject {
    @Published var isHovering = false
}

private struct DiffHunkView: View {
    let hunk: DiffHunk
    let isActive: Bool
    @ObservedObject var viewModel: DiffViewModel
    let onSelect: () -> Void
    let onMerge: (MergeDirection) -> Void

    @StateObject private var hoverState = HoverState()

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    ForEach(hunk.rows) { row in
                        DiffSideCell(
                            lineNumber: row.leftLineNumber,
                            segments: row.leftSegments,
                            rowKind: row.kind,
                            side: .left,
                            viewModel: viewModel,
                            onActivateHunk: onSelect
                        )
                    }
                }
                .frame(maxWidth: .infinity)

                mergeGutter

                VStack(spacing: 0) {
                    ForEach(hunk.rows) { row in
                        DiffSideCell(
                            lineNumber: row.rightLineNumber,
                            segments: row.rightSegments,
                            rowKind: row.kind,
                            side: .right,
                            viewModel: viewModel,
                            onActivateHunk: onSelect
                        )
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .overlay(alignment: .top) {
            if hunk.isChange {
                Rectangle()
                    .fill(borderColor)
                    .frame(height: isActive ? 1.5 : 0.5)
            }
        }
        .overlay(alignment: .bottom) {
            if hunk.isChange {
                Rectangle()
                    .fill(borderColor)
                    .frame(height: isActive ? 1.5 : 0.5)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect()
        }
        .onHover { hovering in
            hoverState.isHovering = hovering
        }
    }

    private var borderColor: Color {
        if isActive {
            return Color.accentColor.opacity(0.65)
        }
        return Color.secondary.opacity(0.22)
    }

    private var mergeGutter: some View {
        ZStack {
            Rectangle()
                .fill(Color(nsColor: .separatorColor).opacity(0.14))

            if hunk.isChange {
                HStack(spacing: 3) {
                    MergeArrowButton(
                        systemName: "arrow.right",
                        tooltip: "Apply Left → Right (replace Modified block with Original)",
                        tint: .blue,
                        onHoverChange: { hovering in
                            viewModel.setHoverHint("Apply this change from Original (left) to Modified (right)", isHovering: hovering)
                        }
                    ) {
                        onMerge(.leftToRight)
                    }

                    MergeArrowButton(
                        systemName: "arrow.left",
                        tooltip: "Apply Right → Left (replace Original block with Modified)",
                        tint: .orange,
                        onHoverChange: { hovering in
                            viewModel.setHoverHint("Apply this change from Modified (right) to Original (left)", isHovering: hovering)
                        }
                    ) {
                        onMerge(.rightToLeft)
                    }
                }
                .padding(.horizontal, 4)
                .opacity(hoverState.isHovering || isActive ? 1.0 : 0.72)
            } else {
                Rectangle()
                    .fill(Color(nsColor: .separatorColor).opacity(0.35))
                    .frame(width: 1)
            }
        }
        .frame(width: 56)
    }
}

private struct MergeArrowButton: View {
    let systemName: String
    let tooltip: String
    let tint: Color
    let onHoverChange: (Bool) -> Void
    let action: () -> Void

    @StateObject private var hoverState = HoverState()

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(hoverState.isHovering ? .white : tint)
                .frame(width: 22, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(hoverState.isHovering ? tint : tint.opacity(0.14))
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoverState.isHovering = hovering
            onHoverChange(hovering)
        }
        .help(tooltip)
    }
}

private struct DiffSideCell: View {
    let lineNumber: Int?
    let segments: [InlineSegment]
    let rowKind: DiffRowKind
    let side: PaneSide
    @ObservedObject var viewModel: DiffViewModel
    let onActivateHunk: () -> Void

    private var isEditing: Bool {
        guard let lineNumber else { return false }
        return viewModel.editingCell == EditingCell(side: side, lineNumber: lineNumber)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(lineNumber.map(String.init) ?? "")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.tertiary)
                .frame(width: 38, alignment: .trailing)
                .padding(.trailing, 8)
                .padding(.vertical, 3)
                .background(gutterBackground)

            lineContent
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(isEditing ? Color.accentColor.opacity(0.08) : rowBackground)
        .overlay {
            if isEditing {
                RoundedRectangle(cornerRadius: 3)
                    .stroke(Color.accentColor.opacity(0.65), lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onActivateHunk()
            if let lineNumber {
                viewModel.beginEditing(side: side, lineNumber: lineNumber)
            }
        }
        .help(cellTooltip)
    }

    private var cellTooltip: String {
        guard let lineNumber else {
            return "Empty alignment row — merge from the opposite pane using → or ←"
        }
        let paneName = side == .left ? "Original" : "Modified"
        return "Click to edit \(paneName) line \(lineNumber) inline (Return to save, ⌥Return for new line, Esc to cancel)"
    }

    @ViewBuilder
    private var lineContent: some View {
        if let lineNumber, isEditing {
            InlineLineEditor(
                text: $viewModel.editingDraft,
                onCommit: { viewModel.commitEditing() },
                onInsertLineBelow: { viewModel.insertLineBelowDuringEdit() },
                onCancel: { viewModel.cancelEditing() }
            )
            .id("\(side)-\(lineNumber)")
        } else if lineNumber == nil {
            Text(" ")
                .font(.system(size: 13, design: .monospaced))
        } else if segments.isEmpty || (segments.count == 1 && segments[0].text.isEmpty) {
            Text(" ")
                .font(.system(size: 13, design: .monospaced))
        } else {
            Text(attributedLine)
                .font(.system(size: 13, design: .monospaced))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var attributedLine: AttributedString {
        var result = AttributedString()
        for segment in segments {
            var part = AttributedString(segment.text)
            switch segment.kind {
            case .equal:
                part.foregroundColor = Color.primary
            case .removed:
                part.backgroundColor = Color.red.opacity(0.28)
                part.foregroundColor = Color(nsColor: .systemRed)
                part.font = .system(size: 13, weight: .semibold, design: .monospaced)
            case .added:
                part.backgroundColor = Color.green.opacity(0.28)
                part.foregroundColor = Color(nsColor: .systemGreen)
                part.font = .system(size: 13, weight: .semibold, design: .monospaced)
            }
            result.append(part)
        }

        if viewModel.isFindPresented,
           !viewModel.findQuery.isEmpty,
           let lineNumber {
            let lineMatches = viewModel.findMatches.filter { $0.side == side && $0.lineNumber == lineNumber }
            if !lineMatches.isEmpty {
                let fullString = String(result.characters)
                let activeID = viewModel.activeFindMatch?.id
                for match in lineMatches {
                    if let swiftRange = Range(match.lineRange, in: fullString),
                       let lower = AttributedString.Index(swiftRange.lowerBound, within: result),
                       let upper = AttributedString.Index(swiftRange.upperBound, within: result) {
                        let attrRange = lower..<upper
                        if match.id == activeID {
                            result[attrRange].backgroundColor = Color.orange.opacity(0.82)
                            result[attrRange].foregroundColor = Color.black
                        } else {
                            result[attrRange].backgroundColor = Color.yellow.opacity(0.42)
                        }
                    }
                }
            }
        }

        return result
    }

    private var rowBackground: Color {
        switch (rowKind, side) {
        case (.equal, _):
            return .clear
        case (.removed, .left):
            return Color.red.opacity(0.09)
        case (.removed, .right):
            return Color.secondary.opacity(0.05)
        case (.added, .right):
            return Color.green.opacity(0.09)
        case (.added, .left):
            return Color.secondary.opacity(0.05)
        case (.modified, .left):
            return Color.red.opacity(0.06)
        case (.modified, .right):
            return Color.green.opacity(0.06)
        }
    }

    private var gutterBackground: Color {
        switch (rowKind, side) {
        case (.removed, .left), (.modified, .left):
            return Color.red.opacity(0.08)
        case (.added, .right), (.modified, .right):
            return Color.green.opacity(0.08)
        default:
            return Color.secondary.opacity(0.04)
        }
    }
}

private struct InlineLineEditor: NSViewRepresentable {
    @Binding var text: String
    let onCommit: () -> Void
    let onInsertLineBelow: () -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.delegate = context.coordinator
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        field.textColor = NSColor.labelColor
        field.lineBreakMode = .byTruncatingTail
        field.stringValue = text
        field.isAutomaticTextCompletionEnabled = false

        DispatchQueue.main.async {
            field.window?.makeFirstResponder(field)
            if let editor = field.currentEditor() {
                editor.selectedRange = NSRange(location: field.stringValue.utf16.count, length: 0)
            }
        }
        return field
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: InlineLineEditor
        private var finishedExplicitly = false

        init(_ parent: InlineLineEditor) {
            self.parent = parent
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            parent.text = field.stringValue
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            if !finishedExplicitly {
                parent.onCommit()
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                let flags = NSApp.currentEvent?.modifierFlags ?? []
                if flags.contains(.option) {
                    finishedExplicitly = true
                    parent.onInsertLineBelow()
                } else {
                    finishedExplicitly = true
                    parent.onCommit()
                }
                return true
            }
            if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
                finishedExplicitly = true
                parent.onCancel()
                return true
            }
            return false
        }
    }
}
