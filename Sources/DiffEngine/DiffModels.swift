import Foundation

/// Represents a segment inside a single line after word-level diffing.
public enum InlineSegmentKind: Sendable, Equatable {
    case equal
    case removed
    case added
}

public struct InlineSegment: Sendable, Equatable, Identifiable {
    public let id: Int
    public let text: String
    public let kind: InlineSegmentKind

    public init(id: Int, text: String, kind: InlineSegmentKind) {
        self.id = id
        self.text = text
        self.kind = kind
    }
}

/// Visual classification of a side-by-side diff row.
public enum DiffRowKind: Sendable, Equatable {
    case equal
    case removed
    case added
    case modified
}

/// A single aligned row in the side-by-side diff view.
public struct DiffRow: Sendable, Equatable, Identifiable {
    public let id: Int
    public let kind: DiffRowKind
    public let leftLineNumber: Int?
    public let rightLineNumber: Int?
    public let leftSegments: [InlineSegment]
    public let rightSegments: [InlineSegment]

    public init(
        id: Int,
        kind: DiffRowKind,
        leftLineNumber: Int?,
        rightLineNumber: Int?,
        leftSegments: [InlineSegment],
        rightSegments: [InlineSegment]
    ) {
        self.id = id
        self.kind = kind
        self.leftLineNumber = leftLineNumber
        self.rightLineNumber = rightLineNumber
        self.leftSegments = leftSegments
        self.rightSegments = rightSegments
    }
}

/// Classification of a contiguous block of changes.
public enum DiffHunkKind: Sendable, Equatable {
    case unchanged
    case removed
    case added
    case modified
}

/// A contiguous block of lines (either unchanged or a mergeable difference).
public struct DiffHunk: Sendable, Equatable, Identifiable {
    public let id: Int
    public let kind: DiffHunkKind
    /// 0-based line index range in the left document.
    public let leftRange: Range<Int>
    /// 0-based line index range in the right document.
    public let rightRange: Range<Int>
    public let rows: [DiffRow]

    public var isChange: Bool {
        kind != .unchanged
    }

    public init(
        id: Int,
        kind: DiffHunkKind,
        leftRange: Range<Int>,
        rightRange: Range<Int>,
        rows: [DiffRow]
    ) {
        self.id = id
        self.kind = kind
        self.leftRange = leftRange
        self.rightRange = rightRange
        self.rows = rows
    }
}

/// Summary statistics for a diff result.
public struct DiffSummary: Sendable, Equatable {
    public let changeCount: Int
    public let addedWords: Int
    public let removedWords: Int
    public let addedLines: Int
    public let removedLines: Int

    public var isIdentical: Bool {
        changeCount == 0
    }
}

/// Options controlling how text comparison behaves.
public struct DiffOptions: Sendable, Equatable {
    public var ignoreWhitespace: Bool
    public var ignoreCase: Bool

    public init(ignoreWhitespace: Bool = false, ignoreCase: Bool = false) {
        self.ignoreWhitespace = ignoreWhitespace
        self.ignoreCase = ignoreCase
    }
}

/// Complete diff result between two texts.
public struct DiffResult: Sendable, Equatable {
    public let leftLines: [String]
    public let rightLines: [String]
    public let hunks: [DiffHunk]
    public let summary: DiffSummary

    public var changeHunks: [DiffHunk] {
        hunks.filter(\.isChange)
    }
}

/// Direction for merging a change between panes.
public enum MergeDirection: Sendable, Equatable {
    case leftToRight
    case rightToLeft
}
