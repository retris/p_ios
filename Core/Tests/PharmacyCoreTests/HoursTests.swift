import Foundation
import Testing
@testable import PharmacyCore

// Ported from the web app's hours.test.ts. `make test` also runs this in Los Angeles and Tokyo time.
private let weekdays = "Mo-Fr 09:00-17:00; Sa 09:00-14:00"

private func hours(_ value: String?, _ instant: String) throws -> HoursInfo {
    HoursInfo(value: value, at: try Date(instant, strategy: .iso8601))
}

@Suite struct HoursTests {
    @Test func usesHelsinkiTimeNotDeviceTime() throws {
        // Monday 4 January 2027; Helsinki is UTC+2.
        #expect(try hours(weekdays, "2027-01-04T06:59:00Z").status == .closed)
        #expect(try hours(weekdays, "2027-01-04T07:00:00Z")
            == HoursInfo(status: .open, today: [.init(from: "09:00", to: "17:00")], holidayUncertain: false))
        #expect(try hours(weekdays, "2027-01-04T15:00:00Z").status == .closed)
    }

    @Test func followsDaylightSavingTime() throws {
        // Monday 29 March 2027, the day after clocks change; Helsinki is UTC+3.
        // Easter Monday, so use hours that cover holidays.
        #expect(try hours("Mo-Su,PH 09:00-17:00", "2027-03-29T06:00:00Z").status == .open)
        #expect(try hours("Mo-Su,PH 09:00-17:00", "2027-03-27T06:30:00Z").status == .closed)
    }

    @Test func handlesHoursThatPassMidnight() throws {
        let late = "Mo-Su,PH 08:00-02:00"
        #expect(try hours(late, "2027-01-04T23:30:00Z").status == .open)
        #expect(try hours(late, "2027-01-05T00:30:00Z").status == .closed)
    }

    @Test func reportsAnEmptyDayAsClosed() throws {
        #expect(try hours(weekdays, "2027-01-10T10:00:00Z")
            == HoursInfo(status: .closed, today: [], holidayUncertain: false))
    }

    @Test func makesNoClaimOnAHolidayTheDataIgnores() throws {
        let newYear = "2027-01-01T10:00:00Z"
        #expect(try hours(weekdays, newYear).status == .unknown)
        #expect(try hours(weekdays, newYear).holidayUncertain)
        #expect(try hours("Mo-Fr 09:00-17:00; PH off", newYear)
            == HoursInfo(status: .closed, today: [], holidayUncertain: false))
        #expect(try hours("Mo-Su,PH 09:00-17:00", newYear).status == .open)
    }

    @Test(arguments: ["2027-01-01T01:00:00Z", "2027-12-24T01:00:00Z"])
    func trusts247OnHolidaysAndEves(instant: String) throws {
        #expect(try hours("24/7", instant)
            == HoursInfo(status: .open, today: [.init(from: "00:00", to: "24:00")], holidayUncertain: false))
    }

    @Test func treatsChristmasEveAndMidsummerEveAsUncertain() throws {
        #expect(try hours("Mo-Su,PH 09:00-17:00", "2027-12-24T10:00:00Z").status == .unknown)
        #expect(try hours("Mo-Su,PH 09:00-17:00", "2027-06-25T10:00:00Z").status == .unknown)
        #expect(try hours("Mo-Su 09:00-17:00; Dec 24 09:00-12:00", "2027-12-24T11:00:00Z").status == .closed)
    }

    @Test(arguments: [nil, "", "ask at the counter (((", "Mo-Fr", "Mo-Fr 09:00", "Mo-Fr 09:00+", "Mo-Fr 9-17", "Su[1] 10:00-12:00",
                      "SH 09:00-15:00", "Mo-Fr 09:00-25:00", "Mo-Fr 09:00-17:00 maybe", "sunrise-sunset", "Mo-Fr 09:00-17:00,",
                      "Dec 24-26 off", "2027 Mo-Fr 09:00-17:00", #"Mo-Fr 09:00-17:00 "unfinished"#, "\"by appointment\""])
    func reportsWhatItCannotReadAsUnknownNeverClosed(value: String?) throws {
        #expect(try hours(value, "2027-01-04T10:00:00Z") == .unknown)
    }

    @Test func reportsConditionalHoursAsUnknown() throws {
        let value = #"Mo-Fr 09:00-17:00 "by appointment""#
        #expect(try hours(value, "2027-01-04T10:00:00Z") == .unknown)
    }

    // The web app says "open" in these cases, which the data doesn't support.

    @Test(arguments: [
        "Mo-Th 09:00-17:00; Fr 09:00-18:00; Sa 09:00-15:00; Su,PH off; Jun 21,Dec 24 09:00-12:00",
        "Mo-Fr 09:00-18:00; Jun-Aug 09:00-17:00",
        "Aug-Jun Mo-Fr 09:30-17:00; Jul Mo-Th 09:00-12:30",
    ])
    func midsummerEveNeedsItsOwnDate(value: String) throws {
        let info = try hours(value, "2027-06-25T10:00:00Z")
        #expect(info.status == .unknown && info.holidayUncertain)
    }

    @Test func holidayHoursForOtherWeeksDoNotCount() throws {
        let value = "week 01-53/2 Mo-Fr 09:00-19:00; week 02-52/2 Mo-Fr 09:00-21:00; week 02-52/2 Su,PH 11:00-15:00"
        // Epiphany is in week 1, Easter Monday in week 13, Ascension Day in week 18.
        #expect(try hours(value, "2027-01-06T10:00:00Z").status == .unknown)
        #expect(try hours(value, "2027-05-06T09:00:00Z").status == .open)
        #expect(try hours(value, "2027-05-06T13:00:00Z").status == .closed)
    }

    @Test(arguments: ["2027-01-10T10:00:00Z", "2027-01-17T10:00:00Z", "2027-01-18T10:00:00Z"])
    func aCommentOnItsOwnMakesEverythingUnknown(instant: String) throws {
        let value = #"Mo-Fr 09:00-19:00; Sa 09:00-17:00; Su 11:00-16:00 || "parittomina viikkoina""#
        #expect(try hours(value, instant) == .unknown)
    }
}

@Suite struct CalendarTests {
    @Test func computesWeeksAcrossNewYear() {
        #expect(CivilDate(2027, 1, 3).week == 53)
        #expect(CivilDate(2027, 1, 4).week == 1)
        #expect(CivilDate(2027, 12, 31).week == 52)
        #expect(CivilDate(2024, 12, 30).week == 1)
    }

    /// The same dates that opening_hours.js gives for Finland.
    @Test(arguments: [
        2027: [(1, 1), (1, 6), (3, 26), (3, 28), (3, 29), (5, 1), (5, 6), (5, 16), (6, 26), (11, 6), (12, 6), (12, 25), (12, 26)],
        2028: [(1, 1), (1, 6), (4, 14), (4, 16), (4, 17), (5, 1), (5, 25), (6, 4), (6, 24), (11, 4), (12, 6), (12, 25), (12, 26)],
    ])
    func knowsFinnishPublicHolidays(year: Int, expected: [(Int, Int)]) {
        let first = CivilDate(year, 1, 1)
        let holidays = (0..<366).map(first.adding).filter { $0.year == year && SpecialDay.isPublicHoliday($0) }
        #expect(holidays.map { "\($0.month)-\($0.day)" } == expected.map { "\($0.0)-\($0.1)" })
    }

    @Test func knowsTheEves() {
        for date in [CivilDate(2027, 12, 24), CivilDate(2027, 6, 25), CivilDate(2026, 6, 19), CivilDate(2028, 6, 23)] {
            #expect(SpecialDay(date) == .eve)
        }
        #expect(SpecialDay(CivilDate(2027, 6, 18)) == nil)
    }
}
