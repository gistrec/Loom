import Foundation
import XCTest
@testable import LoomCompiler
@testable import LoomCore

final class WholeNumberTextTests: XCTestCase {
    private final class LocaleEnvironment: LoomEnvironment {
        let loomLocale: Locale
        let loomTimeZone = TimeZone(identifier: "UTC") ?? .current

        init(_ locale: String) { loomLocale = Locale(identifier: locale) }

        func localized(_ key: String) -> String { key }
    }

    private static let edges: [Int64] = {
        var values: [Int64] = Array(0...10) + [1 << 53, 1 << 53 - 1, 1 << 53 + 1, .max, .max - 1]
        var power: Int64 = 10
        for _ in 1...17 {
            power *= 10
            values += [power - 1, power, power + 1]
        }
        return values + values.map { -$0 } + [.min]
    }()

    private static let numberingSystems = ["arab", "arabext", "deva", "beng", "fullwide", "mathsanb", "adlm", "hanidec"].map { "en_US@numbers=\($0)" }
    private static let numeralSystems = ["armn", "armnlow", "cyrl", "ethi", "geor", "grek", "greklow", "hans", "hansfin", "hant", "hantfin", "hebr", "jpan", "jpanfin", "roman", "romanlow", "taml"].map { "en_US@numbers=\($0)" }

    private var bits: UInt64 = 1

    private func random() -> Int64 {
        bits = bits &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        let mixed = Int64(bitPattern: bits ^ bits >> 29)
        return mixed >> (bits >> 58)
    }

    private func reference(_ locale: Locale, _ maxFractionDigits: Int?) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        if let maxFractionDigits { formatter.maximumFractionDigits = maxFractionDigits }
        LoomLocaleFormatters.applyGrouping(to: formatter, locale: locale)
        return formatter
    }

    private func check(_ values: [Int64], _ locale: Locale, _ maxFractionDigits: Int?, file: StaticString = #filePath, line: UInt = #line) {
        let system = reference(locale, maxFractionDigits)
        for value in values {
            let expected = system.string(from: LoomFormatters.exactNumber(value)) ?? ""
            let text = LoomFormatters.formatNumber(value, locale: locale, maxFractionDigits: maxFractionDigits) ?? ""
            guard text.utf8.elementsEqual(expected.utf8) else {
                return XCTFail("\(locale.identifier), \(value) with \(String(describing: maxFractionDigits)) digits: \(text) is not \(expected)", file: file, line: line)
            }
        }
    }

    func testWholeNumbersMatchTheSystemFormatInEveryLocale() {
        for (index, identifier) in (Locale.availableIdentifiers.sorted() + Self.numberingSystems).enumerated() {
            let locale = Locale(identifier: identifier)
            check(Self.edges + (0..<20).map { _ in random() }, locale, nil)
            check([0, 7, 1_234, -1_234, 12_345, 1_234_567, -9_876_543_210], locale, index % 13)
        }
    }

    func testNumeralsWithoutDigitsKeepTheSystemFormat() {
        for identifier in Self.numeralSystems {
            let locale = Locale(identifier: identifier)
            XCTAssertNil(WholeNumberStyle(reference(locale, nil)), identifier)
            check([0, 1, 7, 10, 99, 1_234, 12_345, -1, -1_234], locale, nil)
        }
    }

    func testEveryDigitLimitKeepsWholeNumbers() {
        for identifier in ["en_US", "es_ES", "hi_IN", "ar_EG", "sv_SE"] {
            for digits in 0...12 { check(Self.edges, Locale(identifier: identifier), digits) }
        }
    }

    func testCommonLocalesDoNotNeedTheSystemFormat() {
        for identifier in ["en_US", "ru_RU", "de_CH", "es_ES", "pt_PT", "pl_PL", "hi_IN", "ne_NP", "ar_EG", "fa_IR", "he_IL", "sv_SE", "en_US_POSIX"] {
            XCTAssertNotNil(WholeNumberStyle(reference(Locale(identifier: identifier), nil)), identifier)
        }
    }

    func testAPatternThatTheStyleCannotDescribeKeepsTheSystemFormat() {
        let formatter = reference(Locale(identifier: "en_US"), nil)
        formatter.minimumIntegerDigits = 3
        XCTAssertNil(WholeNumberStyle(formatter))
        XCTAssertEqual(NumberText(formatter).string(7), "007")
        formatter.minimumIntegerDigits = 1
        formatter.positivePrefix = "+"
        XCTAssertNil(WholeNumberStyle(formatter))
        XCTAssertEqual(NumberText(formatter).string(1_234), "+1,234")
    }

    func testDocumentsFollowTheLocaleOfEachCall() throws {
        let document = try LoomCompiler.compile("state value = 0\nstate out = nil\non run { out = formatNumber(value) }\nText(\"\")")
        for value in [-1_234_567, 1_234, 0] {
            for identifier in ["en_US", "hi_IN", "es_ES", "ar_EG", "en_US"] {
                let runtime = LoomRuntime(document: document, environment: LocaleEnvironment(identifier), initialState: ["value": .int(value)])
                _ = runtime.handle("run")
                XCTAssertEqual(runtime.value(of: "out")?.asString, reference(Locale(identifier: identifier), nil).string(from: NSNumber(value: value)), identifier)
            }
        }
    }

    func testSurvey() {
        var fallbacks: [String] = []
        let identifiers = Locale.availableIdentifiers.sorted() + Self.numberingSystems + Self.numeralSystems
        for identifier in identifiers where WholeNumberStyle(reference(Locale(identifier: identifier), nil)) == nil {
            fallbacks.append("\(identifier) \(reference(Locale(identifier: identifier), nil).string(from: -1_234_567) ?? "nil")")
        }
        print("SURVEY \(identifiers.count) locales, \(fallbacks.count) fall back: \(fallbacks)")
    }
}
