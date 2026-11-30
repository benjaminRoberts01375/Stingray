//
//  HomeView.swift
//  Stingray
//
//  Created by Ben Roberts on 12/9/25.
//

import SwiftUI

/// The landing tab, showing rows of recommended media followed by server and library summaries.
public struct HomeView: View {
    /// Streaming service used to source recommendations and artwork
    public let streamingService: RecommendationProviding & MediaImageProviding & SystemInfoProviding & LibraryProviding

    /// Fetched media keyed by `HomeRow.id`. Held here rather than in each row so that switching tabs doesn't refetch every row.
    @State private var dashboardCache: [String: [MediaStorage]] = [:]
    /// App navigation, forwarded to each media card
    @Binding public var navigation: NavigationPath

    public var body: some View {
        VStack(alignment: .leading) {
            DashboardRow(
                rowType: .nextUp,
                streamingService: self.streamingService,
                cache: $dashboardCache,
                navigation: $navigation
            ) {
                await self.streamingService.retrieveUpNext()
            }
            .focusSection()

            DashboardRow(
                rowType: .recentlyAdded,
                streamingService: self.streamingService,
                cache: $dashboardCache,
                navigation: $navigation
            ) {
                await self.streamingService.retrieveRecentlyAdded(.all)
            }
            .focusSection()

            DashboardRow(
                rowType: .latestMovies,
                streamingService: self.streamingService,
                cache: $dashboardCache,
                navigation: $navigation
            ) {
                await self.streamingService.retrieveRecentlyAdded(.movie)
            }
            .focusSection()

            DashboardRow(
                rowType: .latestShows,
                streamingService: self.streamingService,
                cache: $dashboardCache,
                navigation: $navigation
            ) {
                await self.streamingService.retrieveRecentlyAdded(.tv)
            }
            .focusSection()

            VStack {
                SystemInfoView(streamingService: self.streamingService)
                LibrariesInfoView(streamingService: self.streamingService)
            }
            .frame(maxWidth: .infinity)
            .padding(.top)
        }
    }
}

/// The recommendation rows shown on the home tab, in display order.
fileprivate enum HomeRow: Identifiable {
    /// Partially watched shows, and the next episode of shows the user has finished an episode of
    case nextUp
    /// Most recently added media of any type
    case recentlyAdded
    /// Most recently added movies
    case latestMovies
    /// Most recently added TV shows
    case latestShows

    /// Stable key used both for SwiftUI identity and as the `HomeView` cache key
    var id: String {
        switch self {
        case .nextUp: return "nextUp"
        case .recentlyAdded: return "recentlyAdded"
        case .latestMovies: return "latestMovies"
        case .latestShows: return "latestShows"
        }
    }

    /// User-facing row heading
    var name: LocalizedStringKey {
        switch self {
        case .nextUp: return "Next Up"
        case .recentlyAdded: return "Recently Added"
        case .latestMovies: return "Latest Movies"
        case .latestShows: return "Latest Shows"
        }
    }
}

/// A single horizontally scrolling recommendation row.
fileprivate struct DashboardRow: View {
    /// Which row this is, supplying both the heading and the cache key
    let rowType: HomeRow
    /// Streaming service used for card artwork
    let streamingService: RecommendationProviding & MediaImageProviding
    /// Shared cache owned by `HomeView`. Checked before fetching, and written to after
    @Binding var cache: [String: [MediaStorage]]
    /// App navigation, forwarded to each media card
    @Binding var navigation: NavigationPath
    /// Fetches this row's media. Only called on a cache miss
    let fetchMedia: () async -> [MediaStorage]

    /// Progress of this row's fetch
    @State private var status: DashboardRowStatus = .waiting

    @Environment(ThemeModel.self) private var theme

    var body: some View {
        VStack(alignment: .leading) {
            switch status {
            case .empty:
                EmptyView()
            default:
                Text(self.rowType.name)
                    .font(.title2.bold())
                    .foregroundStyle(self.theme.currentTheme.header1)
                    .task {
                        // Check if we already have cached data
                        if let cachedMedia = cache[self.rowType.id] {
                            status = cachedMedia.isEmpty ? .empty : .complete(cachedMedia)
                            return
                        }

                        // Only fetch if not cached
                        let response = await fetchMedia()
                        cache[self.rowType.id] = response
                        status = response.isEmpty ? .empty : .complete(response)
                    }
            }

            switch self.status {
            case .waiting, .retrieving:
                MediaNavigationLoadingPicker()
            case .complete(let newMedia):
                MediaPicker(streamingService: self.streamingService, pickerMedia: newMedia, navigation: $navigation)
            case .empty:
                EmptyView()
            }
        }
        .padding(.vertical)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Progress of a row's media fetch
    enum DashboardRowStatus {
        /// The fetch has not been kicked off yet
        case waiting
        /// The fetch is in flight
        case retrieving
        /// Media is available and ready to display
        case complete([MediaStorage])
        /// The fetch finished with nothing to show, so the whole row is hidden
        case empty
    }
}

/// A horizontal strip of media cards for one populated dashboard row.
fileprivate struct MediaPicker: View {
    /// Streaming service used for card artwork
    var streamingService: MediaImageProviding
    /// Media to lay out, in the order the server returned it
    let pickerMedia: [MediaStorage]

    /// App navigation, forwarded to each media card
    @Binding var navigation: NavigationPath

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack {
                ForEach(pickerMedia, id: \.id) { media in
                    MediaCard(media: media, streamingService: self.streamingService, navigation: $navigation)
                }
            }
        }
    }
}

/// Resolves a media ID into the matching detail view. Because libraries stream in over time, a lookup that fails now may succeed later, so
/// a miss shows a spinner until every library has finished downloading.
public struct MediaDetailLoader: View {
    /// Server ID of the media to open
    public let mediaID: String
    /// Library the media is expected to live in, checked first to avoid scanning every library
    public let parentID: String?
    /// Streaming service used to look the media up and load its artwork
    public let streamingService: MediaImageProviding & MediaProviding & PlayerProviding

    /// App navigation, forwarded to the resolved detail view
    @Binding public var navigation: NavigationPath

    public var body: some View {
        switch self.streamingService.lookup(mediaID: self.mediaID, parentID: self.parentID) {
        case .found(let foundMedia):
            switch foundMedia {
            case .tvShow(let tvShow): TVShowDetailView(
                media: tvShow,
                streamingService: self.streamingService,
                navigation: $navigation
            )
            case .movie(let movie), .example(let movie): MovieDetailView(
                media: movie,
                streamingService: self.streamingService,
                navigation: $navigation
            )
            case .homeVideo(let homeVideo):
                if let mediaSource = homeVideo.mediaSources.first {
                    HomeVideoPlayerLauncher(
                        media: homeVideo,
                        mediaSource: mediaSource,
                        streamingService: self.streamingService,
                        navigation: $navigation
                    )
                }
                else { Text(String(localized: "No home video source available")) }
            case .subFolder(let subfolder):
                MediaGroupLoader(subfolder: subfolder, streamingService: self.streamingService, navigation: $navigation)
            case .collection(let collection):
                MediaGroupLoader(subfolder: collection, streamingService: self.streamingService, navigation: $navigation)
            case .error(let error): ErrorView(error: error, summary: String(localized: "Failed to load media"))
            }
        case .temporarilyNotFound:
            ProgressView("Loading libraries...")
        case .notFound:
            Text("Media Not Found")
            Text("It may not have been compatible with Stingray")
                .foregroundStyle(.tertiary)
        }
    }
}

/// Displays all media in a group
fileprivate struct MediaGroupLoader: View {
    /// Media group to display
    let subfolder: any GroupMetadataProtocol
    /// Containing streaming service
    let streamingService: any MediaImageProviding
    /// App navigation
    @Binding var navigation: NavigationPath

    var body: some View {
        switch self.subfolder.media {
        case .waiting: ProgressView()
        case .error(let error): ErrorView(error: error, summary: String(localized: "Failed to load folder"))
        case .available(let loadedMedia), .partial(let loadedMedia, _):
            ScrollView {
                FilteredMediaGridView(
                    availableGenres: self.subfolder.genres,
                    availableMaturityRatings: self.subfolder.maturity,
                    streamingService: self.streamingService,
                    allMedia: loadedMedia,
                    navigation: $navigation
                ) {
                    if case .partial(_, let errors) = self.subfolder.media {
                        ErrorButtonView(errors: errors, summary: String(localized: "Failed to load some media"))
                    }
                }
            }
        }
    }
}

/// Display a library of a person's media
public struct PersonLoader: View {
    @Environment(ThemeModel.self) private var theme

    /// Fallback person
    public let personProxy: any MediaPersonProtocol

    /// Fully-filled in person, cached once found so it isn't searched for again
    @State private var foundPerson: (any MediaPersonProtocol)?

    /// Fully-filled in person if found, otherwise the fallback
    private var person: any MediaPersonProtocol { self.foundPerson ?? self.personProxy }

    /// Number of people synced so far, used to retry the lookup as more people arrive
    private var syncedPeopleCount: Int {
        switch self.streamingService.peopleStatus {
        case .retrieving: return 0
        case .partial(let people, _), .complete(let people, _): return people.count
        }
    }

    /// Streaming service to load media from
    public var streamingService: any LibraryProviding & MediaImageProviding
    /// App navigation
    @Binding public var navigation: NavigationPath
    /// Which role is displayed
    @State private var displayedRole: String = ""

    /// Finds all the media and roles a person played in
    private var foundMedia: LoadingStatus {
        switch self.streamingService.libraryStatus {
        case .available(let libraries), .complete(let libraries):
            var foundMedia: [MediaStorage] = []
            var roles: Set<String> = []
            for library in libraries {
                switch library.media {
                case .available(let medias), .partial(let medias, _):
                    for media in medias {
                        let appearances = media.mediaMetadata?.people.filter { $0.id == self.person.id } ?? []
                        if appearances.isEmpty { continue }
                        foundMedia.append(media)
                        // Drop blank roles and the decoder's placeholder for a missing role
                        let validRoles = appearances.map(\.role).filter { !["", "Unknown Roll"].contains($0) }
                        roles.formUnion(validRoles.map { String(localized: "\($0) in \(media.title)") })
                    }
                case .error, .waiting: break
                }
            }
            // Sorted so the array stays stable, which keeps the role cycling task from restarting
            return .found(foundMedia, roles: roles.sorted())
        case .error(let error): return .error(error)
        case .retrieving: return .searching
        }
    }
    
    /// Create a person screen
    /// - Parameters:
    ///   - personProxy: Initial person to show before the actual person can be found
    ///   - streamingService: Streaming service server to pull from
    ///   - navigation: App navigation
    public init(
        person personProxy: any MediaPersonProtocol,
        streamingService: any LibraryProviding & MediaImageProviding,
        navigation: Binding<NavigationPath>,
    ) {
        self.personProxy = personProxy
        self.streamingService = streamingService
        self._navigation = navigation
    }

    /// Tracks the search effort
    private enum LoadingStatus {
        /// Currently searching
        case searching
        /// Failed to find media
        case error(any RError)
        /// Found media, and the unique roles the person had across it
        case found([MediaStorage], roles: [String])
    }

    /// Displays a random role every few seconds until cancelled.
    /// - Parameter roles: Roles to pick from
    private func cycleRoles(_ roles: [String]) async {
        // Keep the current role if it's still valid so new libraries loading in don't cause a jump
        if !roles.contains(self.displayedRole) { self.displayedRole = roles.randomElement() ?? "" }
        if roles.count <= 1 { return } // No need to cycle through
        while true {
            do { try await Task.sleep(for: .seconds(8)) }
            catch { return } // Cancelled
            let nextRole = roles.filter { $0 != self.displayedRole }.randomElement() ?? self.displayedRole
            withAnimation { self.displayedRole = nextRole }
        }
    }

    public var body: some View {
        switch self.foundMedia {
        case .searching: ProgressView("Loading Media")
        case .error(let error): ErrorView(error: error, summary: "Failed to Load Libraries")
        case .found(let foundMedia, let roles):
            ScrollView {
                HStack {
                    PersonImageView(person: self.person, streamingService: self.streamingService)
                        .frame(width: 350, height: 600)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(self.person.name)
                            .lineLimit(1)
                            .font(.title.bold())
                            .foregroundStyle(self.theme.currentTheme.header1)
                        Menu {
                            ForEach(roles, id: \.self) { role in
                                Button { self.displayedRole = role }
                                label: {
                                    if self.displayedRole == role { Label(role, systemImage: "checkmark") }
                                    else { Text(role) }
                                }
                            }
                        }
                        label: {
                            Text(self.displayedRole)
                                .font(.title3.bold())
                                .lineLimit(1)
                                .contentTransition(.opacity)
                        }
                        .menuStyle(.button)
                        .buttonStyle(RoleButtonStyle(shapeStyle: self.theme.currentTheme.header2))
                        if let description = self.person.description {
                            ScrollableText(text: description)
                                .offset(x: -15)
                        }
                        else { Color.clear }
                        Spacer(minLength: 0)
                    }
                    .frame(width: 1000, height: 600)
                    .task(id: roles) { await self.cycleRoles(roles) }
                }
                .focusSection()
                .onChange(of: self.syncedPeopleCount, initial: true) { self.findPerson() }

                FilteredMediaGridView(
                    availableGenres: Set(foundMedia.flatMap { $0.genres ?? [] }),
                    availableMaturityRatings: Set(foundMedia.compactMap { $0.mediaMetadata?.maturity }),
                    streamingService: self.streamingService,
                    allMedia: foundMedia,
                    navigation: $navigation
                )
            }
        }
    }

    /// Look up the detailed person, skipping the search if they've already been found
    private func findPerson() {
        if self.foundPerson != nil { return }
        switch self.streamingService.lookup(personID: self.personProxy.id) {
        case .found(let person): self.foundPerson = person
        case .notFound, .temporarilyNotFound: return
        }
    }
}

/// Placeholder row shown while a dashboard row is still fetching.
fileprivate struct MediaNavigationLoadingPicker: View {
    /// Number of placeholder cards. Randomized so the skeleton doesn't imply a known result count
    private let numOfPlaceholders: Int = Int.random(in: 4..<8)
    var body: some View {
        ScrollView(.horizontal) {
            HStack {
                ForEach(0..<numOfPlaceholders, id: \.self) { index in
                    MediaNavigationLoadingCard()
                        .opacity(Double(1 - (Double(index) / Double(numOfPlaceholders))))
                }
            }
        }
    }
}

/// A single non-focusable placeholder card standing in for a media card that hasn't loaded.
public struct MediaNavigationLoadingCard: View {
    public var body: some View {
        Button { }
        label: {
            VStack {
                ZStack {
                    Color.gray.opacity(0.2)
                    ProgressView()
                }
                Text(
                    (3...5).map { _ in
                        String(repeating: "▀", count: Int.random(in: 2...5))
                    }
                        .joined(separator: " ")
                )
                .opacity(0.5)
                Spacer()
            }
            .frame(width: 200, height: 370)
        }
        .buttonStyle(.card)
        .focusable(false)
    }
}

/// A single line of build and hardware versions: Stingray, the Jellyfin server, tvOS, and the Apple TV model.
public struct SystemInfoView: View {
    /// Streaming service supplying the server's name and version
    public let streamingService: any SystemInfoProviding

    public var body: some View {
        // Display Stingray and Jellyfin server versions
        HStack(alignment: .center, spacing: 0) {
            if let stingrayVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {  // Stingray
                Text("Stingray v\(stingrayVersion)")
            }
            else { Text("Unknown Stingray Version") }
            // Jellyfin
            Text(" • " + "Jellyfin Server ")
            if let name = self.streamingService.serverName { Text("\"\(name)\" ") }
            if let version = self.streamingService.serverVersion { Text("v\(version)") }
            // tvOS version
            let osVersion = ProcessInfo.processInfo.operatingSystemVersion
            Text(" • " + "tvOS \(osVersion.majorVersion).\(osVersion.minorVersion).\(osVersion.patchVersion)")
            // Apple TV model
            Text(" • " + AppleTVCapabilities.current.hardwareModel)
        }
        .foregroundStyle(.tertiary)
    }
}

/// A single line summarizing library counts, with a spinner while libraries are still downloading.
public struct LibrariesInfoView: View {
    /// Streaming service containing libraries
    public let streamingService: LibraryProviding

    public var body: some View {
        switch self.streamingService.libraryStatus {
        case .retrieving: Text(String(localized: "Getting libraries..."))
        case .available(let libraries), .complete(let libraries):
            let mediaCounts = countMedia(libraries: libraries)
            HStack(spacing: 0) {
                if case .complete = self.streamingService.libraryStatus {
                    Text(String(localized: "Libraries: \(libraries.count)"))
                        .foregroundStyle(.tertiary)
                } else {
                    ProgressView()
                    Text(" " + String(localized: "Libraries: \(libraries.count)"))
                        .foregroundStyle(.tertiary)
                }
                ForEach(Array(mediaCounts.keys.sorted()), id: \.self) { key in
                    Text(" • " + "\(key): \((mediaCounts[key] ?? 0).formatted())")
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(height: 30)
        case .error(let rError): ErrorView(error: rError, summary: "Failed to load libraries")
        }
    }

    /// Counts all the media for each type.
    /// - Parameter libraries: Libraries to count with
    /// - Returns: Found media types and their associated counts
    public func countMedia(libraries: [LibraryModel]) -> [String : Int] {
        var counters: [String : Int] = [:]
        for library in libraries {
            switch library.media {
            case .waiting, .error: continue
            case .available(let medias), .partial(let medias, _): self.count(media: medias, into: &counters)
            }
        }
        return counters
    }
    
    /// Counts all the media provided in an array
    /// - Parameter medias: Media to count
    /// - Parameter counters: Counter dictionary to track entries with
    /// - Returns: Counts per media type
    private func count(media medias: [MediaStorage], into counters: inout [String : Int]) {
        for media in medias {
            switch media {
            case .movie: counters[String(localized: "Movies"), default: 0] += 1
            case .example: counters[String(localized: "Examples"), default: 0] += 1
            case .tvShow: counters[String(localized: "TV Shows"), default: 0] += 1
            case .homeVideo: counters[String(localized: "Home Videos"), default: 0] += 1
            case .collection: counters[String(localized: "Collections"), default: 0] += 1
            case .subFolder(let subfolder):
                switch subfolder.media {
                case .waiting, .error: break
                case .available(let media), .partial(let media, _): self.count(media: media, into: &counters)
                }
            case .error: continue
            }
        }
    }
}
