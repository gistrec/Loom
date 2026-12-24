import Foundation

struct LocalTime: Equatable {
    static let arithmeticSeconds: Range<Double> = 86_400 ..< 4_102_358_400

    let year: Int
    let month: Int
    let day: Int
    let hour: Int
    let minute: Int
    let second: Int
    let weekday: Int
    let dayOfYear: Int

    init?(_ date: Date, offset: Int) {
        guard Self.arithmeticSeconds.contains(date.timeIntervalSince1970) else { return nil }
        let seconds = Int((date.timeIntervalSinceReferenceDate + Double(offset)).rounded(.down)) + Int(Date.timeIntervalBetween1970AndReferenceDate)
        let days = seconds / 86_400
        let daysSince1968 = days + 731
        let fourYears = daysSince1968 / 1_461
        let dayOfFourYears = daysSince1968 % 1_461
        let isLeap = dayOfFourYears < 366
        let yearOfFour = isLeap ? 0 : (dayOfFourYears - 1) / 365
        let dayIndex = isLeap ? dayOfFourYears : (dayOfFourYears - 1) % 365
        func start(of month: Int) -> Int { LoomDate.commonYearMonthOffsets[month - 1] + (isLeap && month > 2 ? 1 : 0) }
        var month = min(dayIndex / 28 + 1, 12)
        while start(of: month) > dayIndex { month -= 1 }
        year = 1968 + fourYears * 4 + yearOfFour
        self.month = month
        day = dayIndex - start(of: month) + 1
        hour = seconds % 86_400 / 3_600
        minute = seconds % 3_600 / 60
        second = seconds % 60
        weekday = (days + 4) % 7 + 1
        dayOfYear = dayIndex + 1
    }

    init(_ date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .weekday], from: date)
        year = parts.year ?? 1970
        month = parts.month ?? 1
        day = parts.day ?? 1
        hour = parts.hour ?? 0
        minute = parts.minute ?? 0
        second = parts.second ?? 0
        weekday = parts.weekday ?? 1
        dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
    }
}
