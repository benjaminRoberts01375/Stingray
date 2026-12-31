//
//  SeasonArrayExtension.swift
//  StingrayTests
//
//  Created by Ben Roberts on 12/15/26.
//

import Foundation
@testable import Stingray
import Testing

/// Tests for `[any TVSeasonProtocol].nextUp()`
@Suite("Season Array nextUp")
public struct SeasonArrayNextUpTests {
    /// Build a season out of episodes
    private func season(_ episodes: [any TVEpisodeProtocol]) -> any TVSeasonProtocol {
        MockSeason(episodes: episodes)
    }

    /// Build a list containing one season of the given episodes
    private func singleSeason(_ episodes: any TVEpisodeProtocol...) -> [any TVSeasonProtocol] {
        [season(episodes)]
    }

    /// Build an episode with a single media source
    private func episode(
        _ id: String,
        lastPlayed: Date? = nil,
        startPoint: TimeInterval = 0,
        duration: TimeInterval = 1000
    ) -> any TVEpisodeProtocol {
        MockEpisode(
            id: id,
            lastPlayed: lastPlayed,
            mediaSources: [MockMediaSource(startPoint: startPoint, duration: duration)]
        )
    }

    /// Build an episode that can't be played
    private func unplayable(_ id: String, lastPlayed: Date? = nil) -> any TVEpisodeProtocol {
        MockEpisode(id: id, lastPlayed: lastPlayed, mediaSources: [])
    }

    /// Date helper, larger values are more recent
    private func date(_ offset: TimeInterval) -> Date { Date(timeIntervalSince1970: 1_000_000 + offset) }

    /// No seasons means nothing to watch
    @Test
    public func noSeasons() {
        let seasons: [any TVSeasonProtocol] = []
        #expect(seasons.nextUp() == nil)
    }

    /// Seasons with no episodes means nothing to watch
    @Test
    public func emptySeasons() {
        let seasons = [season([]), season([])]
        #expect(seasons.nextUp() == nil)
    }

    /// Episodes without media sources can't be played, so there is nothing to suggest
    @Test
    public func onlyUnplayableEpisodes() {
        let seasons = [season([unplayable("1"), unplayable("2", lastPlayed: date(10))])]
        #expect(seasons.nextUp() == nil)
    }

    /// An untouched series suggests the first episode
    @Test
    public func nothingWatched() {
        let seasons = [season([episode("1"), episode("2")]), season([episode("3")])]
        #expect(seasons.nextUp()?.id == "1")
    }

    /// Unplayable episodes at the start are skipped when suggesting the first episode
    @Test
    public func skipsUnplayableFirstEpisode() {
        let seasons = [season([unplayable("1"), episode("2"), episode("3")])]
        #expect(seasons.nextUp()?.id == "2")
    }

    /// If the first episode was never played, it's suggested even if later episodes were played
    @Test
    public func unplayedFirstEpisodeWins() {
        let seasons = [season([episode("1"), episode("2", lastPlayed: date(5), startPoint: 0)])]
        #expect(seasons.nextUp()?.id == "1")
    }

    /// A fully watched episode (start point of 0) advances to the next episode
    @Test
    public func finishedEpisodeAdvances() {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(1)),
            episode("2", lastPlayed: date(2)),
            episode("3")
        )
        #expect(seasons.nextUp()?.id == "3")
    }

    /// Advancing crosses season boundaries
    @Test
    public func advancesAcrossSeasons() {
        let seasons = [
            season([episode("1", lastPlayed: date(1)), episode("2", lastPlayed: date(2))]),
            season([episode("3"), episode("4")]),
        ]
        #expect(seasons.nextUp()?.id == "3")
    }

    /// The most recently played episode is used, regardless of its position
    @Test
    public func usesMostRecentlyPlayed() {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(10)),
            episode("2", lastPlayed: date(30)),
            episode("3", lastPlayed: date(20)),
            episode("4")
        )
        // Episode 2 is the most recent and was finished, so episode 3 is next
        #expect(seasons.nextUp()?.id == "3")
    }

    /// Partially watched episodes (under 90%) are resumed
    @Test
    public func resumesPartiallyWatched() {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(1)),
            episode("2", lastPlayed: date(2), startPoint: 500, duration: 1000),
            episode("3")
        )
        #expect(seasons.nextUp()?.id == "2")
    }

    /// Just under the 90% threshold is still resumed
    @Test
    public func resumesJustBeforeThreshold() {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(1)),
            episode("2", lastPlayed: date(2), startPoint: 899, duration: 1000),
            episode("3")
        )
        #expect(seasons.nextUp()?.id == "2")
    }

    /// At or past the 90% threshold the episode counts as watched, so the next episode is suggested
    @Test(arguments: [900.0, 950.0, 1000.0])
    public func advancesAtThreshold(startPoint: TimeInterval) {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(1)),
            episode("2", lastPlayed: date(2), startPoint: startPoint, duration: 1000),
            episode("3")
        )
        #expect(seasons.nextUp()?.id == "3")
    }

    /// Finishing the last episode loops back to the first
    @Test
    public func finishedLastEpisodeLoops() {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(1)),
            episode("2", lastPlayed: date(2))
        )
        #expect(seasons.nextUp()?.id == "1")
    }

    /// Nearly finishing the last episode (over 90%) also loops back to the first
    @Test
    public func nearlyFinishedLastEpisodeLoops() {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(1)),
            episode("2", lastPlayed: date(2), startPoint: 950, duration: 1000)
        )
        #expect(seasons.nextUp()?.id == "1")
    }

    /// Partially watching the last episode resumes it rather than looping
    @Test
    public func resumesPartiallyWatchedLastEpisode() {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(1)),
            episode("2", lastPlayed: date(2), startPoint: 100, duration: 1000)
        )
        #expect(seasons.nextUp()?.id == "2")
    }

    /// Unplayable episodes are never suggested as the next episode
    @Test
    public func skipsUnplayableWhenAdvancing() {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(1)),
            unplayable("2"),
            episode("3")
        )
        #expect(seasons.nextUp()?.id == "3")
    }

    /// Unplayable episodes don't count as the most recently played
    @Test
    public func unplayableCantBeMostRecent() {
        let seasons = singleSeason(
            episode("1", lastPlayed: date(1)),
            episode("2"),
            unplayable("3", lastPlayed: date(99))
        )
        // Episode 1 is the most recent playable and was finished
        #expect(seasons.nextUp()?.id == "2")
    }

    /// A single playable episode that was finished is suggested again
    @Test
    public func singleEpisodeFinished() {
        let seasons = [season([episode("1", lastPlayed: date(1))])]
        #expect(seasons.nextUp()?.id == "1")
    }
}

// MARK: - Mocks

/// Minimal season for testing
private struct MockSeason: TVSeasonProtocol {
    let id = UUID().uuidString
    let title = "Season"
    var episodes: [any TVEpisodeProtocol]
}

/// Minimal episode for testing
private struct MockEpisode: TVEpisodeProtocol {
    let id: String
    let title = "Episode"
    let episodeNumber = 0
    var lastPlayed: Date?
    let mediaSources: [any MediaSourceProtocol]
    let overview: String? = nil
    let people: [any MediaPersonProtocol] = []
    let chapter: [any MediaChapterProtocol] = []
    let pixelCounts: Set<Int> = []
    let imageBlurHashes: (any MediaImagesProtocol)? = nil
    let imageTags: (any MediaImagesProtocol)? = nil
}

/// Minimal media source for testing
private struct MockMediaSource: MediaSourceProtocol {
    let id = UUID().uuidString
    let name = "Source"
    let videoStreams: [any MediaVideoStreamProtocol] = []
    let audioStreams: [any MediaAudioStreamProtocol] = []
    let subtitleStreams: [any MediaSubtitleStreamProtocol] = []
    var startPoint: TimeInterval
    let duration: TimeInterval
}
