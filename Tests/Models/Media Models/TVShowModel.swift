//
//  TVShowModel.swift
//  StingrayTVOSTests
//
//  Created by Ben Roberts on 11/16/26.
//
//  Time for some complexity!

import Foundation
import Testing
@testable import Stingray

/// Tests for decoding `TVShowModel` (main actor isolated for decoding)
@Suite("TV Show Model Init")
@MainActor
public struct TVShowModelTests {
    /// Test that every field lands on the right property
    @Test
    public func decodesAllFields() throws {
        let show = try decode(TVShowModel.self, from: """
        {
            "Id": "show1",
            "ParentId": "library1",
            "Name": "Cosmos Laundromat",
            "SortName": "cosmos laundromat",
            "Taglines": ["First tagline", "Second tagline"],
            "Overview": "A sheep on an island",
            "Genres": ["Animation", "Drama"],
            "OfficialRating": "TV-14",
            "PremiereDate": "2001-01-01T00:00:00.0000000Z",
            "RunTimeTicks": 6000000000,
            "People": [{"Name": "Mathieu", "Role": "Director"}],
            "ImageTags": {"Primary": "p", "Logo": "l", "Thumb": "t"},
            "ImageBlurHashes": {"Primary": {"p": "hashP"}}
        }
        """)

        #expect(show.id == "show1")
        #expect(show.parentID == "library1")
        #expect(show.title == "Cosmos Laundromat")
        #expect(show.sortTitle == "cosmos laundromat")
        #expect(show.tagline == "First tagline")
        #expect(show.description == "A sheep on an island")
        #expect(show.genres == ["Animation", "Drama"])
        #expect(show.maturity == "TV-14")
        #expect(show.releaseDate == Date(timeIntervalSinceReferenceDate: 0))
        #expect(show.duration == .seconds(600))
        #expect(show.people.map(\.name) == ["Mathieu"])
        #expect(show.imageTags?.primary == "p")
        #expect(show.imageBlurHashes?.primary == "hashP")
        guard case .unloaded = show.seasons, case .unloaded = show.specialFeatures
                else {
            Issue.record("Expected seasons and special features to start as .unloaded")
            return
        }
    }

    /// Test that an episode (ex. from up next) is represented by the show it belongs to
    @Test
    public func prefersSeriesIdentity() throws {
        let show = try decode(TVShowModel.self, from: """
        {"Id": "episode1", "Name": "Pilot", "SeriesId": "show1", "SeriesName": "Cosmos Laundromat"}
        """)

        #expect(show.id == "show1")
        #expect(show.title == "Cosmos Laundromat")
        #expect(show.sortTitle == "Cosmos Laundromat")
    }

    /// Test that an empty object still decodes, using a placeholder for every field
    @Test
    public func missingFieldsFallBack() throws {
        let show = try decode(TVShowModel.self, from: "{}")

        #expect(!show.id.isEmpty)
        #expect(!show.parentID.isEmpty)
        #expect(show.title == "Unknown TV Show")
        #expect(show.sortTitle == "Unknown TV Show")
        #expect(show.tagline == nil)
        #expect(show.description.isEmpty)
        #expect(show.genres.isEmpty)
        #expect(show.maturity == nil)
        #expect(show.releaseDate == nil)
        #expect(show.duration == nil)
        #expect(show.people.isEmpty)
        #expect(show.imageTags?.primary == nil)
        #expect(show.imageBlurHashes == nil)
    }

    /// Test that values of the wrong shape are treated as missing, rather than failing the whole show
    @Test
    public func invalidValuesFallBack() throws {
        let show = try decode(TVShowModel.self, from: """
        {"Name": 5, "Genres": "Drama", "PremiereDate": "Yesterday", "RunTimeTicks": 0}
        """)

        #expect(show.title == "Unknown TV Show")
        #expect(show.genres.isEmpty)
        #expect(show.releaseDate == nil)
        #expect(show.duration == nil)
    }

    /// Test that JSON that isn't an object is rejected
    @Test
    public func nonObjectThrows() {
        let error = #expect(throws: JSONError.self) { try decode(TVShowModel.self, from: "[]") }
        guard case .missingContainer(let key, let object)? = error
                else {
            Issue.record("Expected .missingContainer, got \(String(describing: error))")
            return
        }
        #expect(key == "Base Container")
        #expect(object == "TV Show Model")
    }
}

/// Tests for decoding `TVSeason` (main actor isolated for decoding)
@Suite("TV Season Decoding")
@MainActor
public struct TVSeasonTests {
    /// Build the JSON for a minimal episode
    /// - Parameters:
    ///   - id: Episode ID
    ///   - season: Name of the season the episode belongs to
    ///   - seasonID: ID of the season the episode belongs to
    /// - Returns: JSON for a single episode
    private func episode(_ id: String, season: String, seasonID: String) -> String {
        """
        {"Id": "\(id)", "Name": "Episode \(id)", "SeasonName": "\(season)", "SeasonId": "\(seasonID)", "UserData": {}}
        """
    }

    /// Build the JSON for an episode in "Season 1" that has one media source
    /// - Parameter id: Episode ID
    /// - Returns: JSON for a single playable episode
    private func playableEpisode(_ id: String) -> String {
        """
        {"Id": "\(id)", "Name": "Episode \(id)", "SeasonName": "Season 1", "SeasonId": "s1", \
        "MediaSources": [{"Id": "source\(id)", "Name": "1080p"}], "UserData": {}}
        """
    }

    /// Decode seasons from a list of episodes
    /// - Parameter episodes: JSON for each episode, in order
    /// - Returns: Decoded seasons
    private func seasons(_ episodes: String...) throws -> [TVSeason] {
        try TVSeason.decodeSeasons(from: decoder(#"{"Items": [\#(episodes.joined(separator: ", "))]}"#))
    }

    /// Test that episodes are grouped into their seasons, in order
    @Test
    public func groupsEpisodesBySeason() throws {
        let seasons = try self.seasons(
            self.episode("1", season: "Season 1", seasonID: "s1"),
            self.episode("2", season: "Season 1", seasonID: "s1"),
            self.episode("3", season: "Season 2", seasonID: "s2")
        )

        #expect(seasons.map(\.title) == ["Season 1", "Season 2"])
        #expect(seasons.map { $0.episodes.map(\.id) } == [["1", "2"], ["3"]])
    }

    /// Test that specials are gathered into one season, and the season they interrupt is continued afterwards
    @Test
    public func specialsSplitSeasons() throws {
        let seasons = try self.seasons(
            self.episode("1", season: "Season 1", seasonID: "s1"),
            self.episode("sp1", season: "Specials", seasonID: "specials"),
            self.episode("sp2", season: "Specials", seasonID: "specials"),
            self.episode("2", season: "Season 1", seasonID: "s1")
        )

        #expect(seasons.map(\.title) == ["Season 1", "Special", "Season 1 Cont."])
        #expect(seasons.map { $0.episodes.map(\.id) } == [["1"], ["sp1", "sp2"], ["2"]])
    }

    /// Test that every episode field lands on the right property
    @Test
    public func decodesEpisodeFields() throws {
        let seasons = try self.seasons("""
        {
            "Id": "episode1",
            "Name": "Pilot",
            "IndexNumber": 4,
            "Overview": "It begins",
            "SeasonName": "Season 1",
            "SeasonId": "s1",
            "People": [{"Name": "Franck", "Role": "Sheep"}],
            "ImageBlurHashes": {"Primary": {"p": "hashP"}},
            "MediaSources": [{"Id": "source1", "Name": "1080p"}, {"Id": "source2", "Name": "4K"}],
            "UserData": {"LastPlayedDate": "2001-01-01T00:00:00.0000000Z", "PlaybackPositionTicks": 600000000}
        }
        """)
        let episode = try #require(seasons.first?.episodes.first)

        #expect(episode.id == "episode1")
        #expect(episode.title == "Pilot")
        #expect(episode.episodeNumber == 4)
        #expect(episode.overview == "It begins")
        #expect(episode.people.map(\.name) == ["Franck"])
        #expect(episode.imageBlurHashes?.primary == "hashP")
        #expect(episode.lastPlayed == Date(timeIntervalSinceReferenceDate: 0))
        #expect(episode.mediaSources.map(\.startPoint) == [60, 60])
    }

    /// Test that optional episode fields fall back, with the episode number taken from the episode's position
    @Test
    public func episodeFieldsFallBack() throws {
        let seasons = try self.seasons(
            self.episode("1", season: "Season 1", seasonID: "s1"),
            #"{"Id": "2", "Name": "Episode 2", "SeriesId": "show1", "UserData": {}}"#
        )
        let episode = try #require(seasons.last?.episodes.first)

        #expect(seasons.last?.title == "Unknown Season")
        #expect(episode.episodeNumber == 2)
        #expect(episode.overview == nil)
        #expect(episode.lastPlayed == nil)
        #expect(episode.people.isEmpty)
        #expect(episode.mediaSources.isEmpty)
        #expect(episode.imageBlurHashes == nil)
    }

    /// Test that an episode with an explicitly empty media source list decodes with no sources
    @Test
    public func emptyMediaSourcesDecode() throws {
        let seasons = try self.seasons(
            #"{"Id": "1", "Name": "Unaired", "SeasonName": "Season 1", "SeasonId": "s1", "MediaSources": [], "UserData": {}}"#
        )
        let episode = try #require(seasons.first?.episodes.first)

        #expect(episode.mediaSources.isEmpty)
    }

    /// Test that an episode with no media sources stays in its season, between episodes that can be played
    @Test
    public func sourcelessEpisodeStaysInSeason() throws {
        let seasons = try self.seasons(
            self.playableEpisode("1"),
            self.episode("2", season: "Season 1", seasonID: "s1"),
            self.playableEpisode("3")
        )

        #expect(seasons.map(\.title) == ["Season 1"])
        #expect(seasons.first?.episodes.map(\.id) == ["1", "2", "3"])
        #expect(seasons.first?.episodes.map { $0.mediaSources.count } == [1, 0, 1])
    }

    /// Test that saved playback progress doesn't break an episode that has no media sources to apply it to
    @Test
    public func playbackPositionWithoutSources() throws {
        let seasons = try self.seasons(
            #"{"Id": "1", "Name": "Unaired", "SeasonName": "Season 1", "SeasonId": "s1", "# +
            #""UserData": {"PlaybackPositionTicks": 600000000}}"#
        )
        let episode = try #require(seasons.first?.episodes.first)

        #expect(episode.mediaSources.isEmpty)
    }

    /// Test that a season made only of episodes with no media sources still decodes
    @Test
    public func seasonOfOnlySourcelessEpisodes() throws {
        let seasons = try self.seasons(
            self.episode("1", season: "Season 2", seasonID: "s2"),
            self.episode("2", season: "Season 2", seasonID: "s2")
        )

        #expect(seasons.map(\.title) == ["Season 2"])
        #expect(seasons.first?.episodes.count == 2)
        #expect(seasons.first?.episodes.allSatisfy { $0.mediaSources.isEmpty } == true)
    }

    /// Test that loading seasons whose episodes have no media sources still merges those episodes' people into the show
    @Test
    public func loadSeasonsWithSourcelessEpisodes() throws {
        let show = try decode(TVShowModel.self, from: "{}")
        let seasons = try self.seasons(
            #"{"Id": "1", "Name": "Unaired", "SeasonName": "Season 1", "SeasonId": "s1", "# +
            #""People": [{"Name": "Franck", "Role": "Sheep"}], "UserData": {}}"#
        )

        show.loadSeasons(.complete(seasons))

        guard case .complete(let loaded) = show.seasons else {
            Issue.record("Expected seasons to be .complete")
            return
        }
        #expect(loaded.count == 1)
        #expect(show.people.map(\.name) == ["Franck"])
    }

    /// Test that a missing required episode key reports which key was missing
    /// - Parameter key: Required JSON key to remove
    @Test(arguments: ["Id", "Name", "UserData"])
    public func missingRequiredKey(key: String) {
        var fields = ["\"Id\": \"1\"", "\"Name\": \"Pilot\"", "\"SeasonId\": \"s1\"", "\"UserData\": {}"]
        fields.removeAll { $0.hasPrefix("\"\(key)\"") }

        let error = #expect(throws: JSONError.self) { try self.seasons("{\(fields.joined(separator: ", "))}") }
        guard case .missingKey(let missing, let object)? = error
                else {
            Issue.record("Expected .missingKey when \(key) is absent, got \(String(describing: error))")
            return
        }
        #expect(missing == key)
        #expect(object == "TVSeason.decodeSeasons")
    }
}

/// Tests for `[any TVSeasonProtocol].nextUp()` (main actor isolated for decoding)
@Suite("Next Up Episode")
@MainActor
public struct NextUpTests {
    /// A string time stamp for really long ago
    private let longAgo = "2001-01-01T00:00:00.0000000Z"
    /// A string time stamp for less long ago
    private let recently = "2026-01-01T00:00:00.0000000Z"

    /// Build the JSON for an episode
    /// - Parameters:
    ///   - id: Episode ID
    ///   - season: ID of the season the episode belongs to
    ///   - playable: Whether the episode has a media source. `false` models a missing or unaired episode
    ///   - lastPlayed: When the episode was last played. `nil` if never
    ///   - position: Seconds into the episode playback stopped at. `nil` if there's no saved position
    ///   - duration: Length of the episode's media source in seconds
    /// - Returns: JSON for a single episode
    private func episode(
        _ id: String,
        season: String = "s1",
        playable: Bool = true,
        lastPlayed: String? = nil,
        position: Int? = nil,
        duration: Int = 1000
    ) -> String {
        let sources = playable ? #"[{"Id": "source\#(id)", "Name": "1080p", "RunTimeTicks": \#(duration * 10_000_000)}]"# : "[]"
        var userData: [String] = []
        if let lastPlayed { userData.append(#""LastPlayedDate": "\#(lastPlayed)""#) }
        if let position { userData.append(#""PlaybackPositionTicks": \#(position * 10_000_000)"#) }
        return #"""
        {"Id": "\#(id)", "Name": "Episode \#(id)", "SeasonName": "Season \#(season)", "SeasonId": "\#(season)", \#
        "MediaSources": \#(sources), "UserData": {\#(userData.joined(separator: ", "))}}
        """#
    }

    /// Decode seasons from a list of episodes, then ask which episode is next up
    /// - Parameter episodes: JSON for each episode, in order
    /// - Returns: ID of the next up episode, nil if there isn't one
    private func nextUpID(_ episodes: String...) throws -> String? {
        let seasons: [any TVSeasonProtocol] = try TVSeason.decodeSeasons(
            from: decoder(#"{"Items": [\#(episodes.joined(separator: ", "))]}"#)
        )
        return seasons.nextUp()?.id
    }

    /// Test that there's nothing to suggest without any episodes
    @Test
    public func noSeasons() {
        let seasons: [any TVSeasonProtocol] = []
        #expect(seasons.nextUp() == nil)
    }

    /// Test that there's nothing to suggest when no episode can be played
    @Test
    public func onlySourcelessEpisodes() throws {
        let next = try nextUpID(self.episode("1", playable: false), self.episode("2", playable: false))
        #expect(next == nil)
    }

    /// Test that an untouched show starts at the first episode
    @Test
    public func firstEpisodeWhenNothingPlayed() throws {
        let next = try nextUpID(self.episode("1"), self.episode("2"))
        #expect(next == "1")
    }

    /// Test that an unplayable first episode is skipped when suggesting where to start
    @Test
    public func skipsSourcelessFirstEpisode() throws {
        let next = try nextUpID(self.episode("1", playable: false), self.episode("2"), self.episode("3"))
        #expect(next == "2")
    }

    /// Test that finishing an episode suggests the next one
    @Test
    public func advancesAfterFinishedEpisode() throws {
        let next = try nextUpID(
            self.episode("1", lastPlayed: longAgo, position: 0),
            self.episode("2"),
            self.episode("3")
        )
        #expect(next == "2")
    }

    /// Test that the episode after a finished one is skipped if it has no media source
    @Test
    public func advancePassesSourcelessEpisode() throws {
        let next = try nextUpID(
            self.episode("1", lastPlayed: longAgo, position: 0),
            self.episode("2", playable: false),
            self.episode("3")
        )
        #expect(next == "3")
    }

    /// Test that an episode left partway through is suggested again
    @Test
    public func resumesUnfinishedEpisode() throws {
        let next = try nextUpID(
            self.episode("1", lastPlayed: longAgo, position: 0),
            self.episode("2", lastPlayed: recently, position: 100),
            self.episode("3")
        )
        #expect(next == "2")
    }

    /// Test that an episode watched nearly to the end counts as finished
    @Test
    public func advancesAfterNearlyFinishedEpisode() throws {
        let next = try nextUpID(
            self.episode("1", lastPlayed: recently, position: 950),
            self.episode("2")
        )
        #expect(next == "2")
    }

    /// Test that the most recently played episode decides what's next, not the furthest one in the show
    @Test
    public func usesMostRecentlyPlayed() throws {
        let next = try nextUpID(
            self.episode("1", lastPlayed: recently, position: 0),
            self.episode("2", lastPlayed: longAgo, position: 0),
            self.episode("3")
        )
        #expect(next == "2")
    }

    /// Test that finishing the last episode starts the show over
    @Test
    public func wrapsToFirstAfterLastEpisode() throws {
        let next = try nextUpID(
            self.episode("1", lastPlayed: longAgo, position: 0),
            self.episode("2", lastPlayed: recently, position: 0)
        )
        #expect(next == "1")
    }

    /// Test that an episode with no media source never counts as the most recently played
    @Test
    public func ignoresSourcelessEpisodeHistory() throws {
        let next = try nextUpID(
            self.episode("1", lastPlayed: longAgo, position: 0),
            self.episode("2", playable: false, lastPlayed: recently, position: 0),
            self.episode("3")
        )
        #expect(next == "3")
    }

    /// Test that episodes are considered across season boundaries
    @Test
    public func advancesIntoNextSeason() throws {
        let next = try nextUpID(
            self.episode("1", season: "s1", lastPlayed: longAgo, position: 0),
            self.episode("2", season: "s2")
        )
        #expect(next == "2")
    }
}
