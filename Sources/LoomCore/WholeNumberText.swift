import Foundation

final class NumberText {
    let formatter: NumberFormatter
    private lazy var wholeNumbers = WholeNumberStyle(formatter)

    init(_ formatter: NumberFormatter) {
        self.formatter = formatter
    }

    func string(_ value: Int64) -> String? {
        wholeNumbers?.string(value) ?? formatter.string(from: LoomFormatters.exactNumber(value))
    }
}

struct WholeNumberStyle {
    private static let samples: [Int64] = [0, 10, 987, 1_234, 12_345, 123_456, 1_234_567, .max, -1, -12_345_678, .min]

    private let digits: [[UInt8]]
    private let separator: [UInt8]
    private let lastGroup: Int
    private let otherGroups: Int
    private let shortestGrouped: Int
    private let negativePrefix: [UInt8]
    private let negativeSuffix: [UInt8]

    init?(_ formatter: NumberFormatter) {
        func system(_ value: Int64) -> String { formatter.string(from: LoomFormatters.exactNumber(value)) ?? "" }
        var digits: [String] = []
        var separators: [(text: String, digitsAfter: Int)] = []
        for character in system(9_876_543_210) {
            if character.wholeNumberValue == 9 - digits.count {
                digits.append(String(character))
            } else {
                separators.append((String(character), 10 - digits.count))
            }
        }
        let negative = system(-1)
        guard digits.count == 10, let one = negative.range(of: digits[8]) else { return nil }
        self.digits = digits.reversed().map { Array($0.utf8) }
        separator = Array((separators.last?.text ?? "").utf8)
        lastGroup = separators.last?.digitsAfter ?? 10
        otherGroups = separators.count > 1 ? separators[separators.count - 2].digitsAfter - lastGroup : lastGroup
        shortestGrouped = separators.isEmpty ? .max : system(1_234).count > 4 ? 4 : 5
        negativePrefix = Array(negative[..<one.lowerBound].utf8)
        negativeSuffix = Array(negative[one.upperBound...].utf8)
        guard otherGroups > 0, Self.samples.allSatisfy({ string($0).utf8.elementsEqual(system($0).utf8) }) else { return nil }
    }

    func string(_ value: Int64) -> String {
        var text = value < 0 ? negativePrefix : []
        text.reserveCapacity(32)
        let plain = String(value.magnitude).utf8
        let isGrouped = plain.count >= shortestGrouped
        var remaining = plain.count
        for digit in plain {
            for byte in digits[Int(digit) - 48] { text.append(byte) }
            remaining -= 1
            if isGrouped, remaining >= lastGroup, (remaining - lastGroup) % otherGroups == 0 {
                for byte in separator { text.append(byte) }
            }
        }
        if value < 0 { text += negativeSuffix }
        return String(decoding: text, as: UTF8.self)
    }
}
