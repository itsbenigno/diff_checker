import Foundation

/// Main entry point for computing smart line + word diffs and applying bidirectional merges.
public enum DiffEngine {
    /// Splits text into lines using `\n` (normalizing `\r\n` and `\r`).
    public static func splitLines(_ text: String) -> [String] {
        guard !text.isEmpty else { return [] }
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        return normalized.components(separatedBy: "\n")
    }

    public static func joinLines(_ lines: [String]) -> String {
        lines.joined(separator: "\n")
    }

    /// Computes a full diff result with hunks, aligned rows, and word-level highlights.
    public static func diff(
        left: String,
        right: String,
        options: DiffOptions = DiffOptions()
    ) -> DiffResult {
        let leftLines = splitLines(left)
        let rightLines = splitLines(right)

        let edits = SequenceDiff.diff(leftLines, rightLines) { lhs, rhs in
            linesMatch(lhs, rhs, options: options)
        }

        var hunks: [DiffHunk] = []
        var hunkID = 0
        var rowID = 0
        var changeCount = 0
        var addedWords = 0
        var removedWords = 0
        var addedLines = 0
        var removedLines = 0

        var index = 0
        while index < edits.count {
            if case .equal = edits[index] {
                var rows: [DiffRow] = []
                let startLeft = indexLeft(edits[index])
                let startRight = indexRight(edits[index])
                var endLeft = startLeft
                var endRight = startRight

                while index < edits.count, case let .equal(li, ri) = edits[index] {
                    let lineTextLeft = leftLines[li]
                    let lineTextRight = rightLines[ri]
                    rows.append(
                        DiffRow(
                            id: rowID,
                            kind: .equal,
                            leftLineNumber: li + 1,
                            rightLineNumber: ri + 1,
                            leftSegments: [InlineSegment(id: 0, text: lineTextLeft, kind: .equal)],
                            rightSegments: [InlineSegment(id: 0, text: lineTextRight, kind: .equal)]
                        )
                    )
                    rowID += 1
                    endLeft = li + 1
                    endRight = ri + 1
                    index += 1
                }

                hunks.append(
                    DiffHunk(
                        id: hunkID,
                        kind: .unchanged,
                        leftRange: startLeft..<endLeft,
                        rightRange: startRight..<endRight,
                        rows: rows
                    )
                )
                hunkID += 1
            } else {
                var deletedIndices: [Int] = []
                var insertedIndices: [Int] = []

                while index < edits.count {
                    switch edits[index] {
                    case .equal:
                        break
                    case let .delete(li):
                        deletedIndices.append(li)
                        index += 1
                        continue
                    case let .insert(ri):
                        insertedIndices.append(ri)
                        index += 1
                        continue
                    }
                    break
                }

                let leftRange: Range<Int>
                if let first = deletedIndices.first, let last = deletedIndices.last {
                    leftRange = first..<(last + 1)
                } else {
                    let anchor = anchorLeftIndex(edits: edits, beforeIndex: index)
                    leftRange = anchor..<anchor
                }

                let rightRange: Range<Int>
                if let first = insertedIndices.first, let last = insertedIndices.last {
                    rightRange = first..<(last + 1)
                } else {
                    let anchor = anchorRightIndex(edits: edits, beforeIndex: index)
                    rightRange = anchor..<anchor
                }

                let kind: DiffHunkKind
                if !deletedIndices.isEmpty && !insertedIndices.isEmpty {
                    kind = .modified
                } else if !deletedIndices.isEmpty {
                    kind = .removed
                } else {
                    kind = .added
                }

                var rows: [DiffRow] = []
                let pairCount = min(deletedIndices.count, insertedIndices.count)

                for p in 0..<pairCount {
                    let li = deletedIndices[p]
                    let ri = insertedIndices[p]
                    let leftLine = leftLines[li]
                    let rightLine = rightLines[ri]

                    let inline = WordTokenizer.inlineDiff(
                        left: leftLine,
                        right: rightLine,
                        options: options
                    )
                    addedWords += inline.addedWords
                    removedWords += inline.removedWords

                    rows.append(
                        DiffRow(
                            id: rowID,
                            kind: .modified,
                            leftLineNumber: li + 1,
                            rightLineNumber: ri + 1,
                            leftSegments: inline.left,
                            rightSegments: inline.right
                        )
                    )
                    rowID += 1
                }

                if deletedIndices.count > pairCount {
                    for p in pairCount..<deletedIndices.count {
                        let li = deletedIndices[p]
                        let leftLine = leftLines[li]
                        removedLines += 1
                        removedWords += WordTokenizer.countWords(in: leftLine)
                        rows.append(
                            DiffRow(
                                id: rowID,
                                kind: .removed,
                                leftLineNumber: li + 1,
                                rightLineNumber: nil,
                                leftSegments: [InlineSegment(id: 0, text: leftLine, kind: .removed)],
                                rightSegments: []
                            )
                        )
                        rowID += 1
                    }
                }

                if insertedIndices.count > pairCount {
                    for p in pairCount..<insertedIndices.count {
                        let ri = insertedIndices[p]
                        let rightLine = rightLines[ri]
                        addedLines += 1
                        addedWords += WordTokenizer.countWords(in: rightLine)
                        rows.append(
                            DiffRow(
                                id: rowID,
                                kind: .added,
                                leftLineNumber: nil,
                                rightLineNumber: ri + 1,
                                leftSegments: [],
                                rightSegments: [InlineSegment(id: 0, text: rightLine, kind: .added)]
                            )
                        )
                        rowID += 1
                    }
                }

                changeCount += 1
                hunks.append(
                    DiffHunk(
                        id: hunkID,
                        kind: kind,
                        leftRange: leftRange,
                        rightRange: rightRange,
                        rows: rows
                    )
                )
                hunkID += 1
            }
        }

        let summary = DiffSummary(
            changeCount: changeCount,
            addedWords: addedWords,
            removedWords: removedWords,
            addedLines: addedLines,
            removedLines: removedLines
        )

        return DiffResult(
            leftLines: leftLines,
            rightLines: rightLines,
            hunks: hunks,
            summary: summary
        )
    }

    /// Applies a single hunk merge in the requested direction and returns the updated `(left, right)` texts.
    public static func merge(
        hunk: DiffHunk,
        direction: MergeDirection,
        leftText: String,
        rightText: String
    ) -> (left: String, right: String) {
        guard hunk.isChange else {
            return (leftText, rightText)
        }

        var leftLines = splitLines(leftText)
        var rightLines = splitLines(rightText)

        switch direction {
        case .leftToRight:
            let safeLeft = clamp(hunk.leftRange, to: leftLines.count)
            let safeRight = clamp(hunk.rightRange, to: rightLines.count)
            let replacement = Array(leftLines[safeLeft])
            rightLines.replaceSubrange(safeRight, with: replacement)
        case .rightToLeft:
            let safeLeft = clamp(hunk.leftRange, to: leftLines.count)
            let safeRight = clamp(hunk.rightRange, to: rightLines.count)
            let replacement = Array(rightLines[safeRight])
            leftLines.replaceSubrange(safeLeft, with: replacement)
        }

        return (joinLines(leftLines), joinLines(rightLines))
    }

    /// Merges all changes from one side to the other.
    public static func mergeAll(
        direction: MergeDirection,
        leftText: String,
        rightText: String
    ) -> (left: String, right: String) {
        switch direction {
        case .leftToRight:
            return (leftText, leftText)
        case .rightToLeft:
            return (rightText, rightText)
        }
    }

    private static func linesMatch(_ lhs: String, _ rhs: String, options: DiffOptions) -> Bool {
        var a = lhs
        var b = rhs
        if options.ignoreWhitespace {
            a = a.components(separatedBy: .whitespaces).filter { !$0.isEmpty }.joined(separator: " ")
            b = b.components(separatedBy: .whitespaces).filter { !$0.isEmpty }.joined(separator: " ")
        }
        if options.ignoreCase {
            return a.localizedCaseInsensitiveCompare(b) == .orderedSame
        }
        return a == b
    }

    private static func indexLeft(_ edit: SequenceEdit) -> Int {
        if case let .equal(li, _) = edit { return li }
        return 0
    }

    private static func indexRight(_ edit: SequenceEdit) -> Int {
        if case let .equal(_, ri) = edit { return ri }
        return 0
    }

    private static func anchorLeftIndex(edits: [SequenceEdit], beforeIndex: Int) -> Int {
        for i in stride(from: beforeIndex - 1, through: 0, by: -1) {
            switch edits[i] {
            case let .equal(li, _): return li + 1
            case let .delete(li): return li + 1
            case .insert: continue
            }
        }
        return 0
    }

    private static func anchorRightIndex(edits: [SequenceEdit], beforeIndex: Int) -> Int {
        for i in stride(from: beforeIndex - 1, through: 0, by: -1) {
            switch edits[i] {
            case let .equal(_, ri): return ri + 1
            case let .insert(ri): return ri + 1
            case .delete: continue
            }
        }
        return 0
    }

    private static func clamp(_ range: Range<Int>, to count: Int) -> Range<Int> {
        let lower = min(max(0, range.lowerBound), count)
        let upper = min(max(lower, range.upperBound), count)
        return lower..<upper
    }
}
