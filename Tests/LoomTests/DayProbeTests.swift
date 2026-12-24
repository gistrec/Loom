import Foundation
import XCTest
@testable import LoomCore

final class DayProbeTests: XCTestCase {
    private func use(_ zone: String?) {
        if let zone { setenv("TZ", zone, 1) } else { unsetenv("TZ") }
        NSTimeZone.resetSystemTimeZone()
    }

    private func start(_ y: Int, _ m: Int, _ d: Int) -> Value {
        LoomLibraries.standard.callPure("time.dayStart", [.int(y), .int(m), .int(d)])
    }

    func testPrintEdges() {
        let cases: [(String, [(Int, Int, Int)])] = [
            ("Pacific/Apia", [(2011, 12, 28), (2011, 12, 29), (2011, 12, 30), (2011, 12, 31), (2012, 1, 1)]),
            ("Pacific/Kwajalein", [(1993, 8, 19), (1993, 8, 20), (1993, 8, 21), (1993, 8, 22), (1993, 8, 23)]),
            ("America/Sao_Paulo", [(2018, 11, 3), (2018, 11, 4), (2018, 11, 5), (2018, 2, 17), (2018, 2, 18), (2018, 2, 19)]),
            ("America/Havana", [(2024, 3, 9), (2024, 3, 10), (2024, 3, 11), (2024, 11, 2), (2024, 11, 3), (2024, 11, 4)]),
            ("Asia/Beirut", [(2024, 3, 30), (2024, 3, 31), (2024, 4, 1), (2024, 10, 26), (2024, 10, 27), (2024, 10, 28)]),
            ("Asia/Tehran", [(2022, 3, 21), (2022, 3, 22), (2022, 3, 23), (2022, 9, 21), (2022, 9, 22), (2022, 9, 23)]),
            ("Atlantic/Azores", [(2024, 3, 30), (2024, 3, 31), (2024, 4, 1), (2024, 10, 26), (2024, 10, 27), (2024, 10, 28)]),
            ("Africa/Monrovia", [(1919, 6, 1), (1971, 12, 31), (1972, 1, 7), (1972, 1, 8)]),
            ("Europe/Amsterdam", [(1930, 1, 1), (1937, 7, 1)]),
            ("Asia/Manila", [(1844, 12, 30), (1844, 12, 31), (1845, 1, 1)]),
            ("America/Juneau", [(1867, 10, 17), (1867, 10, 18), (1867, 10, 19)]),
            ("UTC", [(1, 1, 1), (4, 2, 29), (1500, 2, 29), (1582, 10, 4), (1582, 10, 5), (1582, 10, 14), (1582, 10, 15), (1583, 1, 1), (1700, 2, 29), (1900, 2, 29), (2000, 2, 29), (2024, 2, 29), (2026, 2, 29), (2026, 2, 30), (2026, 4, 31), (9999, 12, 31), (0, 1, 1), (10_000, 1, 1)]),
            ("Europe/Moscow", [(1, 1, 1), (1582, 10, 4), (1582, 10, 5), (1582, 10, 14), (1582, 10, 15), (1600, 2, 29), (1700, 2, 29), (2024, 2, 29), (2026, 2, 7), (9999, 12, 31)]),
            ("GMT+1500", [(2026, 2, 7)]), ("GMT-1500", [(2026, 2, 7)]),
            ("Asia/Calcutta", [(2026, 2, 7)]), ("Asia/Kolkata", [(2026, 2, 7)]), ("US/Pacific", [(2026, 2, 7)]), ("Europe/Kiev", [(2026, 2, 7)]),
        ]
        defer { use(nil) }
        for (zone, days) in cases {
            use(zone)
            for (y, m, d) in days { print("EDGE \(zone) \(TimeZone.current.identifier) \(y)-\(m)-\(d) \(start(y, m, d))") }
        }
    }

    func testEveryDayInEveryZone() throws {
        defer { use(nil) }
        var fast = 0, slow = 0, wrong = 0, invalidNames = 0
        for name in TimeZone.knownTimeZoneIdentifiers {
            use(name)
            let zone = try XCTUnwrap(TimeZone(identifier: name))
            if TimeZone.current.identifier != name { invalidNames += 1; print("NAME \(name) \(TimeZone.current.identifier)") }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            for year in 1844...2060 {
                for month in 1...12 {
                    for day in 1...31 {
                        var expected = Value.null
                        if let date = calendar.date(from: DateComponents(year: year, month: month, day: day)), calendar.component(.day, from: date) == day {
                            expected = .int(Int(calendar.startOfDay(for: date).timeIntervalSince1970))
                            let utc = LoomDate.parse(String(format: "%04d-%02d-%02dT00:00:00Z", year, month, day))
                            if day == 1, let seconds = LoomDate.instant(utc)?.timeIntervalSince1970 {
                                if zone.secondsFromGMT(for: Date(timeIntervalSince1970: seconds - 86400)) == zone.secondsFromGMT(for: Date(timeIntervalSince1970: seconds + 86400)) { fast += 1 } else { slow += 1 }
                            }
                        }
                        let found = start(year, month, day)
                        if found != expected {
                            wrong += 1
                            if wrong < 50 { print("WRONG \(name) \(year)-\(month)-\(day) \(found) \(expected)") }
                        }
                    }
                }
            }
        }
        print("TOTAL first days fast \(fast) slow \(slow) wrong \(wrong) names \(invalidNames) of \(TimeZone.knownTimeZoneIdentifiers.count)")
        XCTAssertEqual(wrong, 0)
    }
}
