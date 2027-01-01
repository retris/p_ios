import Foundation

/// A calendar date without a time zone. Plain day arithmetic, so clock changes can't shift it.
struct CivilDate: Hashable, Sendable {
    /// Days since 1 January 1970.
    let dayNumber: Int
    let year: Int
    let month: Int
    let day: Int

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    init(dayNumber: Int) {
        let date = Date(timeIntervalSince1970: Double(dayNumber) * 86_400)
        let parts = Self.utc.dateComponents([.year, .month, .day], from: date)
        self.dayNumber = dayNumber
        year = parts.year!
        month = parts.month!
        day = parts.day!
    }

    init(_ year: Int, _ month: Int, _ day: Int) {
        let date = Self.utc.date(from: DateComponents(year: year, month: month, day: day))!
        self.init(dayNumber: Int((date.timeIntervalSince1970 / 86_400).rounded(.down)))
    }

    func adding(_ days: Int) -> CivilDate { CivilDate(dayNumber: dayNumber + days) }

    /// 0 is Monday, 6 is Sunday. 1 January 1970 was a Thursday.
    var weekday: Int { ((dayNumber + 3) % 7 + 7) % 7 }

    /// ISO 8601 week number: the week belongs to the year its Thursday is in.
    var week: Int {
        let thursday = adding(3 - weekday)
        return (thursday.dayNumber - CivilDate(thursday.year, 1, 1).dayNumber) / 7 + 1
    }
}

/// Wall-clock time in Finland, whatever the device's time zone.
struct HelsinkiTime {
    let date: CivilDate
    let minute: Int

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Helsinki")!
        return calendar
    }()

    init(_ instant: Date) {
        let parts = Self.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: instant)
        date = CivilDate(parts.year!, parts.month!, parts.day!)
        minute = parts.hour! * 60 + parts.minute!
    }
}
