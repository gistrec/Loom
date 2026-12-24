import Foundation
import XCTest
@testable import LoomCore

final class DayStartTests: XCTestCase {
    private var previousZone: String?

    override func setUp() {
        previousZone = ProcessInfo.processInfo.environment["TZ"]
    }

    override func tearDown() {
        use(previousZone)
    }

    private func use(_ zone: String?) {
        if let zone { setenv("TZ", zone, 1) } else { unsetenv("TZ") }
        NSTimeZone.resetSystemTimeZone()
    }

    private struct Day: Hashable {
        let year, month, day: Int
    }

    private struct Generator {
        var state: UInt64
        mutating func next(_ range: ClosedRange<Int>) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return range.lowerBound + Int((state >> 33) % UInt64(range.count))
        }
    }

    private func calendar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    private func reference(_ day: Day, _ calendar: Calendar) -> Value {
        guard let date = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day)),
              calendar.component(.day, from: date) == day.day else { return .null }
        return .int(Int(calendar.startOfDay(for: date).timeIntervalSince1970))
    }

    private func differences(_ days: some Sequence<Day>, in zone: String) throws -> [String] {
        use(zone)
        XCTAssertEqual(TimeZone.current.identifier, zone)
        let calendar = calendar(try XCTUnwrap(TimeZone(identifier: zone)))
        return days.compactMap { day in
            let expected = reference(day, calendar)
            let found = LoomLibraries.standard.callPure("time.dayStart", [.int(day.year), .int(day.month), .int(day.day)])
            return found == expected ? nil : "\(zone) \(day.year)-\(day.month)-\(day.day): \(found), not \(expected)"
        }
    }

    private func days(around instants: ClosedRange<Double>, _ calendar: Calendar) -> [Day] {
        stride(from: instants.lowerBound - 3 * 86400, through: instants.upperBound + 3 * 86400, by: 86400).map {
            let parts = calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: $0))
            return Day(year: parts.year!, month: parts.month!, day: parts.day!)
        }
    }

    func testMatchesTheCalendarAroundEveryOffsetChange() throws {
        let utc = calendar(LoomDate.utc)
        let step = 5.0 * 86400
        var changes = 0
        for name in TimeZone.knownTimeZoneIdentifiers {
            let zone = try XCTUnwrap(TimeZone(identifier: name))
            var near: Set<Day> = []
            var offset = zone.secondsFromGMT(for: Date(timeIntervalSince1970: -2_208_988_800))
            for start in stride(from: -2_208_988_800, to: 4_133_980_800, by: step) {
                let next = zone.secondsFromGMT(for: Date(timeIntervalSince1970: start + step))
                guard next != offset else { continue }
                offset = next
                changes += 1
                near.formUnion(days(around: start...(start + step), utc))
            }
            XCTAssertEqual(try differences(near, in: name), [])
        }
        XCTAssertGreaterThan(changes, 10_000)
    }

    func testMatchesTheCalendarOnRandomAndInvalidDays() throws {
        var generator = Generator(state: 1582)
        let offsets = ["GMT+1500", "GMT-1500", "GMT+0530", "GMT"]
        let formerNames = ["Asia/Calcutta", "US/Pacific", "Europe/Kiev"]
        for zone in TimeZone.knownTimeZoneIdentifiers + offsets + formerNames {
            let days = (0..<300).map { index in
                Day(year: generator.next(index < 100 ? 1...9999 : 1880...2100), month: generator.next(1...12), day: generator.next(1...31))
            }
            XCTAssertEqual(try differences(days, in: zone), [])
        }
    }

    func testMatchesTheCalendarAtTheEdgesOfTheCalendar() throws {
        let years = [1, 2, 4, 100, 1500, 1581, 1582, 1583, 1600, 1700, 1900, 2000, 2024, 2026, 2100, 9998, 9999]
        let days = years.flatMap { year in (1...12).flatMap { month in (1...31).map { Day(year: year, month: month, day: $0) } } }
        for zone in ["GMT", "Europe/Moscow", "America/New_York", "Asia/Manila", "America/Juneau", "Pacific/Apia", "Pacific/Kiritimati"] {
            XCTAssertEqual(try differences(days, in: zone), [])
        }
        for (year, month, day) in [(0, 1, 1), (10_000, 1, 1), (2026, 0, 1), (2026, 13, 1), (2026, 1, 0), (2026, 1, 32), (.min, 1, 1), (2026, .max, 1), (2026, 1, .max)] {
            XCTAssertEqual(LoomLibraries.standard.callPure("time.dayStart", [.int(year), .int(month), .int(day)]), .null)
        }
    }
}
