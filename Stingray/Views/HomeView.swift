//
//  HomeView.swift
//  Stingray
//
//  Created by Ben Roberts on 12/9/25.
//

import SwiftUI

/// The landing tab, showing rows of recommended media followed by server and library summaries.
public struct HomeView: View {
    /// Fetched media keyed by `HomeRow.id`. Held here rather than in each row so that switching tabs doesn't refetch every row.
    @State private var dashboardCache: [String: [MediaStorage]] = [:]

    /// App navigation, forwarded to each media card
    @Binding public var navigation: NavigationPath

    /// Streaming service used to source recommendations and artwork
    public let streamingService: RecommendationProviding & MediaImageProviding & SystemInfoProviding & LibraryProviding

    public var body: some View {
        VStack(alignment: .leading) {
            DashboardRowView(
                cache: $dashboardCache,
                navigation: $navigation,
                rowType: .nextUp,
                streamingService: self.streamingService
            ) {
                await self.streamingService.retrieveUpNext()
            }
            .focusSection()

            DashboardRowView(
                cache: $dashboardCache,
                navigation: $navigation,
                rowType: .recentlyAdded,
                streamingService: self.streamingService
            ) {
                await self.streamingService.retrieveRecentlyAdded(.all)
            }
            .focusSection()

            DashboardRowView(
                cache: $dashboardCache,
                navigation: $navigation,
                rowType: .latestMovies,
                streamingService: self.streamingService
            ) {
                await self.streamingService.retrieveRecentlyAdded(.movie)
            }
            .focusSection()

            DashboardRowView(
                cache: $dashboardCache,
                navigation: $navigation,
                rowType: .latestShows,
                streamingService: self.streamingService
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
fileprivate struct DashboardRowView: View {
    @Environment(ThemeModel.self) private var theme

    /// Progress of this row's fetch
    @State private var status: DashboardRowStatus = .waiting

    /// Shared cache owned by `HomeView`. Checked before fetching, and written to after
    @Binding var cache: [String: [MediaStorage]]
    /// App navigation, forwarded to each media card
    @Binding var navigation: NavigationPath

    /// Which row this is, supplying both the heading and the cache key
    let rowType: HomeRow
    /// Streaming service used for card artwork
    let streamingService: RecommendationProviding & MediaImageProviding
    /// Fetches this row's media. Only called on a cache miss
    let fetchMedia: () async -> [MediaStorage]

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

    var body: some View {
        VStack(alignment: .leading) {
            switch status {
            case .empty: EmptyView()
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
            case .waiting, .retrieving: MediaNavigationLoadingPickerView()
            case .complete(let newMedia):
                MediaPickerView(navigation: $navigation, streamingService: self.streamingService, pickerMedia: newMedia)
            case .empty: EmptyView()
            }
        }
        .padding(.vertical)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A horizontal strip of media cards for one populated dashboard row.
fileprivate struct MediaPickerView: View {
    /// App navigation, forwarded to each media card
    @Binding var navigation: NavigationPath

    /// Streaming service used for card artwork
    var streamingService: MediaImageProviding
    /// Media to lay out, in the order the server returned it
    let pickerMedia: [MediaStorage]

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack {
                ForEach(pickerMedia, id: \.id) { media in
                    MediaCardView(media: media, streamingService: self.streamingService, navigation: $navigation)
                }
            }
        }
    }
}

/// Resolves a media ID into the matching detail view. Because libraries stream in over time, a lookup that fails now may
/// succeed later, so a miss shows a spinner until every library has finished downloading.
public struct MediaDetailLoaderView: View {
    /// App navigation, forwarded to the resolved detail view
    @Binding public var navigation: NavigationPath

    /// Server ID of the media to open
    public let mediaID: String
    /// Library the media is expected to live in, checked first to avoid scanning every library
    public let parentID: String?
    /// Streaming service used to look the media up and load its artwork
    public let streamingService: MediaImageProviding & MediaProviding & PlayerProviding & LibraryProviding

    public var body: some View {
        switch self.streamingService.lookup(mediaID: self.mediaID, parentID: self.parentID) {
        case .found(let foundMedia):
            switch foundMedia {
            case .tvShow(let tvShow): TVShowDetailView(
                navigation: $navigation,
                media: tvShow,
                streamingService: self.streamingService
            )
            case .movie(let movie), .example(let movie): MovieDetailView(
                navigation: $navigation,
                media: movie,
                streamingService: self.streamingService
            )
            case .homeVideo(let homeVideo):
                if let mediaSource = homeVideo.mediaSources.first {
                    HomeVideoPlayerLauncherView(
                        navigation: $navigation,
                        media: homeVideo,
                        mediaSource: mediaSource,
                        streamingService: self.streamingService
                    )
                }
                else { Text(String(localized: "No home video source available")) }
            case .subFolder(let subfolder):
                MediaGroupLoaderView(navigation: $navigation, subfolder: subfolder, streamingService: self.streamingService)
            case .collection(let collection):
                MediaGroupLoaderView(navigation: $navigation, subfolder: collection, streamingService: self.streamingService)
            case .library(let library):
                LibraryView(navigation: $navigation, library: library, streamingService: self.streamingService)
            case .error(let error): ErrorView(error: error, summary: "Failed to Load Media")
            }
        case .temporarilyNotFound: LoadingView("Loading libraries...")
        case .notFound:
            Text("Media Not Found")
            Text("It may not have been compatible with Stingray")
                .foregroundStyle(.tertiary)
        }
    }
}

/// Displays all media in a group
fileprivate struct MediaGroupLoaderView: View {
    /// App navigation
    @Binding var navigation: NavigationPath

    /// Media group to display
    let subfolder: any GroupMetadataProtocol
    /// Containing streaming service
    let streamingService: any MediaImageProviding

    var body: some View {
        switch self.subfolder.media {
        case .unloaded, .loading: LoadingView()
        case .complete(_, let errors) where self.subfolder.media.failed:
            ErrorView(error: errors[0], summary: "Failed to Load Folder")
        case .partial(let loadedMedia, let errors), .complete(let loadedMedia, let errors):
            ScrollView {
                FilteredMediaGridView(
                    availableGenres: self.subfolder.genres,
                    availableMaturityRatings: self.subfolder.maturity,
                    streamingService: self.streamingService,
                    allMedia: loadedMedia,
                    navigation: $navigation
                ) {
                    if !errors.isEmpty { ErrorButtonView(errors: errors, summary: "Failed to Load Some Media") }
                }
            }
        }
    }
}

/// Display a library of a person's media
public struct PersonLoaderView: View {
    @Environment(ThemeModel.self) private var theme

    /// Fully-filled in person, cached once found so it isn't searched for again
    @State private var foundPerson: (any MediaPersonProtocol)?
    /// Which role is displayed
    @State private var displayedRole: String = ""

    /// App navigation
    @Binding public var navigation: NavigationPath

    /// Fallback person
    public let personProxy: any MediaPersonProtocol
    /// Streaming service to load media from
    public var streamingService: any LibraryProviding & MediaImageProviding

    /// Fully-filled in person if found, otherwise the fallback
    private var person: any MediaPersonProtocol { self.foundPerson ?? self.personProxy }

    /// Number of people synced so far, used to retry the lookup as more people arrive
    private var syncedPeopleCount: Int {
        switch self.streamingService.peopleStatus {
        case .unloaded, .loading: return 0
        case .partial(let people, _), .complete(let people, _): return people.count
        }
    }

    /// Finds all the media and roles a person played in
    private var foundMedia: LoadingStatus<(media: [MediaStorage], roles: [String])> {
        switch self.streamingService.libraryStatus {
        case .complete(_, let errors) where self.streamingService.libraryStatus.failed: return .error(errors[0])
        case .partial(let libraries, _), .complete(let libraries, _):
            var foundMedia: [MediaStorage] = []
            var roles: Set<String> = []
            for library in libraries {
                switch library.media {
                case .partial(let medias, _), .complete(let medias, _):
                    for media in medias {
                        let appearances = media.mediaMetadata?.people.filter { $0.id == self.person.id } ?? []
                        if appearances.isEmpty { continue }
                        foundMedia.append(media)
                        // Drop blank roles and the decoder's placeholder for a missing role
                        let validRoles = appearances.map(\.role).filter { !["", "Unknown Roll"].contains($0) }
                        roles.formUnion(validRoles.map { String(localized: "\($0) in \(media.title)") })
                    }
                case .unloaded, .loading: break
                }
            }
            // Sorted so the array stays stable, which keeps the role cycling task from restarting
            return .complete((media: foundMedia, roles: roles.sorted()))
        case .unloaded, .loading: return .loading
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

    /// Look up the detailed person, skipping the search if they've already been found
    private func findPerson() {
        if self.foundPerson != nil { return }
        switch self.streamingService.lookup(personID: self.personProxy.id) {
        case .found(let person): self.foundPerson = person
        case .notFound, .temporarilyNotFound: return
        }
    }

    public var body: some View {
        switch self.foundMedia {
        case .unloaded, .loading: LoadingView("Loading Media...")
        case .error(let error): ErrorView(error: error, summary: "Failed to Load Libraries")
        case .complete(let (foundMedia, roles)):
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
                        .buttonStyle(SecretButtonStyle(shapeStyle: self.theme.currentTheme.header2))
                        if let description = self.person.description {
                            ScrollableTextView(text: description)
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
}

/// Placeholder row shown while a dashboard row is still fetching.
fileprivate struct MediaNavigationLoadingPickerView: View {
    /// Number of placeholder cards. Randomized so the skeleton doesn't imply a known result count
    private let numOfPlaceholders: Int = Int.random(in: 4..<8)
    var body: some View {
        ScrollView(.horizontal) {
            HStack {
                ForEach(0..<numOfPlaceholders, id: \.self) { index in
                    MediaNavigationLoadingCardView()
                        .opacity(Double(1 - (Double(index) / Double(numOfPlaceholders))))
                }
            }
        }
    }
}

/// A single non-focusable placeholder card standing in for a media card that hasn't loaded.
public struct MediaNavigationLoadingCardView: View {
    public var body: some View {
        Button { }
        label: {
            VStack {
                ZStack {
                    Color.gray.opacity(0.2)
                    LoadingView()
                }
                Text(
                    (3...5).map { _ in
                        String(repeating: "▀", count: Int.random(in: 2...5))
                    }
                        .joined(separator: " ")
                )
                .opacity(0.5)
                Spacer(minLength: 0)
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

    /// Counts all the media for each type.
    /// - Parameter libraries: Libraries to count with
    /// - Returns: Found media types and their associated counts
    public func countMedia(libraries: [LibraryModel]) -> [String : Int] {
        var counters: [String : Int] = [String(localized: "Libraries"):libraries.count]
        for library in libraries {
            switch library.media {
            case .unloaded, .loading: continue
            case .partial(let medias, _), .complete(let medias, _): self.count(media: medias, into: &counters)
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
                case .unloaded, .loading: break
                case .partial(let media, _), .complete(let media, _): self.count(media: media, into: &counters)
                }
            case .library: counters[String(localized: "Libraries"), default: 0] += 1
            case .error: continue
            }
        }
    }

    public var body: some View {
        switch self.streamingService.libraryStatus {
        case .unloaded, .loading: Text(String(localized: "Getting libraries..."))
        case .complete(_, let errors) where self.streamingService.libraryStatus.failed:
            ErrorView(error: errors[0], summary: "Failed to load libraries")
        case .partial(let libraries, _), .complete(let libraries, _):
            HStack(spacing: 10) {
                if case .complete = self.streamingService.libraryStatus {
                    EmptyView()
                }
                else { LoadingView() }
                Text(
                    self.countMedia(libraries: libraries)
                        .sorted { $0.key < $1.key }
                        .map { "\($0.key): \($0.value.formatted())" }
                        .joined(separator: " • ")
                )
                .foregroundStyle(.tertiary)
            }
            .frame(height: 30)
        }
    }
}

#if DEBUG
#Preview("Populated") {
    ScrollView {
        HomeView(navigation: .constant(NavigationPath()), streamingService: PreviewHomeService(rowsEmpty: false))
    }
    .previewEnvironment()
}

#Preview("Empty Rows") {
    ScrollView {
        HomeView(navigation: .constant(NavigationPath()), streamingService: PreviewHomeService(rowsEmpty: true))
    }
    .previewEnvironment()
}

/// Serves bundled posters for every recommendation row, and reports libraries as still loading
fileprivate final class PreviewHomeService: RecommendationProviding, MediaImageProviding, SystemInfoProviding, LibraryProviding {
    let serverName: String? = "Preview Server"
    let serverVersion: String? = "10.10.0"
    let serviceURL = URL(filePath: "/")
    let libraryStatus: LibraryStatus = .loading
    let peopleStatus: PeopleStatus = .unloaded

    /// Whether every row comes back with no media, hiding the rows entirely
    private let rowsEmpty: Bool
    private let posters = PreviewPosterService()

    /// Creates a placeholder home service
    /// - Parameter rowsEmpty: Whether every row should return no media
    init(rowsEmpty: Bool) { self.rowsEmpty = rowsEmpty }

    /// Builds placeholder movies from the bundled posters
    private func media(_ posters: [(title: String, poster: String)]) -> [MediaStorage] {
        if self.rowsEmpty { return [] }
        return posters.map { .movie(PreviewGridMovie(title: $0.title, poster: $0.poster, genres: ["Adventure"], maturity: "PG")) }
    }

    func retrieveUpNext() async -> [MediaStorage] {
        self.media([("Sintel", "Sintel-poster"), ("Big Buck Bunny", "BBB-poster")])
    }

    func retrieveRecentlyAdded(_ contentType: RecentlyAddedMediaType) async -> [MediaStorage] {
        self.media([
            ("Tears of Steel", "TOS-poster"),
            ("Cosmos Laundromat", "Cosmos-poster"),
            ("Spring", "Spring-poster"),
            ("Agent 327", "Agent-poster"),
            ("Hero", "Hero-poster")
        ])
    }

    func getImageURL(imageType: MediaImageType, mediaID: String, width: Int) -> URL? {
        self.posters.getImageURL(imageType: imageType, mediaID: mediaID, width: width)
    }

    func getChapterImageURL(mediaID: String, chapterIndex: Int) -> URL? {
        self.posters.getImageURL(imageType: .backdrop, mediaID: mediaID, width: 256)
    }

    func resync(library: any LibraryProtocol, flatten: Bool) async { }
    func retrieveLibraries(flatten: Bool, hiddenLibraryIDs: [String]) async { }
    func retrievePeople() async { }
    func lookup(personID: String) -> PersonLookupStatus { .notFound }
}

#Preview("Row - Populated") {
    let service = PreviewHomeService(rowsEmpty: false)
    ScrollView {
        DashboardRowView(
            cache: .constant([:]),
            navigation: .constant(NavigationPath()),
            rowType: .recentlyAdded,
            streamingService: service
        ) {
            await service.retrieveRecentlyAdded(.all)
        }
    }
    .previewEnvironment()
}

#Preview("Row - Loading") {
    DashboardRowView(
        cache: .constant([:]),
        navigation: .constant(NavigationPath()),
        rowType: .nextUp,
        streamingService: PreviewHomeService(rowsEmpty: false)
    ) {
        // Never finishes, so the placeholder cards stay on screen
        try? await Task.sleep(for: .seconds(3600))
        return []
    }
    .previewEnvironment()
}
#endif
