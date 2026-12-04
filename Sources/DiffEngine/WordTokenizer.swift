import Foundation

/// Tokenizes text into words, whitespace runs, and punctuation symbols for smart word-level diffing.
enum WordTokenizer {
    enum TokenKind {
        case word
        case whitespace
        case symbol
    }

    struct Token: Equatable {
        let text: String
        let kind: TokenKind
    }

    static func tokenize(_ line: String) -> [Token] {
        guard !line.isEmpty else { return [] }

        var tokens: [Token] = []
        var current = ""
        var currentKind: TokenKind?

        func flush() {
            if let kind = currentKind, !current.isEmpty {
                tokens.append(Token(text: current, kind: kind))
                current = ""
                currentKind = nil
            }
        }

        for ch in line {
            let kind: TokenKind
            if ch.isWhitespace {
                kind = .whitespace
            } else if ch.isLetter || ch.isNumber || ch == "_" {
                kind = .word
            } else {
                kind = .symbol
            }

            if kind == .symbol {
                flush()
                tokens.append(Token(text: String(ch), kind: .symbol))
            } else if kind == currentKind {
                current.append(ch)
            } else {
                flush()
                currentKind = kind
                current.append(ch)
            }
        }
        flush()

        return tokens
    }

    /// Computes word-level inline segments for a pair of modified lines.
    static func inlineDiff(
        left: String,
        right: String,
        options: DiffOptions
    ) -> (left: [InlineSegment], right: [InlineSegment], addedWords: Int, removedWords: Int) {
        let leftTokens = tokenize(left)
        let rightTokens = tokenize(right)

        let edits = SequenceDiff.diff(leftTokens, rightTokens) { lhs, rhs in
            if options.ignoreWhitespace && lhs.kind == .whitespace && rhs.kind == .whitespace {
                return true
            }
            if options.ignoreCase {
                return lhs.text.localizedCaseInsensitiveCompare(rhs.text) == .orderedSame
            }
            return lhs.text == rhs.text
        }

        var leftSegments: [InlineSegment] = []
        var rightSegments: [InlineSegment] = []
        var addedWords = 0
        var removedWords = 0
        var nextID = 0

        func appendSegment(to list: inout [InlineSegment], text: String, kind: InlineSegmentKind) {
            if let last = list.last, last.kind == kind {
                list[list.count - 1] = InlineSegment(id: last.id, text: last.text + text, kind: kind)
            } else {
                list.append(InlineSegment(id: nextID, text: text, kind: kind))
                nextID += 1
            }
        }

        for edit in edits {
            switch edit {
            case let .equal(li, ri):
                appendSegment(to: &leftSegments, text: leftTokens[li].text, kind: .equal)
                appendSegment(to: &rightSegments, text: rightTokens[ri].text, kind: .equal)
            case let .delete(li):
                let token = leftTokens[li]
                appendSegment(to: &leftSegments, text: token.text, kind: .removed)
                if token.kind == .word {
                    removedWords += 1
                }
            case let .insert(ri):
                let token = rightTokens[ri]
                appendSegment(to: &rightSegments, text: token.text, kind: .added)
                if token.kind == .word {
                    addedWords += 1
                }
            }
        }

        return (leftSegments, rightSegments, addedWords, removedWords)
    }

    static func countWords(in line: String) -> Int {
        tokenize(line).filter { $0.kind == .word }.count
    }
}
