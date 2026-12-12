//
//  Date-Math.swift
//  Unwrap
//
//  Created by Paul Hudson on 09/08/2018.
//  Copyright © 2019 Hacking with Swift.
//

import Foundation

extension Date {
    /// Returns true if two dates belong to the same day. Useful for deciding whether the user has taken today's daily challenge or not.
    func isSameDay(as other: Date, calendar: Calendar = .current) -> Bool {
        calendar.isDate(self, inSameDayAs: other)
    }

    /// Calculates the number of days between two dates. Useful for figuring out whether the user's current streak is still active.
    func days(between otherDate: Date, calendar: Calendar = .current) -> Int {
        // Midnight can be skipped when daylight saving time begins. Compare the
        // calendar dates at the same local time instead of using their first hours.
        guard let start = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: self),
              let end = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: otherDate) else { return 0 }
        return abs(calendar.dateComponents([.day], from: start, to: end).day ?? 0)
    }
}
