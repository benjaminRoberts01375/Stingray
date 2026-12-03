//
//  PreviewsView.swift
//  Stingray
//
//  Created by Ben Roberts on 12/1/26.
//

import AVFoundation
import SwiftUI

// Placeholder models shared by the media detail views' previews
// AI Generated

#if DEBUG
/// A sample blur hash, shown while preview art loads
public let previewBlurHash = "LEHV6nWB2yk8pyo0adR*.7kCMdnj"

/// Previews environment setup
extension View {
    /// Injects the settings and theme models the sub-views read from the environment
    /// - Parameters:
    ///   - loadThumbnailArt: Whether the previewed user wants poster art, or titles only
    ///   - replaceLogosWithText: Whether the previewed user wants media logos replaced with plain titles
    public func previewEnvironment(loadThumbnailArt: Bool = true, replaceLogosWithText: Bool = false) -> some View {
        let theme = ThemeModel(darkTheme: .deepSea, lightTheme: .beach, colorScheme: .dark)
        let user = User(
            serviceURL: URL(filePath: "/"),
            serviceType: .Jellyfin(UserJellyfin(accessToken: "", sessionID: "")),
            serviceID: "Preview",
            id: "Preview",
            storage: PreviewUserStorage(),
            displayName: "Preview User",
            usesSubtitles: false,
            pin: nil,
            autoplay: false,
            darkTheme: .deepSea,
            lightTheme: .beach,
            playbackSpeed: .one,
            loadThumbnailArt: loadThumbnailArt,
            loadMediaBackgroundArt: true,
            replaceLogosWithText: replaceLogosWithText,
            preferredLanguage: nil,
            searchEpisodeTitles: false,
            showFilters: true,
            showSorting: true,
            showRefreshLibrary: true,
            flattenFolders: false,
            hiddenLibraryIDs: []
        )
        return self
            .environment(theme)
            .environment(SettingsModel(user: user, storage: PreviewSettingsStorage(), theme: theme))
    }
}

/// A placeholder piece of media. Defaults describe a fully populated movie, and any metadata can be overridden or stripped out
public final class PreviewMedia: MediaMetadataProtocol, SpecialFeaturesProtocol {
    public let id = UUID().uuidString
    public let parentID = UUID().uuidString
    public let title: String
    public let sortTitle: String
    public var genres: Set<String>
    public let maturity: String?
    public let releaseDate: Date?
    public let duration: Duration?
    public let description: String
    public let people: [any MediaPersonProtocol] = []
    public let tagline: String?
    public let imageBlurHashes: (any MediaImagesProtocol)? = MediaImages(thumbnail: previewBlurHash, logo: nil, primary: previewBlurHash)
    public let imageTags: (any MediaImagesProtocol)? = MediaImages(thumbnail: "Example", logo: "Example", primary: "Example")
    public var specialFeatures: SpecialFeaturesStatus

    /// Creates placeholder media
    /// - Parameters:
    ///   - title: Title, also used as the sort title
    ///   - genres: Genres the media belongs to
    ///   - maturity: Maturity rating
    ///   - releaseDate: Release date
    ///   - duration: Runtime
    ///   - description: Synopsis
    ///   - tagline: Short descriptor
    ///   - specialFeatures: Special features status
    public init(
        title: String = "Preview Movie",
        genres: Set<String> = ["Action", "Adventure"],
        maturity: String? = "PG-13",
        releaseDate: Date? = .now,
        duration: Duration? = .seconds(120 * 60),
        description: String = "A daring crew sets out across uncharted waters in search of a legendary reef, only to discover the ocean "
            + "has plans of its own.",
        tagline: String? = "A short tagline",
        specialFeatures: SpecialFeaturesStatus = .unloaded
    ) {
        self.title = title
        self.sortTitle = title
        self.genres = genres
        self.maturity = maturity
        self.releaseDate = releaseDate
        self.duration = duration
        self.description = description
        self.tagline = tagline
        self.specialFeatures = specialFeatures
    }
}

/// A placeholder media source with no streams
public final class PreviewMediaSource: MediaSourceProtocol {
    public let id = UUID().uuidString
    public let name: String
    public let videoStreams: [any MediaStreamProtocol] = []
    public let audioStreams: [any MediaStreamProtocol] = []
    public let subtitleStreams: [any MediaStreamProtocol] = []
    public var startPoint: TimeInterval
    public let duration: TimeInterval

    /// Creates a placeholder media source
    /// - Parameters:
    ///   - name: Name of the source
    ///   - startPoint: Resume point, in seconds
    ///   - duration: Length of the source, in seconds
    public init(name: String, startPoint: TimeInterval = 0, duration: TimeInterval = 120 * 60) {
        self.name = name
        self.startPoint = startPoint
        self.duration = duration
    }
}

/// Serves bundled Sintel logo and poster art, and ignores playback and media requests
public final class PreviewStreamingService: PlayerProviding, MediaImageProviding, MediaProviding {
    public let playerProgress: PlayerProtocol? = nil
    /// Whether to serve art for logo requests, or pretend the server has no logo
    public let hasLogo: Bool

    /// Creates a placeholder streaming service
    /// - Parameter hasLogo: Whether to serve art for logo requests
    public init(hasLogo: Bool = true) { self.hasLogo = hasLogo }

    public func getImageURL(imageType: MediaImageType, mediaID: String, width: Int) -> URL? {
        switch imageType {
        case .logo: return self.hasLogo ? Bundle.main.url(forResource: "Sintel-logo", withExtension: "png") : nil
        case .primary, .backdrop: return Bundle.main.url(forResource: "Sintel-poster", withExtension: "jpg")
        }
    }

    public func playbackStart(
        mediaSource: any MediaSourceProtocol,
        videoID: String,
        audioID: String,
        subtitleID: String?,
        bitrate: Int?,
        title: String,
        subtitle: String?,
        player: AVPlayer
    ) { }

    public func playbackEnd() { }

    public func lookup(mediaID: String, parentID: String?) -> MediaLookupStatus { .notFound }

    public func getExtraMediaData(for media: any SpecialFeaturesProtocol & MediaMetadataProtocol, priority: RequestPriority) { }
}

/// Settings storage that persists nothing
public final class PreviewSettingsStorage: SettingsStorageProtocol {
    public func setProfileSwitchingMethod(to method: SettingsModel.ProfileSwitching) { }
    public func getProfileSwitchingMethod() -> SettingsModel.ProfileSwitching { .askOnLaunch }
    public func getBitrateCap() -> Int? { nil }
    public func setBitrateCap(_ bitrate: Int?) { }
}

/// User storage that persists nothing
public final class PreviewUserStorage: UserStorageProtocol {
    public let externalChanges = AsyncStream<[StorageKeys]> { $0.finish() }

    public func getUserIDs() -> [String] { [] }
    public func setUserIDs(_ userIDs: [String]) { }
    public func getActiveUserID() -> String? { nil }
    public func setActiveUserID(id: String) { }
    public func upsertUser(user: any UserProtocol) { }
    public func getUser(userID: String) -> User? { nil }
    public func deleteUser(userID: String) { }
}
#endif
