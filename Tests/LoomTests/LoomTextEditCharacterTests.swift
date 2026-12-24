import XCTest
@testable import LoomCore

final class LoomTextEditCharacterTests: XCTestCase {
    private struct Random: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return (state ^ (state >> 33)) &* 0xff51afd7ed558ccd
        }
    }

    private struct Walk {
        let characters: [Character]
        let starts: [Int]

        init(_ text: String) {
            characters = Array(text)
            starts = characters.reduce(into: [0]) { $0.append($0[$0.count - 1] + $1.utf16.count) }
        }

        func index(_ offset: Int) -> Int { starts.lastIndex { $0 <= offset } ?? 0 }

        func start(_ index: Int) -> Int { starts[max(0, min(characters.count, index))] }

        func word(from offset: Int, forward: Bool) -> Int {
            var at = index(offset)
            if !forward, starts[at] < offset { at += 1 }
            for letters in [false, true] {
                while forward ? at < characters.count : at > 0, LoomTextEdit.isWord(characters, forward ? at : at - 1) == letters { at += forward ? 1 : -1 }
            }
            return starts[at]
        }

        private func kind(_ at: Int) -> Int {
            characters[at].isNewline ? 0 : LoomTextEdit.isWord(characters, at) ? 1 : characters[at].isWhitespace ? 2 : 3
        }

        func word(at offset: Int) -> Range<Int> {
            var start = index(offset)
            if start == characters.count || kind(start) == 0 { start -= 1 }
            guard start >= 0, kind(start) != 0 else { return offset..<offset }
            let found = kind(start)
            var end = start + 1
            while start > 0, kind(start - 1) == found { start -= 1 }
            while end < characters.count, kind(end) == found { end += 1 }
            return starts[start]..<starts[end]
        }
    }

    private static let pieces = [
        "a", "Z", "7", " ", "_", ".", ",", "'", "\u{2019}", "\n", "\r", "\r\n", "\t", "\0", "я", "ё", "е\u{308}", "\u{301}", "\u{200d}", "\u{fe0f}", "\u{20e3}", "1\u{fe0f}\u{20e3}",
        "日本", "か\u{3099}", "한", "\u{1112}", "\u{1161}", "\u{11ab}", "क\u{94d}ष", "\u{94d}", "\u{600}", "\u{e33}", "שלום", "😀", "👍🏽", "\u{1f3fd}", "👨‍👩‍👧", "❤️‍🔥",
        "\u{1f1f7}", "🇷🇺", "🇯🇵🇺🇸", "🏴\u{e0067}\u{e0062}\u{e007f}", "\u{2028}", "\u{1d400}"
    ]

    func testEveryOffsetFindsTheSameCharactersAsAWalkFromTheStart() {
        var random = Random(state: 11)
        for _ in 0..<600 {
            let text = (0..<Int.random(in: 0...14, using: &random)).map { _ in Self.pieces.randomElement(using: &random)! }.joined()
            let edit = LoomTextEdit(text), walk = Walk(text)
            for offset in -1...edit.length + 1 {
                let snapped = edit.snapped(offset), index = walk.index(snapped), start = walk.start(index), isInside = start < snapped
                XCTAssertEqual(edit.characters(before: offset), index, text.debugDescription)
                XCTAssertEqual(edit.character(at: offset), start, text.debugDescription)
                XCTAssertEqual(edit.before(offset), isInside ? start : walk.start(index - 1), text.debugDescription)
                XCTAssertEqual(edit.after(offset), walk.start(index + 1), text.debugDescription)
                XCTAssertEqual(edit.characterEnd(at: offset), start == max(0, min(edit.length, offset)) ? start : walk.start(index + 1), text.debugDescription)
                XCTAssertEqual(edit.word(at: offset), walk.word(at: snapped), text.debugDescription)
                for forward in [false, true] { XCTAssertEqual(edit.word(from: offset, forward: forward), walk.word(from: snapped, forward: forward), text.debugDescription) }
            }
            var bytes = 0, units = 0
            for scalar in text.unicodeScalars {
                for byte in 0..<UTF8.width(scalar) { XCTAssertEqual(edit.offset(byte: bytes + byte), units, text.debugDescription) }
                bytes += UTF8.width(scalar)
                units += UTF16.width(scalar)
            }
            XCTAssertEqual([-1, bytes, bytes + 1].map(edit.offset(byte:)), [0, units, units])
        }
    }

    func testALimitCountsCharactersAndNotTheirUnits() {
        var edit = LoomTextEdit("👨‍👩‍👧👨‍👩‍👧", limit: 4)
        edit.replace(with: "🇯🇵🇯🇵🇯🇵")
        XCTAssertEqual(edit.text, "👨‍👩‍👧👨‍👩‍👧🇯🇵🇯🇵")
        edit = LoomTextEdit("ab", limit: 4)
        edit.replace(with: "cde")
        XCTAssertEqual(edit.text, "abcd")
    }
}
