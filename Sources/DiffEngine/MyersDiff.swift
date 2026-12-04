import Foundation

/// Represents an edit operation between two sequences.
enum SequenceEdit: Equatable {
    case equal(leftIndex: Int, rightIndex: Int)
    case delete(leftIndex: Int)
    case insert(rightIndex: Int)
}

/// Pure Swift longest-common-subsequence diff with prefix/suffix trimming.
enum SequenceDiff {
    static func diff<T: Equatable>(
        _ left: [T],
        _ right: [T],
        isEqual: (T, T) -> Bool = { $0 == $1 }
    ) -> [SequenceEdit] {
        let leftCount = left.count
        let rightCount = right.count

        // Trim common prefix
        var prefix = 0
        while prefix < leftCount && prefix < rightCount && isEqual(left[prefix], right[prefix]) {
            prefix += 1
        }

        // Trim common suffix
        var suffix = 0
        while suffix < (leftCount - prefix)
            && suffix < (rightCount - prefix)
            && isEqual(left[leftCount - 1 - suffix], right[rightCount - 1 - suffix])
        {
            suffix += 1
        }

        var edits: [SequenceEdit] = []
        edits.reserveCapacity(max(leftCount, rightCount))

        for i in 0..<prefix {
            edits.append(.equal(leftIndex: i, rightIndex: i))
        }

        let midLeftCount = leftCount - prefix - suffix
        let midRightCount = rightCount - prefix - suffix

        if midLeftCount == 0 {
            for j in 0..<midRightCount {
                edits.append(.insert(rightIndex: prefix + j))
            }
        } else if midRightCount == 0 {
            for i in 0..<midLeftCount {
                edits.append(.delete(leftIndex: prefix + i))
            }
        } else {
            let midEdits = computeLCS(
                left: left,
                leftOffset: prefix,
                leftCount: midLeftCount,
                right: right,
                rightOffset: prefix,
                rightCount: midRightCount,
                isEqual: isEqual
            )
            edits.append(contentsOf: midEdits)
        }

        for s in 0..<suffix {
            edits.append(.equal(
                leftIndex: leftCount - suffix + s,
                rightIndex: rightCount - suffix + s
            ))
        }

        return edits
    }

    private static func computeLCS<T>(
        left: [T],
        leftOffset: Int,
        leftCount: Int,
        right: [T],
        rightOffset: Int,
        rightCount: Int,
        isEqual: (T, T) -> Bool
    ) -> [SequenceEdit] {
        // Fallback to linear delete+insert for gigantic single-hunk diffs to avoid excessive memory.
        if leftCount * rightCount > 4_000_000 {
            var fallback: [SequenceEdit] = []
            for i in 0..<leftCount {
                fallback.append(.delete(leftIndex: leftOffset + i))
            }
            for j in 0..<rightCount {
                fallback.append(.insert(rightIndex: rightOffset + j))
            }
            return fallback
        }

        let cols = rightCount + 1
        var dp = [Int](repeating: 0, count: (leftCount + 1) * cols)

        for i in stride(from: leftCount - 1, through: 0, by: -1) {
            let rowOffset = i * cols
            let nextRowOffset = (i + 1) * cols
            let leftItem = left[leftOffset + i]
            for j in stride(from: rightCount - 1, through: 0, by: -1) {
                if isEqual(leftItem, right[rightOffset + j]) {
                    dp[rowOffset + j] = dp[nextRowOffset + j + 1] + 1
                } else {
                    let down = dp[nextRowOffset + j]
                    let rightVal = dp[rowOffset + j + 1]
                    dp[rowOffset + j] = down >= rightVal ? down : rightVal
                }
            }
        }

        var result: [SequenceEdit] = []
        result.reserveCapacity(leftCount + rightCount)
        var i = 0
        var j = 0
        while i < leftCount && j < rightCount {
            if isEqual(left[leftOffset + i], right[rightOffset + j]) {
                result.append(.equal(leftIndex: leftOffset + i, rightIndex: rightOffset + j))
                i += 1
                j += 1
            } else if dp[(i + 1) * cols + j] >= dp[i * cols + (j + 1)] {
                result.append(.delete(leftIndex: leftOffset + i))
                i += 1
            } else {
                result.append(.insert(rightIndex: rightOffset + j))
                j += 1
            }
        }
        while i < leftCount {
            result.append(.delete(leftIndex: leftOffset + i))
            i += 1
        }
        while j < rightCount {
            result.append(.insert(rightIndex: rightOffset + j))
            j += 1
        }
        return result
    }
}
