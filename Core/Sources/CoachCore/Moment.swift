import Foundation

/// A point in time together with the calendar to read it with.
public struct Moment: Sendable {
    public let date: Date
    let calendar: Calendar

    public init(_ date: Date, calendar: Calendar = .current) {
        self.date = date
        self.calendar = calendar
    }

    /// Minutes after midnight on the clock.
    var minuteOfDay: Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    var isBedtime: Bool {
        minuteOfDay >= Rules.bedtimeStart || minuteOfDay < Rules.bedtimeEnd
    }

    /// A number for the coach's day, one higher every day. A day starts at 6:30 AM.
    public var day: Int {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let midnight = gregorian.startOfDay(for: date)
        // Noon avoids trouble on days when the clocks change.
        let noon = gregorian.date(bySettingHour: 12, minute: 0, second: 0, of: midnight) ?? midnight
        let offset = Double(gregorian.timeZone.secondsFromGMT(for: noon))
        let calendarDay = Int(((noon.timeIntervalSince1970 + offset) / 86_400).rounded(.down))
        return minuteOfDay < Rules.bedtimeEnd ? calendarDay - 1 : calendarDay
    }

    /// The next time the clock shows this minute of the day.
    func next(minuteOfDay minute: Int) -> Date {
        let parts = DateComponents(hour: minute / 60, minute: minute % 60)
        return calendar.nextDate(after: date, matching: parts, matchingPolicy: .nextTime)
            ?? date.addingTimeInterval(86_400)
    }

    public var nextMorning: Date { next(minuteOfDay: Rules.bedtimeEnd) }
}
