import Foundation

/// What the app can honestly say about a pharmacy's hours right now.
public struct HoursInfo: Equatable, Sendable {
    /// `unknown` whenever the data can't support a claim. Never guess `closed`.
    public enum Status: Sendable { case open, closed, unknown }

    public struct Times: Hashable, Sendable {
        public let from: String
        public let to: String

        public init(from: String, to: String) {
            self.from = from
            self.to = to
        }
    }

    public let status: Status
    /// Today's usual hours, empty when closed all day, nil when not known.
    public let today: [Times]?
    /// Today is a holiday or eve that the pharmacy's hours say nothing about.
    public let holidayUncertain: Bool

    public static let unknown = HoursInfo(status: .unknown, today: nil, holidayUncertain: false)

    public init(status: Status, today: [Times]?, holidayUncertain: Bool) {
        self.status = status
        self.today = today
        self.holidayUncertain = holidayUncertain
    }

    public init(value: String?, at instant: Date) {
        guard let value, let hours = OpeningHours(value) else {
            self = .unknown
            return
        }
        let now = HelsinkiTime(instant)
        let day = hours.day(now.date)
        let current = day.spans.first { $0.from <= now.minute && now.minute < $0.to }?.state ?? .closed
        let time = { (minute: Int) in
            (minute / 60 < 10 ? "0" : "") + "\(minute / 60):" + (minute % 60 < 10 ? "0" : "") + "\(minute % 60)"
        }
        status = if !day.isCovered { .unknown } else {
            switch current {
            case .open: .open
            case .closed: .closed
            case .unknown: .unknown
            }
        }
        today = day.spans.contains { $0.state == .unknown }
            ? nil
            : day.spans.map { Times(from: time($0.from), to: time($0.to)) }
        holidayUncertain = !day.isCovered
    }
}
