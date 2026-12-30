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
    public let imageBlurHashes: (any MediaImagesProtocol)? = MediaImages(
        thumbnail: previewBlurHash,
        logo: nil,
        primary: previewBlurHash
    )
    public let imageTags: (any MediaImagesProtocol)? = MediaImages(thumbnail: "Example", logo: "Example", primary: "Example")
    public var specialFeatures: SpecialFeaturesStatus
    public let pixelCounts: Set<Int> = [1920 * 1080]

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
        description: String = "A daring crew sets out across uncharted waters in search of a legendary reef, only to discover the"
        + " ocean has plans of its own.",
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
    public let videoStreams: [any MediaVideoStreamProtocol] = []
    public let audioStreams: [any MediaAudioStreamProtocol] = []
    public let subtitleStreams: [any MediaSubtitleStreamProtocol] = []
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

    public func getChapterImageURL(mediaID: String, chapterIndex: Int) -> URL? {
        return Bundle.main.url(forResource: "Sintel-poster", withExtension: "jpg")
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

/// Builds a placeholder user that persists nothing
/// - Parameters:
///   - id: Server-provided user ID
///   - displayName: Name to show on screen
///   - pin: PIN the profile is protected with. `nil` for no PIN
/// - Returns: A user with Stingray's default settings
public func previewUser(id: String = "Preview", displayName: String = "Preview User", pin: String? = nil) -> User {
    User(
        serviceURL: URL(filePath: "/"),
        serviceType: .Jellyfin(UserJellyfin(accessToken: "", sessionID: "")),
        serviceID: "Preview",
        id: id,
        storage: PreviewUserStorage(),
        displayName: displayName,
        usesSubtitles: false,
        pin: pin,
        autoplay: false,
        darkTheme: .deepSea,
        lightTheme: .beach,
        playbackSpeed: .one,
        loadThumbnailArt: true,
        loadMediaBackgroundArt: true,
        replaceLogosWithText: false,
        preferredLanguage: nil,
        searchEpisodeTitles: false,
        showFilters: true,
        showSorting: true,
        showRefreshLibrary: true,
        flattenFolders: false,
        hiddenLibraryIDs: []
    )
}

/// A user model that serves a fixed list of users and ignores every change
public final class PreviewUserModel: UserModelProtocol {
    public var activeUser: (any UserProtocol)?
    public let userIDs: Set<String>

    /// Users available to the previewed view
    private let users: [User]

    /// Creates a placeholder user model
    /// - Parameter users: Users the model holds. The first is the active user
    public init(users: [User]) {
        self.users = users
        self.userIDs = Set(users.map(\.id))
        self.activeUser = users.first
    }

    public func getUsers() -> [User] { self.users }
    public func getUser(id: String) -> User? { self.users.first { $0.id == id } }
    public func deleteUser(_ userID: String) { }
    public func reset(user: UserProtocol) { }

    public func createUser(
        serviceURL: URL,
        serviceType: ServiceType,
        serviceID: String,
        id: String,
        displayName: String
    ) -> User { previewUser(id: id, displayName: displayName) }
}

/// A streaming service that fakes everything a signed-in dashboard needs, serving bundled posters and sample libraries
public final class PreviewLibraryService: SystemInfoProviding, LibraryProviding, PlayerProviding, UserProviding,
                                          MediaImageProviding, MediaProviding, RecommendationProviding {
    public let usersName: String
    public let userID: String
    public let serverName: String? = "Preview Server"
    public let serverVersion: String? = "10.10.0"
    public let serviceURL = URL(filePath: "/")
    public let libraryStatus: LibraryStatus
    public let peopleStatus: PeopleStatus = .unloaded
    public let playerProgress: PlayerProtocol? = nil

    /// Creates a placeholder streaming service
    /// - Parameters:
    ///   - userID: ID of the signed-in user
    ///   - usersName: Name of the signed-in user
    ///   - libraryStatus: What state the libraries are in. Defaults to two finished libraries
    public init(
        userID: String = "Preview",
        usersName: String = "Preview User",
        libraryStatus: LibraryStatus = .complete(PreviewLibraryService.sampleLibraries(), [])
    ) {
        self.userID = userID
        self.usersName = usersName
        self.libraryStatus = libraryStatus
    }

    /// Movies whose IDs are the file names of bundled posters, so each card gets its own art
    public static func sampleMovies() -> [MediaStorage] {
        [
            .movie(PreviewGridMovie(title: "Sintel", poster: "Sintel-poster", genres: ["Adventure"], maturity: "PG")),
            .movie(PreviewGridMovie(title: "Big Buck Bunny", poster: "BBB-poster", genres: ["Comedy"], maturity: "PG")),
            .movie(
                PreviewGridMovie(title: "Tears of Steel", poster: "TOS-poster", genres: ["Action", "Drama"], maturity: "PG-13")
            ),
            .movie(PreviewGridMovie(title: "Cosmos Laundromat", poster: "Cosmos-poster", genres: ["Drama"], maturity: "R")),
            .movie(PreviewGridMovie(title: "Spring", poster: "Spring-poster", genres: ["Adventure", "Drama"], maturity: "PG")),
            .movie(PreviewGridMovie(title: "Agent 327", poster: "Agent-poster", genres: ["Action", "Comedy"], maturity: "PG-13"))
        ]
    }

    /// Two finished libraries filled with sample movies
    public static func sampleLibraries() -> [LibraryModel] {
        let movies = self.sampleMovies()
        return [
            self.makeLibrary(id: "movies", title: "Movies", media: movies),
            self.makeLibrary(id: "shorts", title: "Shorts", media: Array(movies.prefix(3)))
        ].compactMap { $0 }
    }

    /// `LibraryModel` can only be decoded, so build one from JSON the way a server would send it
    private static func makeLibrary(id: String, title: String, media: [MediaStorage]) -> LibraryModel? {
        let json = #"{"Name":"\#(title)","SortName":"\#(title)","Id":"\#(id)","ParentId":"root"}"#
        guard let library = try? JSONDecoder().decode(LibraryModel.self, from: Data(json.utf8)) else { return nil }
        library.genres = Set(media.flatMap { $0.genres ?? [] })
        library.maturity = Set(media.compactMap { $0.mediaMetadata?.maturity })
        library.media = .complete(media, [])
        return library
    }

    public func getImageURL(imageType: MediaImageType, mediaID: String, width: Int) -> URL? {
        Bundle.main.url(forResource: mediaID, withExtension: "jpg")
    }

    public func getChapterImageURL(mediaID: String, chapterIndex: Int) -> URL? {
        Bundle.main.url(forResource: mediaID, withExtension: "jpg")
    }

    public func retrieveRecentlyAdded(_ contentType: RecentlyAddedMediaType) async -> [MediaStorage] { Self.sampleMovies() }
    public func retrieveUpNext() async -> [MediaStorage] { Array(Self.sampleMovies().prefix(3)) }

    public func resync(library: any LibraryProtocol, flatten: Bool) async { }
    public func retrieveLibraries(flatten: Bool, hiddenLibraryIDs: [String]) async { }
    public func retrievePeople() async { }
    public func lookup(personID: String) -> PersonLookupStatus { .notFound }

    public func lookup(mediaID: String, parentID: String?) -> MediaLookupStatus { .notFound }
    public func getExtraMediaData(for media: any SpecialFeaturesProtocol & MediaMetadataProtocol, priority: RequestPriority) { }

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

    public func logout() async { }
}
#endif
