import AppKit
import DiffEngine
import SwiftUI
import UniformTypeIdentifiers

enum PaneSide {
    case left
    case right
}

enum WorkspaceMode: String, CaseIterable, Identifiable {
    case compare = "Diff & Merge"
    case edit = "Edit Text"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .compare:
            return "arrow.left.arrow.right.square"
        case .edit:
            return "square.and.pencil"
        }
    }

    var tooltip: String {
        switch self {
        case .compare:
            return "Compare side-by-side, highlight word differences, merge changes, or click any line to edit inline (⌘E)"
        case .edit:
            return "Edit Original and Modified documents freely as plain text side-by-side (⌘E)"
        }
    }
}

struct EditingCell: Equatable {
    let side: PaneSide
    let lineNumber: Int // 1-based
}

struct FindMatch: Equatable, Identifiable {
    let id: Int
    let side: PaneSide
    let hunkID: Int
    let rowID: Int
    let lineNumber: Int // 1-based
    let lineRange: NSRange // UTF-16 range inside that line
    let documentRange: NSRange // UTF-16 range inside the full pane text
}

private struct TextSnapshot: Equatable {
    let left: String
    let right: String
}

@MainActor
final class DiffViewModel: ObservableObject {
    @Published var leftText: String = "" {
        didSet {
            if !isApplyingProgrammaticChange {
                scheduleRecompute()
            }
        }
    }

    @Published var rightText: String = "" {
        didSet {
            if !isApplyingProgrammaticChange {
                scheduleRecompute()
            }
        }
    }

    @Published var leftTitle: String = "Original"
    @Published var rightTitle: String = "Modified"
    @Published var leftURL: URL?
    @Published var rightURL: URL?

    @Published var mode: WorkspaceMode = .compare
    @Published var showOnlyChanges: Bool = false
    @Published var ignoreWhitespace: Bool = false {
        didSet { recomputeNow() }
    }
    @Published var ignoreCase: Bool = false {
        didSet { recomputeNow() }
    }

    @Published private(set) var diffResult: DiffResult = DiffEngine.diff(left: "", right: "")
    @Published var activeHunkID: Int?
    @Published var editingCell: EditingCell?
    @Published var editingDraft: String = ""
    @Published var showHelp: Bool = false
    @Published var statusMessage: String?
    @Published var hoverHint: String?

    // MARK: - Find (⌘F)
    @Published var isFindPresented: Bool = false
    @Published var findQuery: String = "" {
        didSet { recomputeFindMatches(resetIndex: true) }
    }
    @Published var findCaseSensitive: Bool = false {
        didSet { recomputeFindMatches(resetIndex: true) }
    }
    @Published private(set) var findMatches: [FindMatch] = []
    @Published var activeFindMatchIndex: Int = 0
    @Published var findFocusTrigger: Int = 0

    var activeFindMatch: FindMatch? {
        guard !findMatches.isEmpty,
              activeFindMatchIndex >= 0,
              activeFindMatchIndex < findMatches.count else {
            return nil
        }
        return findMatches[activeFindMatchIndex]
    }

    var leftCharCount: Int { leftText.count }
    var rightCharCount: Int { rightText.count }

    var leftWordCount: Int {
        Self.countWords(in: leftText)
    }

    var rightWordCount: Int {
        Self.countWords(in: rightText)
    }

    private static func countWords(in text: String) -> Int {
        guard !text.isEmpty else { return 0 }
        var count = 0
        var inWord = false
        for scalar in text.unicodeScalars {
            if CharacterSet.whitespacesAndNewlines.contains(scalar) {
                inWord = false
            } else if !inWord {
                inWord = true
                count += 1
            }
        }
        return count
    }

    private var undoStack: [TextSnapshot] = []
    private var redoStack: [TextSnapshot] = []
    private var isApplyingProgrammaticChange = false
    private var recomputeWorkItem: DispatchWorkItem?
    private var lastTypingTimestamp: Date = .distantPast

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    var hasAnyText: Bool {
        !leftText.isEmpty || !rightText.isEmpty
    }

    var visibleHunks: [DiffHunk] {
        if showOnlyChanges {
            return diffResult.hunks.filter(\.isChange)
        }
        return diffResult.hunks
    }

    init() {
        recomputeNow()
    }

    // MARK: - Mode Switching (Animated)

    func setMode(_ newMode: WorkspaceMode) {
        guard mode != newMode else { return }
        commitEditing()
        if newMode == .compare {
            NSApp.keyWindow?.makeFirstResponder(nil)
        }
        mode = newMode
    }

    func toggleMode() {
        setMode(mode == .compare ? .edit : .compare)
    }

    func setHoverHint(_ hint: String?, isHovering: Bool) {
        if isHovering {
            hoverHint = hint
        } else if hoverHint == hint {
            hoverHint = nil
        }
    }

    // MARK: - Diff Computation

    private func scheduleRecompute() {
        recomputeWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.recomputeNow()
        }
        recomputeWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: item)
    }

    func recomputeNow() {
        recomputeWorkItem?.cancel()
        let options = DiffOptions(
            ignoreWhitespace: ignoreWhitespace,
            ignoreCase: ignoreCase
        )
        let result = DiffEngine.diff(left: leftText, right: rightText, options: options)
        diffResult = result

        if let currentID = activeHunkID,
           result.changeHunks.contains(where: { $0.id == currentID }) {
            recomputeFindMatches(resetIndex: false)
            return
        }
        activeHunkID = result.changeHunks.first?.id
        recomputeFindMatches(resetIndex: false)
    }

    // MARK: - Find Actions

    func openFind() {
        commitEditing()
        isFindPresented = true
        findFocusTrigger += 1
        recomputeFindMatches(resetIndex: false)
    }

    func closeFind() {
        isFindPresented = false
    }

    func findNext() {
        guard !findMatches.isEmpty else { return }
        activeFindMatchIndex = (activeFindMatchIndex + 1) % findMatches.count
    }

    func findPrevious() {
        guard !findMatches.isEmpty else { return }
        activeFindMatchIndex = (activeFindMatchIndex - 1 + findMatches.count) % findMatches.count
    }

    func recomputeFindMatches(resetIndex: Bool) {
        let query = findQuery
        guard !query.isEmpty else {
            findMatches = []
            activeFindMatchIndex = 0
            return
        }

        let compareOptions: NSString.CompareOptions = findCaseSensitive ? [] : [.caseInsensitive]
        let leftLineOffsets = Self.lineUTF16Offsets(in: leftText)
        let rightLineOffsets = Self.lineUTF16Offsets(in: rightText)

        var matches: [FindMatch] = []
        var nextID = 0

        for hunk in diffResult.hunks {
            for row in hunk.rows {
                if let leftLineNum = row.leftLineNumber {
                    let lineText = row.leftSegments.map(\.text).joined()
                    let nsLine = lineText as NSString
                    let docBase = leftLineNum - 1 < leftLineOffsets.count ? leftLineOffsets[leftLineNum - 1] : 0
                    var searchRange = NSRange(location: 0, length: nsLine.length)
                    while searchRange.location < nsLine.length {
                        let found = nsLine.range(of: query, options: compareOptions, range: searchRange)
                        if found.location == NSNotFound || found.length == 0 { break }
                        matches.append(
                            FindMatch(
                                id: nextID,
                                side: .left,
                                hunkID: hunk.id,
                                rowID: row.id,
                                lineNumber: leftLineNum,
                                lineRange: found,
                                documentRange: NSRange(location: docBase + found.location, length: found.length)
                            )
                        )
                        nextID += 1
                        let nextLoc = found.location + found.length
                        searchRange = NSRange(location: nextLoc, length: nsLine.length - nextLoc)
                    }
                }

                if let rightLineNum = row.rightLineNumber {
                    let lineText = row.rightSegments.map(\.text).joined()
                    let nsLine = lineText as NSString
                    let docBase = rightLineNum - 1 < rightLineOffsets.count ? rightLineOffsets[rightLineNum - 1] : 0
                    var searchRange = NSRange(location: 0, length: nsLine.length)
                    while searchRange.location < nsLine.length {
                        let found = nsLine.range(of: query, options: compareOptions, range: searchRange)
                        if found.location == NSNotFound || found.length == 0 { break }
                        matches.append(
                            FindMatch(
                                id: nextID,
                                side: .right,
                                hunkID: hunk.id,
                                rowID: row.id,
                                lineNumber: rightLineNum,
                                lineRange: found,
                                documentRange: NSRange(location: docBase + found.location, length: found.length)
                            )
                        )
                        nextID += 1
                        let nextLoc = found.location + found.length
                        searchRange = NSRange(location: nextLoc, length: nsLine.length - nextLoc)
                    }
                }
            }
        }

        findMatches = matches
        if matches.isEmpty {
            activeFindMatchIndex = 0
        } else if resetIndex || activeFindMatchIndex >= matches.count {
            activeFindMatchIndex = 0
        }
    }

    private static func lineUTF16Offsets(in text: String) -> [Int] {
        guard !text.isEmpty else { return [] }
        let ns = text as NSString
        var offsets: [Int] = [0]
        var i = 0
        let len = ns.length
        while i < len {
            let ch = ns.character(at: i)
            if ch == 0x0D { // \r
                if i + 1 < len && ns.character(at: i + 1) == 0x0A {
                    i += 2
                } else {
                    i += 1
                }
                offsets.append(i)
            } else if ch == 0x0A { // \n
                i += 1
                offsets.append(i)
            } else {
                i += 1
            }
        }
        return offsets
    }

    // MARK: - Full-Editor Typing Undo Support

    func recordTypingSnapshotIfNeeded() {
        let now = Date()
        if now.timeIntervalSince(lastTypingTimestamp) > 1.0 {
            pushUndoSnapshot()
        }
        lastTypingTimestamp = now
    }

    // MARK: - Inline Editing in Diff & Merge

    func beginEditing(side: PaneSide, lineNumber: Int) {
        if let current = editingCell {
            if current.side == side && current.lineNumber == lineNumber {
                return
            }
            commitEditing()
        }

        let lines = DiffEngine.splitLines(side == .left ? leftText : rightText)
        let idx = lineNumber - 1
        guard idx >= 0, idx < lines.count else { return }

        editingDraft = lines[idx]
        editingCell = EditingCell(side: side, lineNumber: lineNumber)
    }

    func commitEditing(newText: String? = nil) {
        guard let cell = editingCell else { return }
        let replacement = newText ?? editingDraft
        editingCell = nil

        let source = cell.side == .left ? leftText : rightText
        var lines = DiffEngine.splitLines(source)
        let idx = cell.lineNumber - 1
        guard idx >= 0, idx < lines.count else { return }

        if lines[idx] != replacement {
            pushUndoSnapshot()
            lines[idx] = replacement
            let updated = DiffEngine.joinLines(lines)
            if cell.side == .left {
                applyTexts(left: updated, right: rightText)
            } else {
                applyTexts(left: leftText, right: updated)
            }
            flashStatus("Updated line \(cell.lineNumber)")
        }
    }

    func insertLineBelowDuringEdit() {
        guard let cell = editingCell else { return }
        let replacement = editingDraft
        let source = cell.side == .left ? leftText : rightText
        var lines = DiffEngine.splitLines(source)
        let idx = cell.lineNumber - 1
        guard idx >= 0, idx < lines.count else { return }

        pushUndoSnapshot()
        lines[idx] = replacement
        lines.insert("", at: idx + 1)
        let updated = DiffEngine.joinLines(lines)
        if cell.side == .left {
            applyTexts(left: updated, right: rightText)
        } else {
            applyTexts(left: leftText, right: updated)
        }
        editingDraft = ""
        editingCell = EditingCell(side: cell.side, lineNumber: cell.lineNumber + 1)
    }

    func cancelEditing() {
        editingCell = nil
        editingDraft = ""
    }

    // MARK: - Merge & Undo/Redo

    func mergeHunk(_ hunk: DiffHunk, direction: MergeDirection) {
        commitEditing()
        pushUndoSnapshot()
        let updated = DiffEngine.merge(
            hunk: hunk,
            direction: direction,
            leftText: leftText,
            rightText: rightText
        )
        applyTexts(left: updated.left, right: updated.right)
        flashStatus(direction == .leftToRight ? "Applied change Left → Right" : "Applied change Right → Left")
    }

    func mergeAll(direction: MergeDirection) {
        commitEditing()
        guard !diffResult.summary.isIdentical else { return }
        pushUndoSnapshot()
        let updated = DiffEngine.mergeAll(
            direction: direction,
            leftText: leftText,
            rightText: rightText
        )
        applyTexts(left: updated.left, right: updated.right)
        flashStatus(direction == .leftToRight ? "Merged all Left → Right" : "Merged all Right → Left")
    }

    func undo() {
        cancelEditing()
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(TextSnapshot(left: leftText, right: rightText))
        applyTexts(left: previous.left, right: previous.right)
        flashStatus("Undid last action")
    }

    func redo() {
        cancelEditing()
        guard let next = redoStack.popLast() else { return }
        undoStack.append(TextSnapshot(left: leftText, right: rightText))
        applyTexts(left: next.left, right: next.right)
        flashStatus("Redid action")
    }

    private func pushUndoSnapshot() {
        let current = TextSnapshot(left: leftText, right: rightText)
        if undoStack.last != current {
            undoStack.append(current)
            if undoStack.count > 50 {
                undoStack.removeFirst()
            }
        }
        redoStack.removeAll()
    }

    private func applyTexts(left: String, right: String) {
        isApplyingProgrammaticChange = true
        leftText = left
        rightText = right
        isApplyingProgrammaticChange = false
        recomputeNow()
    }

    // MARK: - Navigation

    func selectNextChange() {
        commitEditing()
        let changes = diffResult.changeHunks
        guard !changes.isEmpty else { return }
        guard let currentID = activeHunkID,
              let idx = changes.firstIndex(where: { $0.id == currentID }) else {
            activeHunkID = changes.first?.id
            return
        }
        let nextIdx = (idx + 1) % changes.count
        activeHunkID = changes[nextIdx].id
    }

    func selectPreviousChange() {
        commitEditing()
        let changes = diffResult.changeHunks
        guard !changes.isEmpty else { return }
        guard let currentID = activeHunkID,
              let idx = changes.firstIndex(where: { $0.id == currentID }) else {
            activeHunkID = changes.last?.id
            return
        }
        let prevIdx = (idx - 1 + changes.count) % changes.count
        activeHunkID = changes[prevIdx].id
    }

    // MARK: - Pane Actions

    func swapSides() {
        commitEditing()
        guard hasAnyText || leftTitle != "Original" || rightTitle != "Modified" else { return }
        pushUndoSnapshot()
        let tempText = leftText
        let tempTitle = leftTitle
        let tempURL = leftURL
        applyTexts(left: rightText, right: tempText)
        leftTitle = rightTitle
        rightTitle = tempTitle
        leftURL = rightURL
        rightURL = tempURL
        flashStatus("Swapped Original and Modified sides")
    }

    func clearAll() {
        cancelEditing()
        guard hasAnyText else { return }
        pushUndoSnapshot()
        applyTexts(left: "", right: "")
        leftTitle = "Original"
        rightTitle = "Modified"
        leftURL = nil
        rightURL = nil
        flashStatus("Cleared both panes")
    }

    func clearSide(_ side: PaneSide) {
        cancelEditing()
        let targetText = side == .left ? leftText : rightText
        guard !targetText.isEmpty else { return }
        pushUndoSnapshot()
        switch side {
        case .left:
            applyTexts(left: "", right: rightText)
            leftTitle = "Original"
            leftURL = nil
            flashStatus("Cleared Original pane")
        case .right:
            applyTexts(left: leftText, right: "")
            rightTitle = "Modified"
            rightURL = nil
            flashStatus("Cleared Modified pane")
        }
    }

    func paste(to side: PaneSide) {
        cancelEditing()
        guard let string = NSPasteboard.general.string(forType: .string) else { return }
        pushUndoSnapshot()
        switch side {
        case .left:
            applyTexts(left: string, right: rightText)
        case .right:
            applyTexts(left: leftText, right: string)
        }
        if mode == .edit && !leftText.isEmpty && !rightText.isEmpty {
            setMode(.compare)
        }
        flashStatus(side == .left ? "Pasted clipboard into Original" : "Pasted clipboard into Modified")
    }

    func copy(from side: PaneSide) {
        commitEditing()
        let text = side == .left ? leftText : rightText
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        flashStatus(side == .left ? "Copied Original to clipboard" : "Copied Modified to clipboard")
    }

    func openFile(for side: PaneSide) {
        commitEditing()
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.text, .plainText, .sourceCode, .json, .xml, .data]
        if panel.runModal() == .OK, let url = panel.url {
            loadFile(url: url, into: side)
        }
    }

    func loadFile(url: URL, into side: PaneSide) {
        cancelEditing()
        guard let content = (try? String(contentsOf: url, encoding: .utf8))
            ?? (try? String(contentsOf: url, encoding: .isoLatin1)) else {
            flashStatus("Could not read file as plain text")
            return
        }
        pushUndoSnapshot()
        switch side {
        case .left:
            applyTexts(left: content, right: rightText)
            leftTitle = url.lastPathComponent
            leftURL = url
        case .right:
            applyTexts(left: leftText, right: content)
            rightTitle = url.lastPathComponent
            rightURL = url
        }
        setMode(.compare)
        flashStatus("Loaded \(url.lastPathComponent)")
    }

    func saveFile(for side: PaneSide) {
        commitEditing()
        let content = side == .left ? leftText : rightText
        let existingURL = side == .left ? leftURL : rightURL

        if let url = existingURL {
            do {
                try content.write(to: url, atomically: true, encoding: .utf8)
                flashStatus("Saved \(url.lastPathComponent)")
                return
            } catch {
                // Fall back to save panel
            }
        }

        let panel = NSSavePanel()
        let baseTitle = side == .left ? leftTitle : rightTitle
        panel.nameFieldStringValue = baseTitle.contains(".") ? baseTitle : "\(baseTitle).txt"
        panel.allowedContentTypes = [.plainText, .text]
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try content.write(to: url, atomically: true, encoding: .utf8)
                if side == .left {
                    leftURL = url
                    leftTitle = url.lastPathComponent
                } else {
                    rightURL = url
                    rightTitle = url.lastPathComponent
                }
                flashStatus("Saved \(url.lastPathComponent)")
            } catch {
                flashStatus("Failed to save file")
            }
        }
    }

    func loadSample() {
        cancelEditing()
        pushUndoSnapshot()
        let sampleLeft = """
        Welcome to DiffChecker for macOS.
        This minimal tool compares two plain text documents side by side.

        Key capabilities:
        - Spot single word differences immediately.
        - Merge any change from left to right, or right to left.
        - Undo actions with Command-Z at any time.

        Status: Draft version 1.0
        """

        let sampleRight = """
        Welcome to DiffChecker for macOS!
        This fast, minimal tool compares two plain text documents side by side.

        Key capabilities:
        - Spot single word differences immediately with smart color highlights.
        - Merge any change from left to right, or right to left.
        - Undo or redo actions with Command-Z at any time.
        - Drop text files directly into either pane.

        Status: Ready for release 1.1
        """

        applyTexts(left: sampleLeft, right: sampleRight)
        leftTitle = "Original"
        rightTitle = "Modified"
        leftURL = nil
        rightURL = nil
        setMode(.compare)
    }

    private func flashStatus(_ message: String) {
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            if self?.statusMessage == message {
                self?.statusMessage = nil
            }
        }
    }
}
