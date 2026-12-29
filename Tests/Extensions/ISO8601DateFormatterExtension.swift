//
//  ISO8601DateFormatterExtension.swift
//  StingrayTests
//
//  Created by Ben Roberts on 12/15/26.
//

import Foundation
@testable import Stingray
import Testing

/// Tests for the shared Jellyfin ISO-8601 formatter
@Suite("ISO8601DateFormatter.jellyfin")
public struct ISO8601DateFormatterJellyfinTests {
    /// Dates with fractional seconds and a UTC designator parse correctly
    @Test
    public func parsesFractionalSecondsUTC() throws {
        let date = try #require(ISO8601DateFormatter.jellyfin.date(from: "2024-01-15T10:30:00.500Z"))
        // 2024-01-15T10:30:00Z
        #expect(date.timeIntervalSince1970 == 1_705_314_600.5)
    }

    /// Jellyfin emits 7 fractional digits, which must still parse
    @Test
    public func parsesJellyfinSevenDigitFraction() throws {
        let date = try #require(ISO8601DateFormatter.jellyfin.date(from: "2024-01-15T10:30:00.0000000Z"))
        #expect(date.timeIntervalSince1970 == 1_705_314_600)
    }

    /// Time zone offsets are applied
    @Test
    public func appliesTimeZoneOffset() throws {
        let utc = try #require(ISO8601DateFormatter.jellyfin.date(from: "2024-01-15T10:30:00.000Z"))
        let offset = try #require(ISO8601DateFormatter.jellyfin.date(from: "2024-01-15T12:30:00.000+02:00"))
        #expect(utc == offset)
    }

    /// Fractional seconds are required by the configured format options
    @Test
    public func rejectsMissingFractionalSeconds() {
        #expect(ISO8601DateFormatter.jellyfin.date(from: "2024-01-15T10:30:00Z") == nil)
    }

    /// Malformed strings return nil
    @Test(arguments: ["", "not a date", "2024-01-15", "2024-13-45T99:99:99.000Z"])
    public func rejectsInvalid(string: String) {
        #expect(ISO8601DateFormatter.jellyfin.date(from: string) == nil)
    }

    /// Formatting a date produces fractional seconds, and round-trips
    @Test
    public func roundTrips() throws {
        let original = Date(timeIntervalSince1970: 1_705_314_600.25)
        let string = ISO8601DateFormatter.jellyfin.string(from: original)
        #expect(string == "2024-01-15T10:30:00.250Z")
        let parsed = try #require(ISO8601DateFormatter.jellyfin.date(from: string))
        #expect(parsed == original)
    }

    /// The formatter is shared, so every access returns the same instance
    @Test
    public func isShared() {
        let first = ISO8601DateFormatter.jellyfin
        let second = ISO8601DateFormatter.jellyfin
        #expect(first === second)
    }

    /// The format options are what Jellyfin timestamps need
    @Test
    public func formatOptions() {
        #expect(ISO8601DateFormatter.jellyfin.formatOptions == [.withInternetDateTime, .withFractionalSeconds])
    }
}
