//
//  ClaudeClient.swift
//
//  Copyright © 2026 Rivia Corp s.r.o.
//

import Foundation

struct ClaudeClient {
    func fetchSnapshot() async throws -> ClaudeSnapshot {
        let data: Data = try await Self.readCredentialsItem()
        let credentials: ClaudeCredentials

        do {
            let decoder: JSONDecoder = .init()
            decoder.dateDecodingStrategy = .millisecondsSince1970
            credentials = try decoder.decode(ClaudeCredentials.self, from: data)
        } catch {
            throw ClaudeError.invalidClaudeLogin
        }

        guard !credentials.claudeAiOauth.accessToken.isEmpty else {
            throw ClaudeError.invalidClaudeLogin
        }

        // Claude Code owns token refresh; an expired token needs Claude Code to run again.
        guard credentials.claudeAiOauth.expiresAt > .now else {
            throw ClaudeError.needsClaudeLogin
        }

        var request: URLRequest = .init(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        request.setValue("Bearer \(credentials.claudeAiOauth.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("Usage/macOS", forHTTPHeaderField: "User-Agent")

        let result: (Data, URLResponse) = try await URLSession.shared.data(for: request)

        guard let response = result.1 as? HTTPURLResponse else {
            throw ClaudeError.invalidResponse
        }

        try Self.validate(statusCode: response.statusCode)

        return try Self.snapshot(from: result.0)
    }

    /// Reads the item through `/usr/bin/security` rather than `SecItemCopyMatching`, because Claude Code writes it with
    /// `security add-generic-password -U` on every token refresh, which drops this app from the item's access list and
    /// brings back the Keychain password prompt. The `security` tool created the item, so it stays trusted.
    /// It runs on the concurrent executor because waiting for the process blocks the thread.
    @concurrent
    private nonisolated static func readCredentialsItem() async throws -> Data {
        let process: Process = .init()
        process.executableURL = URL(filePath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", "Claude Code-credentials", "-w"]
        let output: Pipe = .init()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            throw ClaudeError.invalidClaudeLogin
        }

        // Drain the pipe before waiting so a large item cannot fill the pipe buffer and stall the process.
        let data: Data? = try? output.fileHandleForReading.readToEnd()
        process.waitUntilExit()

        // `security` exits with errSecItemNotFound's low byte (44) when the item does not exist.
        if process.terminationStatus == 44 {
            throw ClaudeError.missingClaudeLogin
        }

        guard process.terminationStatus == 0, let data else {
            throw ClaudeError.invalidClaudeLogin
        }

        return data
    }

    private static func validate(statusCode: Int) throws {
        if statusCode == 401 || statusCode == 403 {
            throw ClaudeError.needsClaudeLogin
        }

        if statusCode == 429 {
            throw ClaudeError.rateLimited
        }

        guard (200 ..< 300).contains(statusCode) else {
            throw ClaudeError.requestFailed(statusCode)
        }
    }

    private static func snapshot(from data: Data) throws -> ClaudeSnapshot {
        let decoder: JSONDecoder = .init()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container: any SingleValueDecodingContainer = try decoder.singleValueContainer()
            let string: String = try container.decode(String.self)

            do {
                // Claude sends microsecond timestamps, which the built-in ISO 8601 strategy rejects.
                return try Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))
            } catch {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(string)")
            }
        }

        let usage: ClaudeUsageResponse

        do {
            usage = try decoder.decode(ClaudeUsageResponse.self, from: data)
        } catch {
            throw ClaudeError.invalidResponse
        }

        guard let sevenDay = usage.sevenDay, let weeklyResetAt = sevenDay.resetsAt else {
            throw ClaudeError.weeklyLimitUnavailable
        }

        // Matches how Claude Code identifies the Fable row, whose display name may carry a version suffix.
        let fableLimit: ClaudeUsageLimit? = usage.limits?.first { limit in
            limit.kind == "weekly_scoped"
                && limit.scope?.model?.displayName.range(
                    of: #"^fable\b"#,
                    options: [.regularExpression, .caseInsensitive],
                ) != nil
        }

        return ClaudeSnapshot(
            fableWeeklyUsage: fableLimit.flatMap { limit in
                limit.resetsAt.map { WeeklyUsage(providerResetAt: $0, usedPercent: limit.percent) }
            },
            fiveHourUsage: usage.fiveHour.flatMap { window in
                window.resetsAt.map { FiveHourUsage(resetAt: $0, usedPercent: window.utilization) }
            },
            weeklyUsage: WeeklyUsage(providerResetAt: weeklyResetAt, usedPercent: sevenDay.utilization),
        )
    }

    #if DEBUG
        static func validateForTesting(statusCode: Int) throws {
            try self.validate(statusCode: statusCode)
        }

        static func snapshotForTesting(from data: Data) throws -> ClaudeSnapshot {
            try self.snapshot(from: data)
        }
    #endif
}
