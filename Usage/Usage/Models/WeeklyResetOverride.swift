//
//  WeeklyResetOverride.swift
//
//  Copyright © 2026 Rivia Corp s.r.o.
//

import Foundation

// MARK: - WeeklyResetOverride

/// The user's own reset time for one provider's current week.
struct WeeklyResetOverride: Equatable {
    static let claudeStorageKey: String = "claudeWeeklyResetOverride"
    static let codexStorageKey: String = "codexWeeklyResetOverride"

    /// The provider's reset when the override was set, which identifies the week it belongs to.
    let providerResetAt: Date
    let resetAt: Date
}

// MARK: RawRepresentable

/// `AppStorage` stores custom values through their raw value.
extension WeeklyResetOverride: RawRepresentable {
    var rawValue: String {
        "\(self.providerResetAt.timeIntervalSinceReferenceDate) \(self.resetAt.timeIntervalSinceReferenceDate)"
    }

    init?(rawValue: String) {
        let dates: [Date] = rawValue.split(separator: " ").compactMap {
            TimeInterval($0).map(Date.init(timeIntervalSinceReferenceDate:))
        }

        guard dates.count == 2 else {
            return nil
        }

        self.init(providerResetAt: dates[0], resetAt: dates[1])
    }
}
