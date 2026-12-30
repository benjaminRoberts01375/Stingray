//
//  PlayerDescriptionView.swift
//  Stingray
//
//  Created by Ben Roberts on 7/4/26.
//

import SwiftUI

/// The TV player's "Description" info tab, showing the series synopsis beside the current episode's.
public struct TVPlayerDescriptionView: View {
    /// Synopsis of the show as a whole
    private let seriesDescription: String
    /// Synopsis of the playing episode. `nil` when the server has none, which hides that column
    private let episodeDescription: String?
    /// Media the metadata header is drawn from
    private let media: any MediaMetadataProtocol
    
    /// Displays the description for a tv show and episode
    /// - Parameters:
    ///   - media: To pull the logo from
    ///   - mediaSourceID: Currently playing episode
    ///   - seasons: All episodes of this series
    public init(media: any MediaMetadataProtocol, mediaSourceID: String, seasons: [(any TVSeasonProtocol)]) {
        self.seriesDescription = media.description
        self.media = media
        for season in seasons {
            for episode in season.episodes {
                if let mediaSource = episode.mediaSources.first, mediaSource.id == mediaSourceID {
                    self.episodeDescription = episode.overview
                    return
                }
            }
        }
        self.episodeDescription = nil
    }

    public var body: some View {
        VStack {
            MediaLogoHeaderView(media: self.media)
            HStack {
                PlayerDescriptionView(title: String(localized: "Series Description"), description: self.seriesDescription)
                if let episodeDescription {
                    PlayerDescriptionView(title: String(localized: "Episode Description"), description: episodeDescription)
                }
            }
        }
    }
}

/// The movie player's "Description" info tab.
public struct MoviePlayerDescriptionView: View {
    /// Media to load the description from
    public let media: any MediaMetadataProtocol

    public var body: some View {
        VStack {
            MediaLogoHeaderView(media: self.media)
            PlayerDescriptionView(title: String(localized: "Description"), description: self.media.description)
        }
    }
}

/// A single titled block of description text on the player's glass background.
fileprivate struct PlayerDescriptionView: View {
    /// Heading above the text
    public let title: String
    /// Body text
    public let description: String

    public var body: some View {
        VStack(alignment: .leading) {
            Text(self.title)
                .font(.title3.bold())
                .multilineTextAlignment(.leading)
                .padding(.bottom)
            Text(self.description)
                .font(.body)
                .multilineTextAlignment(.leading)
                .padding(.bottom)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .availableGlass()
    }
}

#if DEBUG
#Preview("Movie") {
    MoviePlayerDescriptionView(media: PreviewMedia())
        .frame(height: 350) // Matches the player tab's content size
        .padding(64)
        .stingrayBackground()
        .previewEnvironment()
}

#Preview("TV Show") {
    let source = PreviewMediaSource(name: "Episode 2")
    let episode = PreviewEpisode(
        title: "The Search Continues",
        episodeNumber: 2,
        mediaSources: [source],
        overview: "With the map in tatters, the crew has to trust a stranger to find the way."
    )
    TVPlayerDescriptionView(
        media: PreviewMedia(title: "Preview Show"),
        mediaSourceID: source.id,
        seasons: [PreviewSeason(title: "Season 1", episodes: [episode])]
    )
    .frame(height: 350)
    .padding(64)
    .stingrayBackground()
    .previewEnvironment()
}

#Preview("TV Show - No Episode Description") {
    TVPlayerDescriptionView(media: PreviewMedia(title: "Preview Show"), mediaSourceID: "missing", seasons: [])
        .frame(height: 350)
        .padding(64)
        .stingrayBackground()
        .previewEnvironment()
}

/// A placeholder episode
fileprivate struct PreviewEpisode: TVEpisodeProtocol {
    let pixelCounts: Set<Int> = [1920 * 1080]
    let id = UUID().uuidString
    let title: String
    let episodeNumber: Int
    let mediaSources: [any MediaSourceProtocol]
    var lastPlayed: Date?
    let overview: String?
    let people: [any MediaPersonProtocol] = []
    let imageBlurHashes: (any MediaImagesProtocol)? = nil
    let imageTags: (any MediaImagesProtocol)? = nil
    let chapter: [any MediaChapterProtocol] = []
}

/// A placeholder season
fileprivate struct PreviewSeason: TVSeasonProtocol {
    let id = UUID().uuidString
    let title: String
    var episodes: [any TVEpisodeProtocol]
}
#endif
