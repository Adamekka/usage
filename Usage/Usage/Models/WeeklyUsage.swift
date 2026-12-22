//
//  WeeklyUsage.swift
//
//  Copyright © 2026 Rivia Corp s.r.o.
//

import Foundation

struct WeeklyUsage {
    static let duration: TimeInterval = 7 * 24 * 60 * 60

    /// The provider's own reset. Use `window(resetOverride:at:)` for display and pacing, since the user can override
    /// it.
    let providerResetAt: Date
    let usedPercent: Double

    var remainingPercent: Double {
        max(0, 100 - self.usedPercent)
    }

    private var startAt: Date {
        self.providerResetAt.addingTimeInterval(-Self.duration)
    }

    /// The week from its start to its reset. An override moves only the end, so the full limit is paced over the
    /// shorter week.
    func window(resetOverride: WeeklyResetOverride?, at date: Date) -> DateInterval {
        guard let resetOverride, self.isActive(resetOverride, at: date) else {
            return DateInterval(start: self.startAt, end: self.providerResetAt)
        }

        return DateInterval(start: self.startAt, end: min(resetOverride.resetAt, self.providerResetAt))
    }

    /// An override ends when the provider starts a new week, or when its own time passes without one.
    func isActive(_ resetOverride: WeeklyResetOverride, at date: Date) -> Bool {
        // Providers report slightly different reset times for the same week, so the week matches within an hour. A new
        // week moves the reset by more, unless the previous week lasted under an hour.
        abs(resetOverride.providerResetAt.timeIntervalSince(self.providerResetAt)) < 60 * 60
            && resetOverride.resetAt > max(date, self.startAt)
    }

    func currentDay(at date: Date) -> Int {
        let elapsed: TimeInterval = date.timeIntervalSince(self.startAt)
        return min(7, max(1, Int(elapsed / (24 * 60 * 60)) + 1))
    }
}
