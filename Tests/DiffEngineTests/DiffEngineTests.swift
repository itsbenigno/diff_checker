import XCTest
@testable import DiffEngine

final class DiffEngineTests: XCTestCase {
    func testIdenticalTexts() {
        let text = "Hello world\nSecond line"
        let result = DiffEngine.diff(left: text, right: text)

        XCTAssertTrue(result.summary.isIdentical)
        XCTAssertEqual(result.summary.changeCount, 0)
        XCTAssertEqual(result.hunks.count, 1)
        XCTAssertEqual(result.hunks[0].kind, .unchanged)
    }

    func testSingleWordAddition() {
        let left = "The quick fox jumps over the lazy dog."
        let right = "The quick brown fox jumps over the lazy dog."

        let result = DiffEngine.diff(left: left, right: right)

        XCTAssertEqual(result.summary.changeCount, 1)
        XCTAssertEqual(result.summary.addedWords, 1)
        XCTAssertEqual(result.summary.removedWords, 0)

        let hunk = result.changeHunks[0]
        XCTAssertEqual(hunk.kind, .modified)
        let row = hunk.rows[0]
        XCTAssertTrue(row.rightSegments.contains(where: { $0.kind == .added && $0.text.contains("brown") }))
        XCTAssertTrue(row.leftSegments.allSatisfy { $0.kind == .equal })
    }

    func testSingleWordReplacement() {
        let left = "Release version 1.0 is ready."
        let right = "Release version 2.0 is ready."

        let result = DiffEngine.diff(left: left, right: right)

        XCTAssertEqual(result.summary.changeCount, 1)
        let row = result.changeHunks[0].rows[0]
        XCTAssertTrue(row.leftSegments.contains(where: { $0.kind == .removed && $0.text == "1" }))
        XCTAssertTrue(row.rightSegments.contains(where: { $0.kind == .added && $0.text == "2" }))
    }

    func testMergeModifiedLeftToRight() {
        let left = "Line one\nHello world\nLine three"
        let right = "Line one\nHello macOS\nLine three"

        let result = DiffEngine.diff(left: left, right: right)
        let hunk = result.changeHunks[0]

        let merged = DiffEngine.merge(
            hunk: hunk,
            direction: .leftToRight,
            leftText: left,
            rightText: right
        )

        XCTAssertEqual(merged.left, left)
        XCTAssertEqual(merged.right, left)
    }

    func testMergeAddedLineRightToLeft() {
        let left = "First\nThird"
        let right = "First\nSecond\nThird"

        let result = DiffEngine.diff(left: left, right: right)
        let hunk = result.changeHunks[0]
        XCTAssertEqual(hunk.kind, .added)

        let merged = DiffEngine.merge(
            hunk: hunk,
            direction: .rightToLeft,
            leftText: left,
            rightText: right
        )

        XCTAssertEqual(merged.left, right)
        XCTAssertEqual(merged.right, right)
    }

    func testMergeAddedLineLeftToRight() {
        let left = "First\nThird"
        let right = "First\nSecond\nThird"

        let result = DiffEngine.diff(left: left, right: right)
        let hunk = result.changeHunks[0]

        let merged = DiffEngine.merge(
            hunk: hunk,
            direction: .leftToRight,
            leftText: left,
            rightText: right
        )

        XCTAssertEqual(merged.left, left)
        XCTAssertEqual(merged.right, left)
    }

    func testIgnoreOptions() {
        let left = "Hello   World"
        let right = "hello world"

        let strict = DiffEngine.diff(left: left, right: right)
        XCTAssertFalse(strict.summary.isIdentical)

        let relaxed = DiffEngine.diff(
            left: left,
            right: right,
            options: DiffOptions(ignoreWhitespace: true, ignoreCase: true)
        )
        XCTAssertTrue(relaxed.summary.isIdentical)
    }
}
