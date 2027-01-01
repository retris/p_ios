import Foundation

/// The part of the OpenStreetMap opening_hours syntax that Finnish pharmacies use.
/// Anything else fails to parse, and the app then says that the hours are not known.
struct OpeningHours: Sendable {
    enum State: Sendable { case open, closed, unknown }

    struct Span: Equatable, Sendable {
        /// Minutes from midnight. `to` is over 1440 when the span passes midnight.
        var from: Int
        var to: Int
        var state: State
    }

    /// How a rule combines with the ones before it.
    enum Combination: Sendable {
        /// After ";": replaces earlier hours for the days it matches.
        case override
        /// After ",": adds to them.
        case add
        /// After "||": fills in only what the earlier rules leave closed.
        case fallback
    }

    struct Rule: Sendable {
        var combination: Combination
        var always = false
        var months: Set<Int> = []
        var dates: Set<MonthDay> = []
        var weeks: Set<Int> = []
        /// 0 is Monday.
        var weekdays: Set<Int> = []
        var publicHolidays = false
        var spans: [Span] = []

        func matches(_ date: CivilDate) -> Bool {
            if !(months.isEmpty && dates.isEmpty),
               !months.contains(date.month), !dates.contains(MonthDay(month: date.month, day: date.day)) { return false }
            if !weeks.isEmpty, !weeks.contains(date.week) { return false }
            if weekdays.isEmpty, !publicHolidays { return true }
            return weekdays.contains(date.weekday) || (publicHolidays && SpecialDay.isPublicHoliday(date))
        }

        /// Whether the rule was written with this holiday or eve in mind. Assumes that it matches the date.
        func covers(_ date: CivilDate) -> Bool {
            always || dates.contains(MonthDay(month: date.month, day: date.day))
                || (publicHolidays && SpecialDay.isPublicHoliday(date))
        }
    }

    struct MonthDay: Hashable, Sendable {
        var month: Int
        var day: Int
    }

    let rules: [Rule]

    struct Day {
        /// Open and unknown times in order; the rest of the day is closed.
        var spans: [Span] = []
        /// False on a holiday or eve that the hours in force say nothing about.
        var isCovered = true
    }

    /// The hours that start on this date. They can run past midnight.
    private func starting(on date: CivilDate) -> Day {
        var spans: [Span] = []
        var covered = false
        for rule in rules where rule.matches(date) {
            switch rule.combination {
            case .override:
                spans = rule.spans.reduce(into: []) { Self.paint($1, over: &$0) }
                covered = rule.covers(date)
            case .add:
                for span in rule.spans { Self.paint(span, over: &spans) }
                covered = covered || rule.covers(date)
            case .fallback:
                let earlier = spans
                for span in rule.spans { Self.paint(span, over: &spans) }
                for span in earlier { Self.paint(span, over: &spans) }
            }
        }
        return Day(spans: spans, isCovered: covered || SpecialDay(date) == nil)
    }

    /// Everything that applies between midnight and midnight, including what began the evening before.
    func day(_ date: CivilDate) -> Day {
        var today = starting(on: date)
        let late = starting(on: date.adding(-1)).spans.filter { $0.to > 1440 }
        var spans: [Span] = []
        for span in late { Self.paint(Span(from: max(0, span.from - 1440), to: span.to - 1440, state: span.state), over: &spans) }
        for span in today.spans {
            Self.paint(Span(from: span.from, to: min(1440, span.to), state: span.state), over: &spans)
        }
        today.spans = Self.merged(spans.filter { $0.state != .closed })
        return today
    }

    /// Lays a span on top of the others, cutting away what it hides.
    private static func paint(_ new: Span, over spans: inout [Span]) {
        spans = spans.flatMap { old -> [Span] in
            if old.to <= new.from || old.from >= new.to { return [old] }
            var rest: [Span] = []
            if old.from < new.from { rest.append(Span(from: old.from, to: new.from, state: old.state)) }
            if old.to > new.to { rest.append(Span(from: new.to, to: old.to, state: old.state)) }
            return rest
        }
        spans.append(new)
        spans.sort { $0.from < $1.from }
    }

    private static func merged(_ spans: [Span]) -> [Span] {
        spans.reduce(into: []) { result, span in
            if let last = result.last, last.to == span.from, last.state == span.state {
                result[result.count - 1].to = span.to
            } else {
                result.append(span)
            }
        }
    }
}
