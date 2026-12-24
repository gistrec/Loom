import Foundation
import XCTest
@testable import LoomCore

final class LocalTimeTests: XCTestCase {
    private var bits: UInt64 = 1

    private func random(_ range: Range<Double>) -> Double {
        bits = bits &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return range.lowerBound + Double(bits >> 11) / Double(1 << 53) * (range.upperBound - range.lowerBound)
    }

    private func calendar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    private func check(_ times: [Double], in zone: TimeZone, file: StaticString = #filePath, line: UInt = #line) {
        let calendar = calendar(zone)
        for time in times {
            let date = Date(timeIntervalSince1970: time)
            let expected = LocalTime(date, calendar: calendar)
            guard let found = LocalTime(date, offset: zone.secondsFromGMT(for: date)), found == expected else {
                return XCTFail("\(zone.identifier) at \(time) is not \(expected)", file: file, line: line)
            }
        }
    }

    func testEveryZoneMatchesTheCalendarAroundItsClockChanges() {
        for identifier in TimeZone.knownTimeZoneIdentifiers {
            guard let zone = TimeZone(identifier: identifier) else { continue }
            var times: [Double] = []
            for _ in 0..<12 {
                let time = random(LocalTime.arithmeticSeconds)
                times += [time, time.rounded(.down)]
                guard let change = zone.nextDaylightSavingTimeTransition(after: Date(timeIntervalSince1970: time))?.timeIntervalSince1970 else { continue }
                times += [change - 1, change - 0.5, change, change + 1].filter(LocalTime.arithmeticSeconds.contains)
            }
            check(times, in: zone)
        }
    }

    func testEveryDayMatchesTheCalendar() {
        let days = stride(from: LocalTime.arithmeticSeconds.lowerBound, to: LocalTime.arithmeticSeconds.upperBound, by: 86_400)
        check(days.flatMap { [$0, $0 + 86_399] }, in: LoomDate.utc)
    }

    func testFractionsAndTheEdgesOfTheRangeMatchTheCalendar() {
        let range = LocalTime.arithmeticSeconds
        for identifier in ["UTC", "Asia/Kathmandu", "Pacific/Chatham", "America/St_Johns", "Pacific/Apia", "Africa/Monrovia", "Pacific/Kiritimati", "Etc/GMT+12"] {
            guard let zone = TimeZone(identifier: identifier) else { continue }
            check([range.lowerBound, range.lowerBound + 1, range.upperBound - 1, 951_782_399, 951_782_400, 1_325_239_200, 1_325_239_199.5], in: zone)
            check([1_766_534_400, 1_766_534_399.5, 1_766_534_399.999, 1_766_534_400.001, 1_766_534_400.5], in: zone)
        }
    }

    func testTimesOutsideTheRangeUseTheCalendar() {
        for time in [LocalTime.arithmeticSeconds.lowerBound - 1, LocalTime.arithmeticSeconds.upperBound, -1, -12_219_292_800, 253_402_300_799] {
            XCTAssertNil(LocalTime(Date(timeIntervalSince1970: time), offset: 0))
        }
        let zone = TimeZone(identifier: "America/New_York") ?? LoomDate.utc
        let date = Date(timeIntervalSince1970: -2_000_000_000)
        let expected = LocalTime(date, calendar: calendar(zone))
        guard case let .record(parts) = LoomLocaleFormatters.parts(of: date, timeZone: zone) else { return XCTFail("no record") }
        XCTAssertEqual(parts["year"], .int(expected.year))
        XCTAssertEqual(parts["dayOfYear"], .int(expected.dayOfYear))
        XCTAssertEqual(parts["tzOffset"], .int(zone.secondsFromGMT(for: date)))
    }

    func testNearlyWholeSecondsSurvey() {
        var different = 0
        for index in 0..<1_000 {
            let time = Double(1_766_534_400 + index * 7_919).nextDown
            let date = Date(timeIntervalSince1970: time)
            if LocalTime(date, offset: 0) != LocalTime(date, calendar: calendar(LoomDate.utc)) { different += 1 }
        }
        print("SURVEY nearly whole seconds: \(different) of 1000 differ")
    }
}
