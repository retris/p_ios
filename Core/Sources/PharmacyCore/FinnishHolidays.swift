/// Days on which ordinary weekday hours can't be trusted.
enum SpecialDay: Equatable {
    case publicHoliday
    /// Christmas Eve and Midsummer Eve: not public holidays, but most places close early.
    case eve

    init?(_ date: CivilDate) {
        if Self.isPublicHoliday(date) {
            self = .publicHoliday
        } else if (date.month, date.day) == (12, 24) || Self.isSaturday(date.adding(1), from: (6, 20)) {
            self = .eve
        } else {
            return nil
        }
    }

    static func isPublicHoliday(_ date: CivilDate) -> Bool {
        switch (date.month, date.day) {
        // New Year, Epiphany, May Day, Independence Day, Christmas Day, St Stephen's Day.
        case (1, 1), (1, 6), (5, 1), (12, 6), (12, 25), (12, 26): return true
        default: break
        }
        // Good Friday, Easter, Easter Monday, Ascension Day, Pentecost.
        if [-2, 0, 1, 39, 49].contains(date.dayNumber - easter(date.year).dayNumber) { return true }
        // Midsummer Day is the Saturday of 20–26 June, All Saints' Day that of 31 October – 6 November.
        return isSaturday(date, from: (6, 20)) || isSaturday(date, from: (10, 31))
    }

    private static func isSaturday(_ date: CivilDate, from start: (month: Int, day: Int)) -> Bool {
        date.weekday == 5 && (0..<7).contains(date.dayNumber - CivilDate(date.year, start.month, start.day).dayNumber)
    }

    /// Easter Sunday in the Gregorian calendar (Meeus/Jones/Butcher).
    static func easter(_ year: Int) -> CivilDate {
        let a = year % 19, b = year / 100, c = year % 100
        let h = (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
        let l = (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let n = h + l - 7 * m + 114
        return CivilDate(year, n / 31, n % 31 + 1)
    }
}
