import Foundation

extension OpeningHours {
    /// Nil when any part of the value is not understood. Half-understood hours would be a guess.
    init?(_ value: String) {
        var scanner = Scanner(text: Substring(value))
        var rules: [Rule] = []
        var combination = Combination.override
        scanner.skipSpaces()
        while !scanner.text.isEmpty {
            guard let rule = scanner.rule(combination) else { return nil }
            rules.append(rule)
            if scanner.take("||") {
                combination = .fallback
            } else if scanner.take(";") {
                combination = .override
                // A semicolon at the very end is harmless.
                if scanner.text.isEmpty { break }
                continue
            } else if scanner.take(",") {
                combination = .add
            } else {
                break
            }
            if scanner.text.isEmpty { return nil }
        }
        guard scanner.text.isEmpty, !rules.isEmpty else { return nil }
        self.rules = rules
    }

    private struct Scanner {
        var text: Substring

        static let weekdays = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
        static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

        mutating func skipSpaces() {
            text = text.drop { $0 == " " }
        }

        mutating func take(_ token: String) -> Bool {
            guard text.hasPrefix(token) else { return false }
            text = text.dropFirst(token.count)
            skipSpaces()
            return true
        }

        /// Takes a word from the list and returns its position.
        mutating func word(_ words: [String]) -> Int? {
            guard let index = words.firstIndex(where: { text.hasPrefix($0) }) else { return nil }
            text = text.dropFirst(words[index].count)
            skipSpaces()
            return index
        }

        mutating func number(_ range: ClosedRange<Int>) -> Int? {
            let digits = text.prefix { $0.isASCII && $0.isNumber }
            guard (1...2).contains(digits.count), let number = Int(digits), range.contains(number) else { return nil }
            text = text.dropFirst(digits.count)
            return number
        }

        /// Takes a comma only if `next` can read what follows; otherwise the comma separates two rules.
        mutating func afterComma<T>(_ next: (inout Scanner) -> T?) -> T? {
            var ahead = self
            guard ahead.take(","), let value = next(&ahead) else { return nil }
            self = ahead
            return value
        }

        mutating func rule(_ combination: Combination) -> Rule? {
            var rule = Rule(combination: combination)
            if take("24/7") {
                rule.always = true
                rule.spans = [Span(from: 0, to: 1440, state: .open)]
                return rule
            }

            guard readMonths(into: &rule), readWeeks(into: &rule), readDays(into: &rule) else { return nil }

            if take("off") || take("closed") {
                rule.spans = [Span(from: 0, to: 1440, state: .closed)]
                return rule
            }
            guard let first = timeSpan() else { return nil }
            rule.spans = [first]
            while let next = afterComma({ $0.timeSpan() }) { rule.spans.append(next) }

            // A comment is a condition the app can't check, so the hours it follows are not certain.
            if take("\"") {
                guard let end = text.firstIndex(of: "\"") else { return nil }
                text = text[text.index(after: end)...]
                skipSpaces()
                for index in rule.spans.indices { rule.spans[index].state = .unknown }
            }
            return rule
        }

        /// "Jul", "Aug-Jun" or "Jun 21,Dec 24". Returns false if a month is followed by something unknown.
        mutating func readMonths(into rule: inout Rule) -> Bool {
            guard var month = word(Self.months) else { return true }
            while true {
                if take("-") {
                    guard let last = word(Self.months) else { return false }
                    for step in 0...((last - month + 12) % 12) { rule.months.insert((month + step) % 12 + 1) }
                } else if let day = dayOfMonth() {
                    rule.dates.insert(MonthDay(month: month + 1, day: day))
                    if text.hasPrefix("-") { return false }
                } else {
                    rule.months.insert(month + 1)
                }
                guard let next = afterComma({ $0.word(Self.months) }) else { return true }
                month = next
            }
        }

        /// A number that isn't the start of a time such as "09:00".
        mutating func dayOfMonth() -> Int? {
            var ahead = self
            guard let day = ahead.number(1...31), !ahead.text.hasPrefix(":") else { return nil }
            ahead.skipSpaces()
            self = ahead
            return day
        }

        /// "week 01-53/2", or a list of weeks.
        mutating func readWeeks(into rule: inout Rule) -> Bool {
            guard take("week") else { return true }
            guard let first = weekRange() else { return false }
            rule.weeks = first
            while let next = afterComma({ $0.weekRange() }) { rule.weeks.formUnion(next) }
            return true
        }

        mutating func weekRange() -> Set<Int>? {
            guard let first = number(1...53) else { return nil }
            var last = first, step = 1
            if take("-") {
                guard let end = number(first...53) else { return nil }
                last = end
                if take("/") {
                    guard let interval = number(1...53) else { return nil }
                    step = interval
                }
            }
            guard !text.hasPrefix(":") else { return nil }
            skipSpaces()
            return Set(stride(from: first, through: last, by: step))
        }

        /// "Mo-Fr", "Su,PH" or nothing, which means every day.
        mutating func readDays(into rule: inout Rule) -> Bool {
            guard readDayRange(into: &rule) else { return true }
            while true {
                var ahead = self
                guard ahead.take(","), ahead.readDayRange(into: &rule) else { return true }
                self = ahead
            }
        }

        mutating func readDayRange(into rule: inout Rule) -> Bool {
            if take("PH") {
                rule.publicHolidays = true
                return true
            }
            var ahead = self
            guard let first = ahead.word(Self.weekdays) else { return false }
            var last = first
            if ahead.take("-") {
                guard let end = ahead.word(Self.weekdays) else { return false }
                last = end
            }
            for step in 0...((last - first + 7) % 7) { rule.weekdays.insert((first + step) % 7) }
            self = ahead
            return true
        }

        mutating func timeSpan() -> Span? {
            guard let from = time(), take("-"), let to = time(), from < 1440, from != to else { return nil }
            // An earlier closing time means the next day.
            return Span(from: from, to: to < from ? to + 1440 : to, state: .open)
        }

        mutating func time() -> Int? {
            guard let hour = number(0...24), text.first == ":" else { return nil }
            text = text.dropFirst()
            guard text.prefix(while: \.isNumber).count == 2, let minute = number(0...59) else { return nil }
            let total = hour * 60 + minute
            skipSpaces()
            return total <= 1440 ? total : nil
        }
    }
}
