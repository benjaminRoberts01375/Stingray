//
//  APINetwork.swift
//  Stingray
//
//  Created by Ben Roberts on 11/13/25.
//

import AVKit
import SwiftUI

/// Defines a network that is reliant on primitives already created by `BasicNetworkProtocol`
public protocol AdvancedNetworkProtocol {
    /// How many network connections can be in-flight at any given time
    var maxNetworkConnections: Int { get }

    /// Log-in a user via a username and password
    /// - Parameters:
    ///   - username: User's username
    ///   - password: User's password
    /// - Returns: Credentials and user data from server
    func login(username: String, password: String) async throws(AccountErrors) -> APILoginResponse
    /// Gets all libraries from a server
    /// - Parameter accessToken: Access token for the server
    /// - Parameter userID: ID of the user to get libraries for
    /// - Returns: Libraries
    func getLibraries(accessToken: String, userID: String) async throws(LibraryErrors) -> [LibraryModel]
    /// Gets all media for a given library in chunks
    /// - Parameters:
    ///   - accessToken: Access token for the server
    ///   - parentID: ID of the parent that holds media (ex. the ID of a library or subfolder)
    ///   - index: Start of a chunk
    ///   - count: How much to request in a single request
    ///   - sortOrder: Ascending/descending
    ///   - sortBy: Metadata to sort by
    ///   - mediaTypes: Allowed media types from the server
    ///   - recursive: Should this request search sub-folders
    /// - Returns: A chunk of library media content, and how much content the parent holds in total
    func getMedia(
        accessToken: String,
        parentID: String,
        index: Int,
        count: Int,
        sortOrder: LibraryMediaSortOrder,
        sortBy: LibraryMediaSortBy,
        mediaTypes: [MediaStorage.MediaType]?,
        recursive: Bool
    ) async throws(LibraryErrors) -> MediaPage
    /// Generates a URL for an image
    /// - Parameters:
    ///   - accessToken: Access token for the server
    ///   - imageType: Type of image (ex. poster)
    ///   - mediaID: ID of the image
    ///   - width: Ideal width of the image
    /// - Returns: Formatted URL if possible
    func getMediaImageURL(accessToken: String, imageType: MediaImageType, mediaID: String, width: Int) -> URL?
    /// Generates a URL for a chapter image
    /// - Parameters:
    ///   - mediaID: Media the chapter's from
    ///   - chapterIndex: Which chapter to pull
    /// - Returns: The generated URL to the image
    func getMediaChapterImageURL(mediaID: String, chapterIndex: Int) -> URL?
    /// Generates a player for a media stream
    /// - Parameters:
    ///   - accessToken: Access token for the server
    ///   - contentID: The media source ID
    ///   - bitrate: Target video bitrate in bits per second
    ///   - subtitleID: Subtitles to be used (nil for none)
    ///   - audioID: Audio ID to be used
    ///   - videoID: Video ID to be used
    ///   - sessionID: A one-off token to not be reused when changing settings
    ///   - title: Main title of the content to be shown
    ///   - subtitle: An optional descriptor of the content (ex. season 2, episode 4)
    /// - Returns: Player ready for streaming
    func getStreamingContent(
        accessToken: String,
        contentID: String,
        bitrate: Int,
        subtitleID: String?,
        audioID: String,
        videoID: String,
        sessionID: String,
        title: String,
        subtitle: String?
    ) -> AVPlayerItem?
    /// Updates the server about the current playback status
    /// - Parameters:
    ///   - mediaSourceID: Media source ID of the currently played content
    ///   - audioStreamIndex: Index for audio playback
    ///   - subtitleStreamIndex: Index for subtitle playback
    ///   - playbackPosition: Current playback position in ticks
    ///   - playSessionID: A one-off token to not be reused when changing settings
    ///   - userSessionID: User session ID provided by the server
    ///   - playbackStatus: Current state of playback (ex. paused, stopped, playing)
    ///   - accessToken: Access token provided by the server
    func updatePlaybackStatus(
        mediaSourceID: String,
        audioStreamIndex: String,
        subtitleStreamIndex: String?,
        playbackPosition: Int,
        playSessionID: String,
        userSessionID: String,
        playbackStatus: PlaybackStatus,
        accessToken: String
    ) async throws

    /// Retrieve recently added media of some type
    /// - Parameters:
    ///   - contentType: Type of media to retrieve
    ///   - accessToken: Access token for the server
    /// - Returns: A slim version of each media item
    func getRecentlyAdded(
        contentType: RecentlyAddedMediaType,
        accessToken: String
    ) async throws(AdvancedNetworkErrors) -> [MediaStorage]

    /// Gets up next shows
    /// - Parameter accessToken: Access token for the server
    /// - Returns: Available media for up next
    func getUpNext(accessToken: String) async throws(AdvancedNetworkErrors) -> [MediaStorage]
    /// Generates a URL to get the user's profile image
    /// - Parameters:
    ///   - userID: ID of the user
    /// - Returns: Formatted URL
    func getUserImageURL(userID: String) -> URL?
    /// Loads special features for a given media ID.
    /// - Parameters:
    ///   - mediaID: ID of media to gather special features for
    ///   - accessToken: Access token for the server
    ///   - priority: Connection pool the request runs on. `.high` "skips the line".
    /// - Returns: Special features
    func loadSpecialFeatures(
        mediaID: String,
        accessToken: String,
        priority: RequestPriority
    ) async throws(AdvancedNetworkErrors) -> [SpecialFeature]

    /// Expire a session token with the streaming service
    /// - Parameter accessToken: The token used to authenticate transactions
    func logoutUser(accessToken: String) async

    /// Request all seasons and episodes of a show at some priority
    /// - Parameters:
    ///   - accessToken: Access token for the server
    ///   - showID: Media ID for the show
    ///   - priority: How prudent the syncing is
    /// - Returns: Formatted seasons
    func getSeasonMedia(accessToken: String, showID: String, priority: RequestPriority) async throws -> [TVSeason]

    /// Get a group of people from the Jellyfin server
    /// - Parameters:
    ///   - accessToken: Access token for the server
    ///   - index: Where to start from
    ///   - count: How many to get
    /// - Returns: Found people
    func getPeople(accessToken: String, index: Int, count: Int) async throws(LibraryErrors) -> [MediaPerson]
}

/// Direction the server should sort a library request in.
public enum LibraryMediaSortOrder: String {
    /// A→Z, oldest first, smallest first
    case ascending = "Ascending"
    /// Z→A, newest first, largest first
    case descending = "Descending"
}

/// Raw values are the server's field names, so cases must not be renamed without checking the API
public enum LibraryMediaSortBy: String {
    /// Whatever order the server considers default
    case defaultSorting = "Default"
    case airedEpisodeOrder = "AiredEpisodeOrder"
    case album = "Album"
    case artist = "AlbumArtist"
    case dateCreated = "DateCreated"
    case officialRating = "OfficialRating"
    case datePlayed = "DatePlayed"
    case releaseDate = "PremiereDate"
    case startDate = "StartDate"
    /// Sort by user-given aliases and fallback to the original name
    case sortName = "SortName"
    /// Sort by the original name
    case name = "Name"
    case random = "Random"
    case runtime = "Runtime"
    case communityRating = "CommunityRating"
    case productionYear = "ProductionYear"
    case playCount = "PlayCount"
    case criticRating = "CriticRating"
    case isFolder = "IsFolder"
    case isPlayed = "IsPlayed"
    case seriesSortName = "SeriesSortName"
    case bitrate = "VideoBitRate"
    case airTime = "AirTime"
    case studio = "Studio"
    case isFavorite = "IsFavoriteOrLiked"
    case dateLastContentAdded = "DateLastContentAdded"
    case seriesDatePlayed = "SeriesDatePlayed"
    case parentIndexNumber = "ParentIndexNumber"
    case indexNumber = "IndexNumber"
}

/// One page of a parent's media, along with how much media the parent holds in total
public struct MediaPage {
    /// Media in this page
    public let items: [MediaStorage]
    /// Number of items the parent holds across every page
    public let totalCount: Int

    /// Create a page of media
    /// - Parameters:
    ///   - items: Media in this page
    ///   - totalCount: Number of items the parent holds across every page
    public init(items: [MediaStorage], totalCount: Int) {
        self.items = items
        self.totalCount = totalCount
    }
}

/// A successful authentication response, flattened from Jellyfin's nested `User` and `SessionInfo` objects.
public struct APILoginResponse: Decodable {
    /// Display name of the authenticated user
    public let userName: String
    /// Server-issued session identifier
    public let sessionId: String
    /// Server-issued user identifier
    public let userId: String
    /// Token authenticating every subsequent request
    public let accessToken: String
    /// Identifier of the server itself
    public let serverId: String
    /// Server version. Not part of the login payload, so it starts `nil` and is filled in by a later `/System/Info` call
    public var serverVersion: String?

    /// Every field in one line. Includes the access token, so keep it out of logs
    public var description: String {
        return "User's name: \(userName), SessionID: \(sessionId), userID: \(userId), " +
        "accessToken: \(accessToken), serverID: \(serverId)"
    }

    public enum CodingKeys: String, CodingKey {
        case user = "User"
        case sessionInfo = "SessionInfo"
        case accessToken = "AccessToken"
        case serverId = "ServerId"
    }

    public enum UserKeys: String, CodingKey {
        case name = "Name"
    }

    public enum SessionInfoKeys: String, CodingKey {
        case id = "Id"
        case userId = "UserId"
    }
}

/// Decode an `APILoginResponse` from JSON
public extension APILoginResponse {
    /// Decode an `APILoginResponse` from JSON
    /// - Parameter decoder: JSON Decoder
    init(from decoder: Decoder) throws(JSONError) {
        do {
            let container = try decoder.container(keyedBy: CodingKeys.self)

            // Decode nested User
            let userContainer = try container.nestedContainer(keyedBy: UserKeys.self, forKey: .user)
            self.userName = try userContainer.decode(String.self, forKey: .name)

            // Decode nested SessionInfo
            let sessionContainer = try container.nestedContainer(keyedBy: SessionInfoKeys.self, forKey: .sessionInfo)
            self.sessionId = try sessionContainer.decode(String.self, forKey: .id)
            self.userId = try sessionContainer.decode(String.self, forKey: .userId)

            // Decode flat fields
            self.accessToken = try container.decode(String.self, forKey: .accessToken)
            self.serverId = try container.decode(String.self, forKey: .serverId)

            self.serverVersion = nil
        }
        catch DecodingError.keyNotFound(let key, _) { throw JSONError.missingKey(key.stringValue, "APILoginResponse") }
        catch DecodingError.valueNotFound(_, let context) {
            if let key = context.codingPath.last { throw JSONError.missingContainer(key.stringValue, "APILoginResponse") }
            else { throw JSONError.failedJSONDecode("APILoginResponse", DecodingError.valueNotFound(Any.self, context)) }
        }
        catch { throw JSONError.failedJSONDecode("APILoginResponse", error) }
    }
}

/// Jellyfin implementation of `AdvancedNetworkProtocol`.
///
/// Composes every endpoint out of `BasicNetworkProtocol` primitives, declaring its response shapes as local structs so the JSON
/// contract lives next to the request that depends on it.
public final class JellyfinAdvancedNetwork: AdvancedNetworkProtocol {
    public var maxNetworkConnections: Int { self.network.maxNetworkConnections + 2 }

    /// Transport used for every request
    public var network: BasicNetworkProtocol

    /// Wraps a basic network in the Jellyfin-specific endpoints.
    /// - Parameter network: Transport to send requests over
    public init(network: BasicNetworkProtocol) {
        self.network = network
    }

    /// Gets the current version of the Jellyfin server
    /// - Parameter accessToken: User's access token for the Jellyfin server.
    /// - Returns: The version of the server in this format: `xx.xx.xx` with no "v" at the start, and the name of the server.
    public func getServerVersion(accessToken: String) async throws(AccountErrors) -> (String, String) {
        struct Root: Decodable {
            let Version: String
            let ServerName: String
        }

        do {
            let root: Root = try await network.request(
                verb: .get,
                path: "/System/Info",
                headers: ["X-MediaBrowser-Token": accessToken],
                urlParams: nil,
                body: nil
            )

            return (root.Version, root.ServerName)
        } catch {
            throw AccountErrors.serverVersionFailed(error)
        }
    }

    /// Gets the state of quick connect
    /// - Returns: A boolean whether quick connect is available or not
    /// - Throws: `QuickConnectErrors` based on network conditions
    public func quickConnectAvailable() async throws(QuickConnectErrors) -> Bool {
        do {
            return try await network.request(
                verb: .get,
                path: "/QuickConnect/Enabled",
                headers: nil,
                urlParams: nil,
                body: nil
            )
        }
        catch { throw QuickConnectErrors.isEnabled(error) }
    }

    /// Get the quick connect code and the secret
    /// - Returns: A tuple with the quick connect code and secret which is used for checking if the user entered the code yet
    /// - Throws: `QuickConnectErrors` based on network conditions and Jellyfin permissions
    public func getQuickConnectCodes() async throws(QuickConnectErrors) -> (String, String) {
        struct Root: Codable {
            let Authenticated: Bool
            let Secret: String
            let Code: String
            let DeviceId: String
            let AppName: String
            let AppVersion: String
            let DateAdded: String
        }

        do {
            let root: Root = try await network.request(
                verb: .post,
                path: "/QuickConnect/Initiate",
                headers: nil,
                urlParams: nil,
                body: nil
            )
            return (root.Code, root.Secret)
        }
        catch { throw QuickConnectErrors.quickConnectCodesFailed(error) }
    }

    /// Check if the user entered the provided quick connect code into Jellyfin
    /// - Parameters:
    ///   - secret: The secret returned by getQuickConnectCodes()
    /// - Returns: A boolean - true if the code was entered by the user, false if the authentication is still pending
    /// - Throws: A `QuickConnectError` when authentication fails
    public func quickConnectAuthenticated(secret: String) async throws(QuickConnectErrors) -> Bool {
        struct Root: Codable {
            let Authenticated: Bool
            let Secret: String
            let Code: String
            let DeviceId: String
            let DeviceName: String
            let AppName: String
            let AppVersion: String
            let DateAdded: String
        }
        let params : [URLQueryItem] = [
            URLQueryItem(name: "secret", value: secret)
        ]

        do {
            let root: Root = try await network.request(
                verb: .get,
                path: "/QuickConnect/Connect",
                headers: nil,
                urlParams: params,
                body: nil
            )
            return root.Authenticated
        }
        catch { throw QuickConnectErrors.authFailed(error) }
    }

    /// Login using a quick connect secret retrieved earlier
    /// - Parameters:
    ///   - quickConnectSecret: The secret returned by getQuickConnectCodes()
    /// - Returns: An authenticated APILoginResponse
    public func login(quickConnectSecret: String) async throws(QuickConnectErrors) -> APILoginResponse {
        struct Response: Codable {
            let User: User
            let SessionInfo: SessionInfo
            let ServerId: String
        }

        struct User: Codable {
            let Name: String
        }

        struct SessionInfo: Codable {
            let Id: String
            let UserId: String
        }

        let requestBody: [String: String] = [
            "Secret": quickConnectSecret
        ]
        do {
            return try await network.request(
                verb: .post,
                path: "/Users/AuthenticateWithQuickConnect",
                headers: nil,
                urlParams: nil,
                body: requestBody
            )
        } catch { throw QuickConnectErrors.loginFailed(error) }
    }

    /// Login using a username and password
    /// - Parameters:
    ///   - username: Jellyfin Username
    ///   - password: Jellyfin Password
    /// - Returns: However successful logging in was
    /// - Throws: Account errors based on Jellyfin permissions and network conditions
    public func login(username: String, password: String) async throws(AccountErrors) -> APILoginResponse {
        struct Response: Codable {
            let User: User
            let SessionInfo: SessionInfo
            let AccessToken: String
            let ServerId: String
        }

        struct User: Codable {
            let Name: String
        }

        struct SessionInfo: Codable {
            let Id: String
            let UserId: String
        }

        let requestBody: [String: String] = [
            "Username": username,
            "Pw": password
        ]

        do {
            return try await network.request(
                verb: .post,
                path: "/Users/AuthenticateByName",
                headers: nil,
                urlParams: nil,
                body: requestBody
            )
        }
        catch { throw AccountErrors.loginFailed(error) }
    }

    public func getLibraries(accessToken: String, userID: String) async throws(LibraryErrors) -> [LibraryModel] {
        struct Root: Decodable {
            let items: [LibraryModel]

            enum CodingKeys: String, CodingKey {
                case items = "Items"
            }
        }
        do {
            let root: Root = try await network.request(
                verb: .get,
                path: "/UserViews",
                headers: ["X-MediaBrowser-Token":accessToken],
                urlParams: [
                    URLQueryItem(name: "userID", value: userID),
                    URLQueryItem(name: "includeHidden", value: "true")
                ],
                body: nil
            )
            return root.items
        }
        catch { // Fallback for compatibility
            Log.warning("Falling back to legacy API for list of libraries")
            do {
                let root: Root = try await network.request(
                    verb: .get,
                    path: "/Users/\(userID)/Views",
                    headers: ["X-MediaBrowser-Token":accessToken],
                    urlParams: nil,
                    body: nil
                )
                return root.items
            }
            catch let error { throw LibraryErrors.gettingLibraries(error) }
        }
    }

    public func getPeople(accessToken: String, index: Int, count: Int) async throws(LibraryErrors) -> [MediaPerson] {
        struct Root: Decodable {
            let items: [MediaPerson]

            enum CodingKeys: String, CodingKey {
                case items = "Items"
            }
        }

        let params: [URLQueryItem] = [
            URLQueryItem(name: "startIndex", value: "\(index)"),
            URLQueryItem(name: "limit", value: "\(count)"),
            URLQueryItem(name: "enableUserData", value: "false"),
            URLQueryItem(name: "enableImages", value: "true"),
            URLQueryItem(name: "fields", value: "Overview")
        ]
        do {
            let response: Root = try await network.request(
                verb: .get,
                path: "/Persons",
                headers: ["X-MediaBrowser-Token":accessToken],
                urlParams: params
            )
            return response.items
        }
        catch let error { throw LibraryErrors.gettingPeopleIndex(error, index) }
    }

    public func getMedia(
        accessToken: String,
        parentID: String,
        index: Int,
        count: Int,
        sortOrder: LibraryMediaSortOrder,
        sortBy: LibraryMediaSortBy,
        mediaTypes: [MediaStorage.MediaType]?,
        recursive: Bool
    ) async throws(LibraryErrors) -> MediaPage {
        struct Root: Decodable {
            let items: [MediaStorage]
            let totalCount: Int
            enum CodingKeys: String, CodingKey {
                case items = "Items"
                case totalCount = "TotalRecordCount"
            }

            // Decodes a page (group) of media
            // - Parameter decoder: JSON decoder
            public init(from decoder: any Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                self.items = container.decodeAllAvailable([MediaStorage].self, forKey: .items)
                // Jellyfin always sends this for /Items. If it ever doesn't, settle for what this page holds rather than
                // failing it
                self.totalCount = (try? container.decodeIfPresent(Int.self, forKey: .totalCount)) ?? self.items.count
            }
        }

        var params : [URLQueryItem] = [
            URLQueryItem(name: "sortOrder", value: sortOrder.rawValue),
            URLQueryItem(name: "sortBy", value: sortBy.rawValue),
            URLQueryItem(name: "startIndex", value: "\(index)"),
            URLQueryItem(name: "limit", value: "\(count)"),
            URLQueryItem(name: "parentId", value: parentID),
            URLQueryItem(name: "fields", value: "MediaSources"),
            URLQueryItem(name: "fields", value: "Taglines"),
            URLQueryItem(name: "fields", value: "SortName"),
            URLQueryItem(name: "fields", value: "Genres"),
            URLQueryItem(name: "fields", value: "Overview"),
            URLQueryItem(name: "fields", value: "people"),
            URLQueryItem(name: "fields", value: "ParentId"),
            URLQueryItem(name: "fields", value: "Chapters"),
            URLQueryItem(name: "enableUserData", value: "true"),
            URLQueryItem(name: "recursive", value: "\(recursive ? "true" : "false")")
        ]

        for mediaType in mediaTypes ?? [] {
            params.append(URLQueryItem(name: "includeItemTypes", value: mediaType.jellyfinAPI))
        }

        var mediaItems: [MediaStorage] = []
        var totalCount = 0
        do {
            let response: Root = try await network.request(
                verb: .get,
                path: "/Items",
                headers: ["X-MediaBrowser-Token":accessToken],
                urlParams: params,
                body: nil
            )
            mediaItems = response.items
            totalCount = response.totalCount
        }
        catch let error as RError { throw LibraryErrors.gettingLibraryMedia(error, parentID) }
        catch let error { throw LibraryErrors.gettingLibraryMedia(error, parentID) }

        let shows = mediaItems.compactMap {
            switch $0 {
            case .tvShow(let tvShow): return tvShow
            default: return nil
            }
        }

        if !shows.isEmpty {
            Task {
                do { try await self.getMediasSeasons(accessToken: accessToken, media: shows)}
                catch let error as RError {
                    Log.warning("Failed to get seasons for library \(parentID): \(error.rDescription())")
                }
                catch { Log.warning("Failed to get seasons for library \(parentID): \(error.localizedDescription)") }
            }
        }
        return MediaPage(items: mediaItems, totalCount: totalCount)
    }

    /// Updates each media with their season data
    /// - Parameters:
    ///   - accessToken: Jellyfin access key
    ///   - media: All media to get seasons for
    private func getMediasSeasons(accessToken: String, media: [any TVShowProtocol]) async throws(LibraryErrors) {
        enum SeasonContent {
            case success([TVSeason])
            case error(RError)
        }
        await withTaskGroup(of: (String, SeasonContent).self) { group in
            var mediaIterator = media.makeIterator()
            var activeMedia: (any TVShowProtocol)? = mediaIterator.next()

            // A nice little wrapper around the actual getSeasonMedia func
            func getSeasonMedia(accessToken: String, showID: String?) {
                guard let showID = showID
                        else { return }
                group.addTask {
                    do {
                        return (showID, SeasonContent.success(
                            try await self.getSeasonMedia(accessToken: accessToken, showID: showID, priority: .standard)
                        ))
                    }
                    catch let error as RError {
                        await MainActor.run {
                            Log.warning("Network request failed for show: \(showID): \(error.rDescription())")
                        }
                        return (showID, SeasonContent.error(LibraryErrors.gettingSeason(error, showID)))
                    }
                    catch {
                        await MainActor.run {
                            Log.warning("network request failed like crazy for show \(showID): \(error.localizedDescription)")
                        }
                        return (showID, SeasonContent.error(LibraryErrors.unknown("Season ID: \(showID)")))
                    }
                }
            }

            @MainActor func getNextShow() -> (any TVShowProtocol)? { // Only pull unloaded media
                while let media = mediaIterator.next() {
                    switch media.seasons {
                    case .unloaded: return media
                    case .loading, .complete, .error: continue
                    }
                }
                return nil
            }

            for _ in 0..<10 { // Max of 10 tasks at a time
                getSeasonMedia(accessToken: accessToken, showID: activeMedia?.id)
                activeMedia = getNextShow()
            }
            for await response in group {
                guard let media = media.first(where: { $0.id == response.0 })
                        else {
                    getSeasonMedia(accessToken: accessToken, showID: response.0)
                    continue
                }
                switch response.1 {
                case .error(let error): // Seasons stay unloaded so they can be retried when the show is opened
                    Log.warning("Failed to get content for show \(response.0): \(error.rDescription())")
                case .success(let newSeasons): media.loadSeasons(.complete(newSeasons))
                }
                getSeasonMedia(accessToken: accessToken, showID: activeMedia?.id)
                activeMedia = getNextShow()
                // When we finish with the tasks, we simply fall out of the loop and don't start a new task
            }
        }
    }

    public func getSeasonMedia(accessToken: String, showID: String, priority: RequestPriority) async throws -> [TVSeason] {
        struct Root: Decodable {
            let items: [TVSeason]

            // Create a temp `Root` object for decoding
            // - Parameter decoder: JSON decoder
            public init(from decoder: Decoder) throws(JSONError) {
                // Decoding always runs on the main actor
                do { self.items = try MainActor.assumeIsolated { try TVSeason.decodeSeasons(from: decoder) } }
                catch { throw JSONError.failedJSONDecode("Season Media Root", error) }
            }
        }
        let params : [URLQueryItem] = [
            URLQueryItem(name: "enableImages", value: "true"),
            URLQueryItem(name: "fields", value: "MediaSources"),
            URLQueryItem(name: "fields", value: "Overview"),
            URLQueryItem(name: "fields", value: "People"),
            URLQueryItem(name: "fields", value: "Chapters"),
            URLQueryItem(name: "sortBy", value: "AiredEpisodeOrder")
        ]
        do {
            let response: Root = try await self.network.request(
                verb: .get,
                path: "/Shows/\(showID)/Episodes",
                headers: ["X-MediaBrowser-Token":accessToken],
                urlParams: params,
                body: nil,
                priority: priority
            )
            return response.items
        }
        catch let error as RError {
            await MainActor.run { Log.warning("Network request failed for show: \(showID): \(error.rDescription())") }
            throw LibraryErrors.gettingSeason(error, showID)
        }
        catch {
            await MainActor.run {
                Log.warning("network request failed like crazy for show \(showID): \(error.localizedDescription)")
            }
            throw LibraryErrors.unknown("Season ID: \(showID)")
        }
    }

    public func getMediaImageURL(accessToken: String, imageType: MediaImageType, mediaID: String, width: Int) -> URL? {
        let params : [URLQueryItem] = [
            URLQueryItem(name: "fillWidth", value: String(width)),
            URLQueryItem(name: "quality", value: "95")
        ]

        return network.buildURL(path: "/Items/\(mediaID)/Images/\(imageType.rawValue)", urlParams: params)
    }

    public func getMediaChapterImageURL(mediaID: String, chapterIndex: Int) -> URL? {
        let params : [URLQueryItem] = [
            URLQueryItem(name: "fillWidth", value: "256"),
            URLQueryItem(name: "quality", value: "95")
        ]
        return self.network.buildURL(path: "/Items/\(mediaID)/Images/Chapter/\(chapterIndex)", urlParams: params)
    }

    public func buildAVPlayerItem(path: String, urlParams: [URLQueryItem]?, headers: [String : String]?) -> AVPlayerItem? {
        guard let url = network.buildURL(path: path, urlParams: urlParams) else { return nil }
        // Configure asset options with proper HTTP headers
        var options: [String: Any] = [:]
        if let headers = headers {
            options["AVURLAssetHTTPHeaderFieldsKey"] = headers
        }

        let asset = AVURLAsset(url: url, options: options)
        return AVPlayerItem(asset: asset)
    }

    public func getStreamingContent(
        accessToken: String,
        contentID: String,
        bitrate: Int,
        subtitleID: String?,
        audioID: String,
        videoID: String,
        sessionID: String,
        title: String,
        subtitle: String?
    ) -> AVPlayerItem? {
        let capabilities = AppleTVCapabilities.current

        var videoParams: [URLQueryItem] = [
            URLQueryItem(name: "videoBitRate", value: String(bitrate)),
            URLQueryItem(name: "container", value: "mp4"),
            URLQueryItem(name: "transcodingContainer", value: "mp4"),
            URLQueryItem(name: "allowVideoStreamCopy", value: "true"),
            URLQueryItem(name: "deInterlace", value: "true")
        ]

        if capabilities.supportsHEVC {
            var rangeTypes = ["SDR"]
            if capabilities.supportsHDR10 { rangeTypes.append("HDR10") }
            if capabilities.supportsHDR10Plus { rangeTypes.append("HDR10Plus") }
            if capabilities.supportsDolbyVision {
                rangeTypes.append(contentsOf: ["DOVI", "DOVIWithSDR", "DOVIWithHDR10"])
                if capabilities.supportsHDR10Plus { rangeTypes.append("DOVIWithHDR10Plus") }
            }

            if capabilities.supportsAV1 {
                var av1RangeTypes = ["SDR"]
                if capabilities.supportsHDR10 { av1RangeTypes.append("HDR10") }
                if capabilities.supportsHDR10Plus { av1RangeTypes.append("HDR10Plus") }
                videoParams.append(contentsOf: [
                    URLQueryItem(name: "av1-videobitdepth", value: "10"),
                    URLQueryItem(name: "av1-rangetype", value: av1RangeTypes.joined(separator: ",")),
                    URLQueryItem(name: "av1-level", value: String(capabilities.maxAV1Level)),
                    URLQueryItem(name: "av1-profile", value: "main")
                ])
            }

            videoParams.append(contentsOf: [
                URLQueryItem(name: "videoCodec", value: capabilities.supportsAV1 ? "av1,hevc,h264" : "hevc,h264"),
                URLQueryItem(name: "hevc-videobitdepth", value: "10"),
                URLQueryItem(name: "hevc-rangetype", value: rangeTypes.joined(separator: ",")),
                URLQueryItem(name: "hevc-level", value: String(capabilities.maxHEVCLevel)),
                URLQueryItem(name: "hevc-profile", value: "main10"),
                URLQueryItem(name: "hevc-codectag", value: "hvc1,dvh1"),
                URLQueryItem(name: "h265-codectag", value: "hvc1,dvh1")
            ])
        }
        else { videoParams.append(URLQueryItem(name: "videoCodec", value: "h264")) }

        var params: [URLQueryItem] = [
            // Media selection
            URLQueryItem(name: "playSessionID", value: sessionID),
            URLQueryItem(name: "mediaSourceID", value: contentID),
            URLQueryItem(name: "audioStreamIndex", value: String(audioID)),
            URLQueryItem(name: "videoStreamIndex", value: String(videoID))
        ]
        params.append(contentsOf: videoParams)
        params.append(contentsOf: [
            // Audio config
            URLQueryItem(name: "audioCodec", value: "aac,ac3,eac3,alac,mp3"),
            URLQueryItem(name: "allowAudioStreamCopy", value: "true"),
            URLQueryItem(name: "enableAudioVbrEncoding", value: "true"),

            // Streaming config
            URLQueryItem(name: "breakOnNonKeyFrames", value: "true"),
            URLQueryItem(name: "requireAVC", value: "false"),
            URLQueryItem(name: "segmentContainer", value: "mp4"),
            URLQueryItem(name: "copyTimestamps", value: "true"),
            URLQueryItem(name: "enableAutoStreamCopy", value: "true")
        ])

        if let subtitleID = subtitleID {
            params.append(URLQueryItem(name: "SubtitleMethod", value: "Encode"))
            params.append(URLQueryItem(name: "subtitleStreamIndex", value: String(subtitleID)))
        }

        guard let item = self.buildAVPlayerItem(
            path: "/Videos/\(contentID)/main.m3u8",
            urlParams: params,
            // TODO: remove X-MediaBrowser-Token when the backward compatibility is no longer required
            headers: ["X-MediaBrowser-Token": accessToken, "Authorization": network.buildAuthHeader(accessToken: accessToken)]
        ) else {
            Log.error("Failed to build the AVPlayerItem")
            return nil
        }

        // Set the title metadata
        let titleMetadata = AVMutableMetadataItem()
        titleMetadata.identifier = .commonIdentifierTitle
        titleMetadata.value = title as NSString
        titleMetadata.extendedLanguageTag = "und"

        // Set the subtitle/description metadata
        let subtitleMetadata = AVMutableMetadataItem()
        subtitleMetadata.identifier = .iTunesMetadataTrackSubTitle
        subtitleMetadata.value = (subtitle ?? "") as NSString // Empty string for no subtitle
        subtitleMetadata.extendedLanguageTag = "und"

        item.externalMetadata = [titleMetadata, subtitleMetadata]
        item.audioTimePitchAlgorithm = .spectral

        // Setup streaming buffering
        item.preferredForwardBufferDuration = TimeInterval(600) // 10 minutes
        item.canUseNetworkResourcesForLiveStreamingWhilePaused = true // Allow buffering while paused

        return item
    }

    public func updatePlaybackStatus(
        mediaSourceID: String,
        audioStreamIndex: String,
        subtitleStreamIndex: String?,
        playbackPosition: Int,
        playSessionID: String,
        userSessionID: String,
        playbackStatus: PlaybackStatus,
        accessToken: String
    ) async throws(JellyfinNetworkErrors) {
        struct PlaybackStatusStats: Encodable {
            let itemID: String
            let mediaSourceID: String
            let audioStreamIndex: String
            let subtitleStreamIndex: String
            let positionTicks: Int
            let playSessionID: String
            let userSessionID: String
            let isPaused: Bool

            enum CodingKeys: String, CodingKey {
                case itemID = "ItemId"
                case mediaSourceID = "MediaSourceId"
                case audioStreamIndex = "AudioStreamIndex"
                case subtitleStreamIndex = "SubtitleStreamIndex"
                case positionTicks = "PositionTicks"
                case playSessionID = "PlaySessionId"
                case userSessionID = "SessionId"
                case isPaused = "IsPaused"
            }
        }
        struct EmptyResponse: Decodable {}

        var isPaused = false
        let path: String
        switch playbackStatus {
        case .play:
            path = "Sessions/Playing"
        case .stop:
            path = "Sessions/Playing/Stopped"
        case .progressed:
            path = "Sessions/Playing/Progress"
        case .paused:
            path = "Sessions/Playing/Progress"
            isPaused = true
        }

        let stats: PlaybackStatusStats = PlaybackStatusStats(
            itemID: mediaSourceID,
            mediaSourceID: mediaSourceID,
            audioStreamIndex: audioStreamIndex,
            subtitleStreamIndex: subtitleStreamIndex ?? "-1",
            positionTicks: playbackPosition,
            playSessionID: playSessionID,
            userSessionID: userSessionID,
            isPaused: isPaused,
        )

        do {
            let _: EmptyResponse = try await network.request(
                verb: .post,
                path: path,
                headers: ["X-MediaBrowser-Token": accessToken],
                urlParams: nil,
                body: stats
            )
        } catch { throw JellyfinNetworkErrors.playbackUpdateFailed(error) }
    }

    public func getRecentlyAdded(
        contentType: RecentlyAddedMediaType,
        accessToken: String
    ) async throws(AdvancedNetworkErrors) -> [MediaStorage] {
        var params: [URLQueryItem] = [
            URLQueryItem(name: "limit", value: "\(25)"),
            URLQueryItem(name: "fields", value: "ParentId")
        ]

        switch contentType {
        case .all:
            break
        case .movie:
            params.append(URLQueryItem(name: "includeItemTypes", value: "Movie"))
        case .tv:
            params.append(URLQueryItem(name: "includeItemTypes", value: "Series"))
        }

        do {
            let media: [MediaStorage] = try await network.request(
                verb: .get,
                path: "/Items/Latest",
                headers: ["X-MediaBrowser-Token": accessToken],
                urlParams: params,
                body: nil
            )
            return media
        }
        catch { throw AdvancedNetworkErrors.failedRecentlyAdded(error) }
    }

    public func getUpNext(accessToken: String) async throws(AdvancedNetworkErrors) -> [MediaStorage] {
        struct Root: Decodable {
            let Items: [MediaStorage]
        }

        let params: [URLQueryItem] = [ URLQueryItem(name: "fields", value: "ParentId") ]

        do {
            let root: Root = try await network.request(
                verb: .get,
                path: "/Shows/NextUp",
                headers: ["X-MediaBrowser-Token": accessToken],
                urlParams: params,
                body: nil
            )
            return root.Items
        }
        catch { throw AdvancedNetworkErrors.failedRecentlyAdded(error) }
    }

    public func getUserImageURL(userID: String) -> URL? {
        let params: [URLQueryItem] = [
            URLQueryItem(name: "userID", value: userID)
        ]

        return network.buildURL(path: "/UserImage", urlParams: params)
    }

    public func loadSpecialFeatures(
        mediaID: String,
        accessToken: String,
        priority: RequestPriority
    ) async throws(AdvancedNetworkErrors) -> [SpecialFeature] {
        do {
            return try await network.request(
                verb: .get,
                path: "/Items/\(mediaID)/SpecialFeatures",
                headers: ["X-MediaBrowser-Token": accessToken],
                urlParams: nil,
                body: nil,
                priority: priority
            )
        } catch { throw AdvancedNetworkErrors.failedSpecialFeatures(error) }
    }

    public func logoutUser(accessToken: String) async {
        let _: String? = try? await network.request(
            verb: .post,
            path: "/Sessions/Logout",
            headers: ["X-MediaBrowser-Token": accessToken],
            urlParams: nil,
            body: nil
        )
    }
}

/// Denotes playback status of a player
public enum PlaybackStatus {
    /// The player is currently playing
    case play
    /// The player is currently stopped and will not resume
    case stop
    /// The player has made some progress
    case progressed
    /// The player is temporarily paused
    case paused
}
