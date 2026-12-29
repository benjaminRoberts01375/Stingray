//
//  JellyfinModel.swift
//  Stingray
//
//  Created by Ben Roberts on 11/13/25.
//

import AVKit
import UIKit

/// A harness for authenticating with quick connect
public final class JellyfinQuickConnectModel {
    /// Network used to connect to jellyfin
    private var networkAPI: JellyfinAdvancedNetwork
    /// The URL of the jellyfin server
    public var serviceURL: URL
    /// The secret after quick connect is initialted
    private var quickConnectSecret: String?

    /// Create a `JellyfinQuickConnectModel` based on URL
    /// - Parameters:
    ///   - url: The URL of the jellyfin server
    public init(url: URL) {
        self.serviceURL = url
        self.networkAPI = JellyfinAdvancedNetwork(network: JellyfinBasicNetwork(address: url))
    }

    /// Check if quick connect is enabled on the server
    /// - Returns: A bool if quick connect is enabled or not
    /// - Throws: Throws when unable to check if Quick Connect is enabled due to network issues
    public func getQuickConnectEnabled() async throws(QuickConnectErrors) -> Bool {
        do { return try await networkAPI.quickConnectAvailable() }
        catch { throw QuickConnectErrors.isEnabled(error) }
    }

    /// Get the quick connect code and the secret for verification
    /// - Returns: The quick connect code a user has to enter
    /// - Throws: Only throws when Stingray is unable to obtain a Quick Connect code due to network issues
    public func getQuickConnectCodes() async throws(QuickConnectErrors) -> String {
        do {
            let (code, secret) = try await networkAPI.getQuickConnectCodes()
            quickConnectSecret = secret
            return code
        }
        catch { throw QuickConnectErrors.quickConnectCodesFailed(error) }
    }

    /// Checks the quick connect authentication state, returns a secret if authenticated
    /// The secret can be used to log the user in
    /// - Returns: The secret if the session authenticated, nil if authentication is still pending
    /// - Throws: Only throws when Stingray is unable to verify the user entered the Quick Connect code due to network issues
    public func getQuickConnectSecret() async throws(QuickConnectErrors) -> String? {
        guard let quickConnectSecret else {
            Log.error("Could get load quick connect secret - make sure to call getQuickConnectCodes() first")
            return nil
        }
        do {
            let authenticated = try await self.networkAPI.quickConnectAuthenticated(secret: quickConnectSecret)
            return authenticated ? quickConnectSecret : nil
        }
        catch let err as RError { throw .statusFailedtoFetch(err) }
    }
}

/// A harness for connecting to Jellyfin.
@MainActor
@Observable
public final class JellyfinModel: SystemInfoProviding, LibraryProviding, PlayerProviding, UserProviding, MediaProviding,
                                  MediaImageProviding, RecommendationProviding {
    /// Network used to connect to Jellyfin
    public var networkAPI: AdvancedNetworkProtocol
    /// Status for downloading the library.
    public var libraryStatus: LibraryStatus
    /// Status for downloading people from the server
    public var peopleStatus: PeopleStatus

    public var usersName: String
    public var userID: String
    public var sessionID: String
    public var accessToken: String
    public var serverName: String?
    public var serverID: String
    public var serverVersion: String?
    public var serviceURL: URL
    public var playerProgress: PlayerProtocol?

    /// Create a `JellyfinModel` based on known data.
    /// - Parameters:
    ///   - userDisplayName: Name of the user.
    ///   - userID: Server ID of the user.
    ///   - serviceID: ID of the server.
    ///   - accessToken: Access token.
    ///   - sessionID: Validated session identifier.
    ///   - serviceURL: Base URL to the Jellyfin service.
    ///   - flattenFolders: Should media in sub-folders be pulled up into their library
    ///   - hiddenLibraryIDs: Libraries the user has hidden, which are loaded after the rest
    public init(
        userDisplayName: String,
        userID: String,
        serviceID: String,
        accessToken: String,
        sessionID: String,
        serviceURL: URL,
        flattenFolders: Bool,
        hiddenLibraryIDs: [String]
    ) {
        // APIs
        let network = JellyfinAdvancedNetwork(network: JellyfinBasicNetwork(address: serviceURL))
        self.networkAPI = network

        // Misc properties
        self.libraryStatus = .loading
        self.peopleStatus = .loading
        self.usersName = userDisplayName
        self.userID = userID
        self.serverID = serviceID
        self.accessToken = accessToken
        self.sessionID = sessionID
        self.serviceURL = serviceURL
        Task {
            do {
                let (serverVersion, serverName) = try await network.getServerVersion(accessToken: self.accessToken)
                self.serverVersion = serverVersion
                self.serverName = serverName
            }
            catch let error as RError {
                self.serverVersion = nil
                self.serverName = nil
                Log.error("Failed to get server version: \(error.localizedDescription)")
                self.libraryStatus = .complete([], [StreamingServiceErrors.serverVersionFailed(error)])
                return
            }
            catch let error {
                Log.error("Failed to get server version: \(error.localizedDescription)")
                self.libraryStatus = .complete([], [StreamingServiceErrors.serverVersionFailed(nil)])
                return
            }
            await self.retrieveLibraries(flatten: flattenFolders, hiddenLibraryIDs: hiddenLibraryIDs)
        }
    }

    /// Create a `JellyfinModel` based on fetched data.
    /// - Parameters:
    ///   - response: Fetched data.
    ///   - serviceURL: Base URL.
    ///   - flattenFolders: Should media in sub-folders be pulled up into their library
    ///   - hiddenLibraryIDs: Libraries the user has hidden, which are loaded after the rest
    ///   - network: How to reach out to Jellyfin
    public init(
        response: APILoginResponse,
        serviceURL: URL,
        flattenFolders: Bool,
        hiddenLibraryIDs: [String],
        network: any AdvancedNetworkProtocol
    ) {
        // APIs
        self.networkAPI = network

        // Properties
        self.usersName = response.userName
        self.userID = response.userId
        self.sessionID = response.sessionId
        self.accessToken = response.accessToken
        self.serverID = response.serverId
        self.libraryStatus = .loading
        self.peopleStatus = .loading
        self.serviceURL = serviceURL
        self.serverVersion = response.serverVersion

        Task { await self.retrieveLibraries(flatten: flattenFolders, hiddenLibraryIDs: hiddenLibraryIDs) }
    }

    /// Log into a Jellyfin server.
    /// - Parameters:
    ///   - url: Base URL.
    ///   - username: Signin username.
    ///   - password: Signin password.
    ///   - userModel: User storage to load the user from
    ///   - settingsModel: Settings model to write updated settings to
    /// - Returns: The configured Jellyfin model.
    public static func login(
        url: URL,
        username: String,
        password: String,
        userModel: UserModelProtocol,
        settingsModel: SettingsModel
    ) async throws(AccountErrors) -> (JellyfinModel, User) {
        let networkAPI = JellyfinAdvancedNetwork(network: JellyfinBasicNetwork(address: url))
        let response: APILoginResponse

        do { response = try await networkAPI.login(username: username, password: password) }
        catch { throw AccountErrors.loginFailed(error) }

        return Self.baseLogin(
            userModel: userModel,
            settingsModel: settingsModel,
            response: response,
            url: url,
            network: networkAPI
        )
    }

    /// Log into a Jellyfin server using the quick connect feature
    /// - Parameters:
    ///   - url: Base URL.
    ///   - quickConnectSecret: The quick connect secret retrieved by the server
    ///   - userModel: User storage to load the user from
    ///   - settingsModel: Settings model to write updated settings to
    /// - Returns: The configured Jellyfin model.
    public static func login(
        url: URL,
        quickConnectSecret: String,
        userModel: UserModelProtocol,
        settingsModel: SettingsModel
    ) async throws(QuickConnectErrors) -> (JellyfinModel, User) {
        let networkAPI = JellyfinAdvancedNetwork(network: JellyfinBasicNetwork(address: url))
        let response: APILoginResponse

        do { response = try await networkAPI.login(quickConnectSecret: quickConnectSecret) }
        catch { throw QuickConnectErrors.loginFailed(error) }

        return Self.baseLogin(
            userModel: userModel,
            settingsModel: settingsModel,
            response: response,
            url: url,
            network: networkAPI
        )
    }

    /// Handles the business logic of setting up new/existing users
    /// - Parameters:
    ///   - userModel: Location to store the user
    ///   - settingsModel: Settings to sync to the newly active user
    ///   - response: Server response for this user
    ///   - url: Location of the server
    /// - Returns: Setup login instance
    private static func baseLogin(
        userModel: UserModelProtocol,
        settingsModel: SettingsModel,
        response: APILoginResponse,
        url: URL,
        network: any AdvancedNetworkProtocol
    ) -> (JellyfinModel, User) {
        let workingUser: User
        if let existingUser = userModel.getUser(id: response.userId) { // User already exists, just update access
            existingUser.serviceType = .Jellyfin(UserJellyfin(accessToken: response.accessToken, sessionID: response.sessionId))
            existingUser.serviceURL = url
            existingUser.serviceID = response.serverId
            workingUser = existingUser
        }
        else { // User doesn't exist, setup from scratch
            let newUser = userModel.createUser(
                serviceURL: url,
                serviceType: .Jellyfin(
                    UserJellyfin(accessToken: response.accessToken, sessionID: response.sessionId)
                ),
                serviceID: response.serverId,
                id: response.userId,
                displayName: response.userName
            )

            userModel.activeUser = newUser
            workingUser = newUser
        }
        // Settings read and write through whichever user they're pointed at, so they have to follow the login
        settingsModel.switchUser(to: workingUser)
        // Sync the theme cache to the newly active user so we don't keep showing the previous user's theme
        settingsModel.themeDark = workingUser.darkTheme
        settingsModel.themeLight = workingUser.lightTheme
        return (
            JellyfinModel(
                response: response,
                serviceURL: url,
                flattenFolders: workingUser.flattenFolders,
                hiddenLibraryIDs: workingUser.hiddenLibraryIDs,
                network: network
            ),
            workingUser
        )
    }

    public func logout() async {
        await self.networkAPI.logoutUser(accessToken: self.accessToken)
    }

    public func retrieveLibraries(flatten: Bool, hiddenLibraryIDs: [String]) async {
        // Get all libraries. They'll be empty for now
        let libraries: [LibraryModel]
        do {
            libraries = try await networkAPI.getLibraries(
                accessToken: self.accessToken,
                userID: self.userID
            )
        }
        catch let error as RError {
            let wrappedError = StreamingServiceErrors.librarySetupFailed(error)
            self.libraryStatus = .complete([], [wrappedError])
            Log.warning("Failed to get libraries: \(wrappedError.rDescription())")
            return
        }

        if libraries.isEmpty {
            self.libraryStatus = .complete([], [])
            return
        }

        self.libraryStatus = .partial(libraries, [])

        // Fully load visible libraries before starting on hidden ones so the UI loads faster
        let batchSize = 100
        Log.debug("Fetching priority media...")
        await self.fetchMedia(for: libraries.filter { !hiddenLibraryIDs.contains($0.id) }, batchSize: batchSize, flatten: flatten)
        Log.debug("Fetching people...")
        await self.retrievePeople()
        Log.debug("Fetching secondary media if available...")
        await self.fetchMedia(for: libraries.filter { hiddenLibraryIDs.contains($0.id) }, batchSize: batchSize, flatten: flatten)
        self.libraryStatus = .complete(libraries, [])
    }

    /// Page in media for a set of groups, along with any sub-folders and collections found inside them.
    /// Each group's first page reports how much media it holds, so the rest of its pages can be requested up front.
    /// - Parameters:
    ///   - groups: Groups to fill with media. Their media should already be `.waiting`.
    ///   - batchSize: Number of items to request per page.
    ///   - flatten: Should media in sub-folders remain in sub-folders
    private func fetchMedia(for groups: [any GroupMetadataProtocol], batchSize: Int, flatten: Bool) async {
        var groups = groups
        // A single page to request for a group
        struct PageRequest {
            // Group the page belongs to
            let group: any GroupMetadataProtocol
            // Which page of the group to request
            let page: Int
            // How many times this page has already failed and been requested again
            var retries = 0
        }
        // Times a failed page is requested again before it's reported as missing
        let maxRetries = 3

        enum PageContent {
            case success(MediaPage)
            case error(RError)
        }

        // Every group starts with its first page. The rest are queued once we know how many there are
        let requests = groups.map { PageRequest(group: $0, page: 0) }.makeAppendableIterator()
        await withTaskGroup(of: (PageRequest, PageContent).self) { taskGroup in
            var requestsInFlight = 0

            // Start queued requests until all are in flight
            @MainActor func startRequests() {
                let mediaTypes: [MediaStorage.MediaType] =
                [.movie, .tvShow, .homeVideo, .collection] + (flatten ? [] : [.subFolder])
                while requestsInFlight < self.networkAPI.maxNetworkConnections, let request = requests.next() {
                    let parentID = request.group.id
                    requestsInFlight += 1
                    taskGroup.addTask {
                        // Give whatever went wrong a moment to clear up before trying again
                        if request.retries > 0 { try? await Task.sleep(for: .seconds(request.retries)) }
                        do {
                            return (
                                request,
                                PageContent.success(
                                    try await self.networkAPI.getMedia(
                                        accessToken: self.accessToken,
                                        parentID: parentID,
                                        index: request.page * batchSize,
                                        count: batchSize,
                                        sortOrder: .ascending,
                                        sortBy: .sortName,
                                        mediaTypes: mediaTypes,
                                        recursive: flatten
                                    )
                                )
                            )
                        }
                        catch let error as RError { return (request, PageContent.error(LibraryErrors.gettingLibraries(error))) }
                        catch { return (request, PageContent.error(LibraryErrors.unknown(error.localizedDescription))) }
                    }
                }
            }

            startRequests()
            for await (request, content) in taskGroup {
                requestsInFlight -= 1
                let group = request.group
                switch content {
                case .error(let error) where request.retries < maxRetries:
                    // A dropped request usually recovers, so try the page again before showing an error
                    Log.warning(
                        "Failed to get page \(request.page) of group \(group.id), " +
                        "retry \(request.retries + 1) of \(maxRetries): " +
                        error.rDescription()
                    )
                    var retry = request
                    retry.retries += 1
                    requests.append(retry)
                case .error(let error):
                    Log.warning("Failed to get page \(request.page) of group \(group.id): \(error.rDescription())")
                    // Keep whatever media already arrived, and note what's missing
                    switch group.media {
                    case .unloaded, .loading:
                        group.media = .complete([], [error]) // Only used on page 1 where we figure out the lib size
                    case .partial(let items, let errors): group.media = .partial(items, errors + [error])
                    case .complete(let items, let errors): group.media = .complete(items, errors + [error])
                    }
                case .success(let page):
                    self.append(page.items, to: group)
                    if request.page == 0 {
                        // `append` skips blank pages, so an empty group has to be marked as having loaded here
                        if page.items.isEmpty { group.media = .partial([], []) }
                        let pageCount = (page.totalCount + batchSize - 1) / batchSize
                        for remainingPage in stride(from: 1, to: pageCount, by: 1) {
                            requests.append(PageRequest(group: group, page: remainingPage))
                        }
                    }
                    // Sub-folders and collections hold media of their own. Track them so they're also completed once
                    // everything's in
                    for media in page.items {
                        switch media {
                        case .subFolder(let subGroup as any GroupMetadataProtocol),
                                .collection(let subGroup as any GroupMetadataProtocol),
                                .library(let subGroup as any GroupMetadataProtocol):
                            groups.append(subGroup)
                            requests.append(PageRequest(group: subGroup, page: 0))
                        case .error, .example, .homeVideo, .movie, .tvShow: break
                        }
                    }
                }
                startRequests() // Queue may have grown, so top back up
            }
        }

        // Every page has been requested, so whatever each group holds is all it's going to get
        for group in groups {
            // Groups that failed their first page are already complete
            if case .partial(let items, let errors) = group.media { group.media = .complete(items, errors) }
        }
    }

    /// Add a freshly fetched page of media to a library, keeping its filter options up to date.
    /// - Parameters:
    ///   - newMedia: Page of media from the server.
    ///   - group: Group to add media to
    private func append(_ newMedia: [MediaStorage], to group: any GroupMetadataProtocol) {
        if newMedia.isEmpty { return } // Don't update the UI with blank media
        switch group.media {
        case .unloaded, .loading: group.media = .partial(newMedia, [])
        case .partial(var existingItems, let errors): // Keeps any errors from other pages that failed
            group.media = .loading // Micro optimizing >:D
            existingItems.append(contentsOf: newMedia)
            group.media = .partial(existingItems, errors)
        case .complete(var existingItems, let errors): // Keeps any errors from other pages that failed
            group.media = .loading // Micro optimizing >:D
            existingItems.append(contentsOf: newMedia)
            group.media = .complete(existingItems, errors)
        }
        group.genres.formUnion(newMedia.flatMap { $0.genres ?? [] })
        group.maturity.formUnion(newMedia.flatMap { media -> Set<String> in
            // Individual media carry a single rating, while sub-folders have already gathered the ratings of their contents
            let maturity: Set<String?>
            switch media {
            case .movie(let movie), .example(let movie): maturity = [movie.maturity]
            case .tvShow(let tvShow): maturity = [tvShow.maturity]
            case .homeVideo(let homeVideo): maturity = [homeVideo.maturity]
            case .subFolder(let subfolder): maturity = Set(subfolder.maturity)
            case .collection(let collection): maturity = Set(collection.maturity)
            case .library(let library): maturity = Set(library.maturity)
            case .error: maturity = [nil]
            }
            return Set(maturity.map { maturity in
                guard let maturity, maturity != "NR", maturity != "Unknown"
                        else { return "Not Rated" }
                return maturity
            })
        })
    }

    public func retrieveRecentlyAdded(_ contentType: RecentlyAddedMediaType) async -> [MediaStorage] {
        do { return try await networkAPI.getRecentlyAdded(contentType: contentType, accessToken: accessToken) }
        catch { return [] }
    }

    public func retrieveUpNext() async -> [MediaStorage] {
        do { return try await networkAPI.getUpNext(accessToken: accessToken) }
        catch {
            Log.warning("Up next failed: \(error.rDescription())")
            return []
        }
    }

    public func resync(library: any LibraryProtocol, flatten: Bool) async {
        // Overlapping syncs would append into the same library twice
        guard case .complete(let libraries, let errors) = self.libraryStatus, errors.isEmpty
        else {
            Log.warning("Skipping reload of \"\(library.title)\" since libraries are still syncing")
            return
        }
        Log.info("Reloading the library \"\(library.title)\"...")
        self.libraryStatus = .partial(libraries, [])
        // Dump all the existing media
        library.media = .loading
        library.genres = Set()
        library.maturity = Set()

        // A bit more aggressive than retrieveLibraries since there'll be fewer requests
        await self.fetchMedia(for: [library], batchSize: 200, flatten: flatten)

        // Only finish if nothing else (ex. a full retrieveLibraries) replaced the libraries in the meantime
        if case .partial(let current, _) = self.libraryStatus, current.elementsEqual(libraries, by: ===) {
            self.libraryStatus = .complete(libraries, [])
        }
    }

    public func lookup(mediaID: String, parentID: String?) -> MediaLookupStatus {
        let libraries: [LibraryModel]
        switch self.libraryStatus {
        case .partial(let libs, _), .complete(let libs, _): libraries = libs
        default: return .temporarilyNotFound
        }

        // Check the parent library first (most likely location)
        if let parentID = parentID,
           let parentLibrary = libraries.first(where: { $0.id == parentID }) {
            let allMedia: [MediaStorage]?
            switch parentLibrary.media {
            case .partial(let media, _), .complete(let media, _): allMedia = media
            default: allMedia = nil
            }

            if let allMedia = allMedia,
               let found = Self.find(mediaID: mediaID, in: allMedia) {
                return .found(found)
            }
        }

        // Fallback: search the remaining libraries, skipping the parent already checked above
        for library in libraries where library.id != parentID {
            if mediaID == library.id { return .found(.library(library)) }
            let allMedia: [MediaStorage]?
            switch library.media {
            case .partial(let media, _), .complete(let media, _): allMedia = media
            default: allMedia = nil
            }

            if let allMedia = allMedia,
               let found = Self.find(mediaID: mediaID, in: allMedia) {
                return .found(found)
            }
        }
        switch self.libraryStatus {
        case .complete: return .notFound
        default: return .temporarilyNotFound
        }
    }

    /// Search for media by ID, descending into sub-folders and collections.
    /// - Parameters:
    ///   - mediaID: Media ID to search for.
    ///   - media: Media to search through.
    /// - Returns: The matching media, if found.
    private static func find(mediaID: String, in media: [MediaStorage]) -> MediaStorage? {
        for item in media {
            if item.id == mediaID { return item }
            let groupMedia: MediaStatus
            switch item {
            case .subFolder(let subFolder): groupMedia = subFolder.media
            case .collection(let collection): groupMedia = collection.media
            case .library(let library): groupMedia = library.media
            case .error, .example, .homeVideo, .movie, .tvShow: continue
            }
            switch groupMedia {
            case .partial(let contents, _), .complete(let contents, _):
                if let found = find(mediaID: mediaID, in: contents) { return found }
            case .unloaded, .loading: break
            }
        }
        return nil
    }

    public func retrievePeople() async {
        enum PageContent {
            case success([MediaPerson])
            case error(RError)
        }

        let groupSize = 200

        await withTaskGroup(of: PageContent.self) { taskGroup in
            var requestsInFlight = 0
            var currentIndex = 0
            var consecutiveFailures = 0

            @MainActor func startRequests() {
                while requestsInFlight < self.networkAPI.maxNetworkConnections {
                    // Don't create new requests if we're already wrapping up
                    // This is what ends the cycle of syncing
                    if case .complete = peopleStatus { return }

                    requestsInFlight += 1
                    let index = currentIndex // Making sure we don't skip the first page
                    currentIndex += groupSize
                    taskGroup.addTask {
                        do throws(LibraryErrors) {
                            return .success(
                                try await self.networkAPI.getPeople(accessToken: self.accessToken, index: index, count: groupSize)
                            )
                        }
                        catch { return PageContent.error(error) } // Already describes the failed page
                    }
                }
            }

            startRequests() // Start your engines!
            for await request in taskGroup { // Keep looping until we can't loop no more
                requestsInFlight -= 1
                switch request {
                case .error(let error):
                    Log.warning("Failed to get people: \(error.rDescription())")
                    consecutiveFailures += 1
                    let failSafe = consecutiveFailures > 4
                    if failSafe { Log.error("Failing safe against runaway People requests") }
                    switch peopleStatus {
                    case .unloaded, .loading: self.peopleStatus = failSafe ? .complete([], [error]) : .partial([], [error])
                    case .partial(let existingPeople, let errors):
                        self.peopleStatus = failSafe ?
                            .complete(existingPeople, errors + [error]) :
                            .partial(existingPeople, errors + [error])
                    case .complete(let existingPeople, let errors):
                        self.peopleStatus = .complete(existingPeople, errors + [error])
                    }
                case .success(let people):
                    consecutiveFailures = 0
                    switch self.peopleStatus {
                    case .unloaded, .loading:
                        self.peopleStatus = people.count < groupSize ?
                            .complete(Array(Set(people)), []) : .partial(Array(Set(people)), [])
                    case .partial(let existingPeople, let errors):
                        // Pages can overlap, so merge through a set to keep each person once
                        let merged = Array(Set(existingPeople).union(people))
                        self.peopleStatus = people.count < groupSize ? .complete(merged, errors) : .partial(merged, errors)
                    case .complete(let existingPeople, let errors):
                        self.peopleStatus = .complete(Array(Set(existingPeople).union(people)), errors)
                    }
                }
                startRequests()
            }
        }
    }

    public func lookup(personID: String) -> PersonLookupStatus {
        Log.info("Looking for person: \(personID)")
        switch self.peopleStatus {
        case .unloaded, .loading: return .temporarilyNotFound
        case .partial(let people, _):
            if let foundPerson = people.first(where: { $0.id == personID }) {
                Log.info("Found person: \(personID) - \(foundPerson.name)")
                return .found(foundPerson)
            }
            Log.info("Not yet found person: \(personID)")
            return .temporarilyNotFound
        case .complete(let people, _):
            if let foundPerson = people.first(where: { $0.id == personID }) {
                return .found(foundPerson)
            }
            Log.warning("Could not find person: \(personID)")
            return .notFound
        }
    }

    public func getImageURL(imageType: MediaImageType, mediaID: String, width: Int) -> URL? {
        return networkAPI.getMediaImageURL(accessToken: accessToken, imageType: imageType, mediaID: mediaID, width: width)
    }

    public func getChapterImageURL(mediaID: String, chapterIndex: Int) -> URL? {
        return self.networkAPI.getMediaChapterImageURL(mediaID: mediaID, chapterIndex: chapterIndex)
    }

    public func getExtraMediaData(for media: any SpecialFeaturesProtocol & MediaMetadataProtocol, priority: RequestPriority) {
        if let show = media as? any TVShowProtocol { // Episodes
            switch show.seasons {
            case .unloaded, .error: // A failed load is worth retrying, ex. when the show is opened again
                show.loadSeasons(.loading)
                Task(priority: priority == .high ? .high : nil) {
                    do {
                        show.loadSeasons(
                            .complete(try await self.networkAPI.getSeasonMedia(
                                accessToken: self.accessToken,
                                showID: media.id,
                                priority: .high
                            ))
                        )
                    }
                    catch let error as RError {
                        Log.warning("Failed to load seasons: \(LibraryErrors.gettingSeasons(error, media.id).rDescription())")
                        show.loadSeasons(.error(error))
                        return
                    }
                    catch {
                        Log.warning(
                            "Failed to generate correct error for failed seasons load: " +
                            LibraryErrors.gettingSeasons(nil, media.id).rDescription()
                        )
                        show.loadSeasons(.error(MediaError.unknownSeasonError(error)))
                        return
                    }
                }
            case .loading, .complete: break
            }
        }
        Task(priority: priority == .high ? .high : nil) { // Special features
            switch media.specialFeatures {
            case .unloaded:
                media.specialFeatures = .loading
                do {
                    media.specialFeatures = .complete(SpecialFeature.formatAndGroup(
                        try await self.networkAPI.loadSpecialFeatures(
                            mediaID: media.id,
                            accessToken: self.accessToken,
                            priority: .high
                        )
                    ))
                }
                catch let error as RError {
                    media.specialFeatures = .error(error)
                    Log.warning(
                        "Failed to load special features: " +
                        LibraryErrors.specialFeaturesFailed(error, media.title).rDescription()
                    )
                }
                catch {
                    Log.warning(
                        "Failed to generate correct error for failed special features load: " +
                        LibraryErrors.specialFeaturesFailed(nil, media.title).rDescription()
                    )
                }
            case .loading, .complete, .error: break
            }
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
    ) {
        // A session that's still running is being replaced. End it so its progress loop stops and the server hears it's over
        self.playbackEnd()

        let sessionID = UUID().uuidString
        guard let videoStream = mediaSource.videoStreams.first(where: { $0.id == videoID })
                else {
            Log.error("No video streams available for \(mediaSource.name) - \(mediaSource.id)")
            return
        }
        let bitrateBits = bitrate ?? videoStream.bitrate

        guard let playerItem = networkAPI.getStreamingContent(
            accessToken: accessToken,
            contentID: mediaSource.id,
            bitrate: bitrateBits,
            subtitleID: subtitleID,
            audioID: audioID,
            videoID: videoID,
            sessionID: sessionID,
            title: title,
            subtitle: subtitle
        )
                else {
            Log.error("Failed to generate a player item for \(mediaSource.name) - \(mediaSource.id)")
            return
        }
        player.replaceCurrentItem(with: playerItem)

        self.playerProgress = JellyfinPlayerProgress(
            player: player,
            network: networkAPI,
            mediaSource: mediaSource,
            videoID: videoID,
            audioID: audioID,
            subtitleID: subtitleID,
            bitrate: bitrateBits,
            playbackSessionID: sessionID,
            userSessionID: self.sessionID,
            accessToken: self.accessToken
        )
        self.playerProgress?.start()
    }

    public func playbackEnd() {
        self.playerProgress?.stop()
        self.playerProgress = nil
    }

    public static func getProfileImageURL(userID: String, serviceURL: URL) -> URL? {
        let networkAPI = JellyfinAdvancedNetwork(network: JellyfinBasicNetwork(address: serviceURL))
        let url = networkAPI.getUserImageURL(userID: userID)
        Log.debug("Profile URL: \(url?.absoluteString ?? "No URL")")
        return url
    }
}

/// Describes a data structure for storing player data. Note that you must call `start()` and `stop()` manually.
public protocol PlayerProtocol {
    /// Player actively being used to watch content.
    var player: AVPlayer { get }
    /// ID for the subtitles based on the server
    var subtitleID: String? { get }
    /// ID for the audio stream based on the server
    var audioID: String { get }
    /// ID for the video stream based on the server
    var videoID: String { get }
    /// Video bitrate
    var bitrate: Int { get }
    /// Encompasing media source that contains the actual data
    var mediaSource: any MediaSourceProtocol { get }

    /// Streaming is beginning
    func start()
    /// Streaming has permanently ended for this session
    func stop()
}

/// Tracks the playback status of Jellyfin content.
public final class JellyfinPlayerProgress: PlayerProtocol {
    public var player: AVPlayer
    /// Network to use for communicating to Jellyfin.
    private let network: any AdvancedNetworkProtocol
    /// Background loop that periodically reports playback progress to Jellyfin, off the main thread.
    private var playerProgressTask: Task<Void, Never>?
    public var mediaSource: any MediaSourceProtocol
    public let videoID: String
    public let bitrate: Int
    public let audioID: String
    public let subtitleID: String?
    /// Unique ID for playback. If settings are changed, a new ID is needed.
    private let playbackSessionID: String
    /// Server provided identifier for the session.
    private let userSessionID: String
    /// API access token.
    private let accessToken: String

    /// Coordinates video playback with the Jellyfin server
    /// - Parameters:
    ///   - player: Player playing media
    ///   - network: Network connection to the Jellyfin server
    ///   - mediaSource: Media source playing
    ///   - videoID: Video source playing
    ///   - audioID: Audio source playing
    ///   - subtitleID: Subtitles being used (if at all)
    ///   - bitrate: Playback bitrate
    ///   - playbackSessionID: Unique ID for the current stream
    ///   - userSessionID: Unique user ID
    ///   - accessToken: Jellyfin access token
    public init(
        player: AVPlayer,
        network: any AdvancedNetworkProtocol,
        mediaSource: any MediaSourceProtocol,
        videoID: String,
        audioID: String,
        subtitleID: String?,
        bitrate: Int,
        playbackSessionID: String,
        userSessionID: String,
        accessToken: String
    ) {
        self.player = player
        self.network = network
        self.mediaSource = mediaSource
        self.videoID = videoID
        self.bitrate = bitrate
        self.audioID = audioID
        self.subtitleID = subtitleID
        self.playerProgressTask = nil
        self.playbackSessionID = playbackSessionID
        self.userSessionID = userSessionID
        self.accessToken = accessToken
        let playbackPos = TimeInterval(self.player.currentTime().seconds).ticks
        Task {
            try? await self.network.updatePlaybackStatus(
                mediaSourceID: self.mediaSource.id,
                audioStreamIndex: self.audioID,
                subtitleStreamIndex: self.subtitleID,
                playbackPosition: playbackPos,
                playSessionID: self.playbackSessionID,
                userSessionID: self.userSessionID,
                playbackStatus: .play,
                accessToken: self.accessToken
            )
        }
    }

    deinit { self.playerProgressTask?.cancel() }

    public func start() {
        // Run the progress loop off the main thread so periodic reporting never hitches the UI.
        self.playerProgressTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self = self
                        else { return }

                let playbackStatus: PlaybackStatus
                switch self.player.timeControlStatus {
                case .playing: playbackStatus = .progressed
                default: playbackStatus = .paused
                }

                let playbackPos = TimeInterval(self.player.currentTime().seconds).ticks
                try? await self.network.updatePlaybackStatus(
                    mediaSourceID: self.mediaSource.id,
                    audioStreamIndex: self.audioID,
                    subtitleStreamIndex: self.subtitleID,
                    playbackPosition: playbackPos,
                    playSessionID: self.playbackSessionID,
                    userSessionID: self.userSessionID,
                    playbackStatus: playbackStatus,
                    accessToken: self.accessToken
                )
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    public func stop() {
        let playbackTicks = TimeInterval(self.player.currentTime().seconds).ticks
        self.playerProgressTask?.cancel()
        self.mediaSource.startPoint = TimeInterval(ticks: playbackTicks)
        Task {
            try? await self.network.updatePlaybackStatus(
                mediaSourceID: self.mediaSource.id,
                audioStreamIndex: self.audioID,
                subtitleStreamIndex: self.subtitleID,
                playbackPosition: playbackTicks,
                playSessionID: self.playbackSessionID,
                userSessionID: self.userSessionID,
                playbackStatus: .stop,
                accessToken: self.accessToken
            )
        }
    }
}
