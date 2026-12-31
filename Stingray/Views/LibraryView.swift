//
//  LibraryView.swift
//  Stingray
//
//  Created by Ben Roberts on 11/14/25.
//

import SwiftUI

/// One library tab: a filterable, sortable grid of its media with a refresh button.
public struct LibraryView: View {
    @Environment(SettingsModel.self) private var settings

    /// App navigation, forwarded to each media card
    @Binding public var navigation: NavigationPath

    /// Library being displayed. Media streams into it while the view is open
    public let library: any LibraryProtocol
    /// Streaming service used for artwork and for resyncing the library
    public let streamingService: MediaImageProviding & LibraryProviding

    /// Whether any library is still being fetched, in which case refreshing has to wait
    private var isSyncing: Bool {
        if case .complete = self.streamingService.libraryStatus { return false }
        return true
    }

    public var body: some View {
        ScrollView {
            switch self.library.media {
            case .unloaded, .loading: LoadingView("Loading Media for \(self.library.title)...")
            case .complete(let allMedia, let errors), .partial(let allMedia, let errors):
                if !allMedia.isEmpty {
                    FilteredMediaGridView(
                        availableGenres: self.library.genres,
                        availableMaturityRatings: self.library.maturity,
                        streamingService: self.streamingService,
                        allMedia: allMedia,
                        navigation: $navigation
                    ) {
                        Button {
                            Task {
                                await self.streamingService.resync(library: self.library, flatten: self.settings.flattenFolders)
                            }
                        }
                        label: { Text(String(localized: "Refresh")) }
                            .disabled(self.isSyncing)
                        if !errors.isEmpty { ErrorButtonView(errors: errors, summary: "Failed to load some media") }
                    }
                    LibraryInfoView(library: self.library)
                        .padding(.top)
                }
                else {
                    VStack(alignment: .center) {
                        Text("This library appears to be empty.")
                        Text("Media types like collections, playlists, and music aren't yet supported.")
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
    }
}

/// A descriptor of some resolution
fileprivate enum ScreenResolution: CaseIterable {
    case extreme
    case eightK
    case fourK
    case fullHD
    case HD
    case SD
    case low
    
    /// Denotes the maximum resolution before being considered the next tier. Calculated using 2:1 aspect ratios
    public var pixelCount: Int {
        switch self {
        case .extreme: return 37_324_801 // Do not use this value
        case .eightK: return 37_324_800 // 7680x4320
        case .fourK: return 9_331_200 // 4096x2160
        case .fullHD: return 2_332_800 // 1920x1080
        case .HD: return 1_036_800 // 1280×720
        case .SD: return 460_800 // 888x480
        case .low: return 259_200 // 720x360 and below
        }
    }

    /// Translatable labels
    public var label: LocalizedStringKey {
        switch self {
        case .extreme: "Extreme"
        case .eightK: "8k"
        case .fourK: "4k"
        case .fullHD: "FHD"
        case .HD: "HD"
        case .SD: "SD"
        case .low: "Low"
        }
    }
    
    /// Create a resolution type from some actual resolution
    /// - Parameter resolution: Actual resolution
    public init(resolution: Int) {
        if resolution > Self.eightK.pixelCount { self = .extreme }
        else if resolution > Self.fourK.pixelCount { self = .eightK }
        else if resolution > Self.fullHD.pixelCount { self = .fourK }
        else if resolution > Self.HD.pixelCount { self = .fullHD }
        else if resolution > Self.SD.pixelCount { self = .HD }
        else if resolution > Self.low.pixelCount { self = .SD }
        else { self = .low }
    }
}

/// A media grid preceded by a scrolling row of filter, sort, and caller-supplied buttons. Filtering and sorting happen here
/// rather than on the server, since all media is already local.
public struct FilteredMediaGridView<ButtonContent: View>: View {
    @Environment(SettingsModel.self) private var settings
    @Environment(ThemeModel.self) private var theme

    /// Selected genres. Media must match every one of them
    @State private var appliedGenreFilters: Set<String> = []
    /// Selected maturity ratings. Media must match any one of them
    @State private var appliedMaturityRatingFilters: Set<String> = []
    /// Field currently sorted on
    @State private var sortBy: SortType = .sortTitle
    /// Sort direction. Ignored when sorting randomly
    @State private var sortOrderAscending: Bool = true
    /// Seed for the random sort. Kept in state so the shuffle is stable across re-renders and only changes when Random is
    /// (re)selected.
    @State private var randomSeed: UInt64 = .random(in: .min ... .max)
    /// Width of the button row's scroll view. A `ScrollView` proposes an unbounded width to its content, so the
    /// visible width has to be measured and fed back in as a minimum to keep short rows centered.
    @State private var buttonRowContainerWidth: CGFloat = 0
    /// Denotes the maximum allowed resolution to display for each media
    @State private var minimumResolution: ScreenResolution = .low
    /// Denotes the minimum allowed resolution to display for each media
    @State private var maximumResolution: ScreenResolution = .extreme

    @Binding public var navigation: NavigationPath

    /// Every genre available to filter by
    public let availableGenres: Set<String>
    /// Every maturity rating available to filter by
    public let availableMaturityRatings: Set<String>
    /// Streaming service used for card artwork
    public let streamingService: any MediaImageProviding
    /// Unfiltered, unsorted media. `filteredMedia` derives the displayed list from it
    private let allMedia: [MediaStorageSection]
    /// Extra buttons appended to the button row, ex. the library refresh button
    public var additionalButtons: () -> ButtonContent

    /// Media matching every applied filter, in the selected order. Computed so it always reflects the current `allMedia`
    private var filteredMedia: [MediaStorageSection] {
        var sortedMedia: [MediaStorageSection] = []
        for media in self.allMedia {
            sortedMedia
                .append(
                    media
                        .filterAndSort(
                            sortBy: self.sortBy,
                            appliedGenreFilters: self.appliedGenreFilters,
                            appliedMaturityRatingFilters: self.appliedMaturityRatingFilters,
                            minimumResolution: self.minimumResolution,
                            maximumResolution: self.maximumResolution,
                            randomSeed: self.randomSeed,
                            sortOrderAscending: self.sortOrderAscending
                        )
                )
        }
        return sortedMedia
    }

    @ViewBuilder private var buttonRow: some View {
        HStack(spacing: 25) {
            if self.settings.showFilters {
                Menu { // Resolutions
                    if self.maximumResolution != .extreme || self.minimumResolution != .low { // Reset
                        Button(role: .destructive) {
                            self.maximumResolution = .extreme
                            self.minimumResolution = .low
                        }
                        label: { Label("Reset Resolution Filters", systemImage: "xmark.circle") }
                        Divider()
                    }

                    Menu { // Max resolution
                        ForEach(ScreenResolution.allCases, id: \.pixelCount) { resolution in
                            Button { self.maximumResolution = resolution }
                            label: {
                                if self.maximumResolution == resolution { Label(resolution.label, systemImage: "checkmark") }
                                else { Text(resolution.label) }
                            }
                            // A maximum below the current minimum would match nothing
                            .disabled(resolution.pixelCount < self.minimumResolution.pixelCount)
                        }
                    }
                    label: {
                        Text("Maximum Resolution")
                        Text(self.maximumResolution.label)
                    }

                    Menu { // Min resolution
                        ForEach(ScreenResolution.allCases, id: \.pixelCount) { resolution in
                            Button { self.minimumResolution = resolution }
                            label: {
                                if self.minimumResolution == resolution { Label(resolution.label, systemImage: "checkmark") }
                                else { Text(resolution.label) }
                            }
                            // A minimum above the current maximum would match nothing
                            .disabled(resolution.pixelCount > self.maximumResolution.pixelCount)
                        }
                    }
                    label: {
                        Text("Minimum Resolution")
                        Text(self.minimumResolution.label)
                    }
                }
                label: {
                    if self.maximumResolution == .extreme && self.minimumResolution == .low {
                        Text("Resolutions")
                    }
                    else if self.maximumResolution == self.minimumResolution {
                        Text("Resolution: \(Text(self.maximumResolution.label))")
                    }
                    else if self.maximumResolution != .extreme && self.minimumResolution == .low {
                        Text("Resolutions: ≤\(Text(self.maximumResolution.label))")
                    }
                    else if self.maximumResolution == .extreme && self.minimumResolution != .low {
                        Text("Resolutions: ≥\(Text(self.minimumResolution.label))")
                    }
                    else {
                        Text("Resolutions: \(Text(self.minimumResolution.label))-\(Text(self.maximumResolution.label))")
                    }
                }

                Menu { // Genres
                    // Clear action at the top, only when something is selected.
                    if !self.appliedGenreFilters.isEmpty {
                        Button(role: .destructive) { self.appliedGenreFilters = [] }
                        label: { Label("Remove all genre filters", systemImage: "xmark.circle") }
                        Divider()
                    }

                    ForEach(self.availableGenres.sorted(), id: \.self) { genre in
                        let genreIsSelected = self.appliedGenreFilters.contains(genre)
                        Button {
                            if genreIsSelected { self.appliedGenreFilters.remove(genre) }
                            else { self.appliedGenreFilters.insert(genre) }
                        }
                        label: {
                            if genreIsSelected { Label(genre, systemImage: "checkmark") }
                            else { Text(genre) }
                        }
                    }
                }
                label: {
                    if self.appliedGenreFilters.isEmpty { Text("Genres") }
                    else {
                        Text("Genres: \(self.appliedGenreFilters.sorted().joined(separator: ", "))")
                            .frame(maxWidth: 400)
                            .multilineTextAlignment(.leading)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                Menu { // Maturity
                    if !self.appliedMaturityRatingFilters.isEmpty {
                        Button(role: .destructive) { self.appliedMaturityRatingFilters = [] }
                        label: { Label("Remove all maturity filters", systemImage: "xmark.circle") }
                        Divider()
                    }

                    ForEach(self.availableMaturityRatings.sorted(), id: \.self) { maturity in
                        let maturityIsSelected = self.appliedMaturityRatingFilters.contains(maturity)
                        Button {
                            if maturityIsSelected { self.appliedMaturityRatingFilters.remove(maturity) }
                            else { self.appliedMaturityRatingFilters.insert(maturity) }
                        }
                        label: {
                            if maturityIsSelected { Label(maturity, systemImage: "checkmark") }
                            else { Text(maturity) }
                        }
                    }
                }
                label: {
                    if self.appliedMaturityRatingFilters.isEmpty { Text("Maturity") }
                    else {
                        Text("Maturity: \(self.appliedMaturityRatingFilters.sorted().joined(separator: ", "))")
                            .frame(maxWidth: 400)
                            .multilineTextAlignment(.leading)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
            if self.settings.showFilters && self.settings.showSorting { Divider() }
            if self.settings.showSorting {
                Menu { // Sort by
                    switch self.sortBy { // Sorting options for the sort type
                    case .random:
                        Button { self.randomSeed = .random(in: .min ... .max) }
                        label: { Text("Reshuffle") }
                    case .duration, .releaseDate, .sortTitle, .title:
                        Button { self.sortOrderAscending = true }
                        label: {
                            if self.sortOrderAscending { Label("Ascending", systemImage: "checkmark") }
                            else { Text("Ascending") }
                        }
                        Button { self.sortOrderAscending = false }
                        label: {
                            if self.sortOrderAscending { Text("Descending") }
                            else { Label("Descending", systemImage: "checkmark") }
                        }
                    }
                    Divider()
                    ForEach(SortType.allCases, id: \.self) { sortBy in
                        Button {
                            // Reshuffle every time Random is chosen, even if it's already selected.
                            if sortBy == .random { self.randomSeed = .random(in: .min ... .max) }
                            self.sortBy = sortBy
                        }
                        label: {
                            if sortBy == self.sortBy { Label(sortBy.rawValue, systemImage: "checkmark") }
                            else { Text(sortBy.rawValue) }
                        }
                    }
                }
                label: { Text("Sort By: \(self.sortBy.rawValue)") }
            }
            if (self.settings.showFilters || self.settings.showSorting) && ButtonContent.self != EmptyView.self {
                Divider()
            }
            self.additionalButtons()
        }
    }

    /// Display media in a grid
    /// - Parameters:
    ///   - availableGenres: All genres in the media
    ///   - availableMaturityRatings: All level of maturity in the media
    ///   - streamingService: Streaming service to load images from
    ///   - allMedia: Media to display. The leading divider is pre-calculated
    ///   - navigation: App navigation
    ///   - additionalButtons: Any additional buttons to show
    public init(
        availableGenres: Set<String>,
        availableMaturityRatings: Set<String>,
        streamingService: any MediaImageProviding,
        allMedia: [MediaStorage],
        navigation: Binding<NavigationPath>,
        @ViewBuilder additionalButtons: @escaping () -> ButtonContent = { EmptyView() }
    ) {
        self.availableGenres = availableGenres
        self.availableMaturityRatings = availableMaturityRatings
        self.additionalButtons = additionalButtons
        self.streamingService = streamingService
        self._navigation = navigation

        func rankMedia(_ mediaType: MediaStorage.MediaType) -> Int {
            switch mediaType {
            case .error: return 0
            case .example: return 1
            case .library: return 2
            case .collection: return 3
            case .subFolder: return 4
            case .homeVideo: return 5
            case .movie: return 6
            case .episode: return 7
            case .tvShow: return 8
            }
        }

        var mediaGroups: [MediaStorageSection] = []
        for (mediaType, groupedMedia) in Dictionary(grouping: allMedia, by: \.mediaType) {
            mediaGroups.append(MediaStorageSection(items: groupedMedia, id: mediaType))
        }
        self.allMedia = mediaGroups.sorted(by: { rankMedia($0.id) < rankMedia($1.id) })
    }

    public var body: some View {
        VStack(alignment: .leading) {
            ScrollView(.horizontal) {
                self.buttonRow
                // Centers the row when it fits, and lets it grow past the container (and scroll) when it doesn't. AI generated
                    .frame(minWidth: self.buttonRowContainerWidth)
            }
            .scrollClipDisabled()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { self.buttonRowContainerWidth = $0 }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .focusSection()
            ForEach(Array(self.filteredMedia.enumerated()), id: \.element.id) { index, mediaGroup in
                if index == self.filteredMedia.count - 1 {  // Main grid view
                    MediaGridToggleView(
                        showLabels: self.filteredMedia.count > 1,
                        startExpanded: true,
                        media: mediaGroup,
                        streamingService: self.streamingService,
                        navigation: $navigation
                    )
                    .focusSection()
                }
                else { // Shelves
                    MediaGridToggleView(
                        showLabels: true,
                        startExpanded: false,
                        media: mediaGroup,
                        streamingService: self.streamingService,
                        navigation: $navigation
                    )
                    .focusSection()
                }
            }
        }
    }
}

/// A convienent way of storing, sorting, and filtering media
fileprivate struct MediaStorageSection: Identifiable {
    /// Items to of this type
    public private(set) var items: [MediaStorage]
    /// There should be one `MediaType` per `MediaStorageSection`
    public var id: MediaStorage.MediaType

    /// Create a `MediaStorageSection` with known items
    /// - Parameters:
    ///   - items: Items to store
    ///   - id: Media type the items are
    public init(items: [MediaStorage], id: MediaStorage.MediaType) {
        self.items = items
        self.id = id
    }

    /// Applies the current genre and maturity filters, then the current sort, to some media.
    /// - Parameter media: Unfiltered, unsorted media
    /// - Returns: The filtered and sorted media
    public func filterAndSort(
        sortBy: SortType,
        appliedGenreFilters: Set<String>,
        appliedMaturityRatingFilters: Set<String>,
        minimumResolution: ScreenResolution,
        maximumResolution: ScreenResolution,
        randomSeed: UInt64,
        sortOrderAscending: Bool
    ) -> MediaStorageSection {
        var filtered = self.items
        if !appliedGenreFilters.isEmpty {
            // Keep only media that has every applied genre
            filtered = filtered.filter { model in
                appliedGenreFilters.allSatisfy { model.genres?.contains($0) ?? false }
            }
        }
        if !appliedMaturityRatingFilters.isEmpty {
            // Keep only media that has every applied maturity
            filtered = filtered.filter { model in
                appliedMaturityRatingFilters.contains(model.mediaMetadata?.maturity ?? "")
            }
        }
        if minimumResolution != .low || maximumResolution != .extreme {
            // Keep only media with at least one source whose resolution tier falls within the selected range.
            // Tiers are compared by their pixel count ceilings, so a min above the max matches nothing.
            if minimumResolution.pixelCount > maximumResolution.pixelCount { filtered = [] }
            else {
                let allowedTiers = minimumResolution.pixelCount ... maximumResolution.pixelCount
                filtered = filtered.filter { model in
                    (model.pixelCounts ?? []).contains { allowedTiers.contains(ScreenResolution(resolution: $0).pixelCount) }
                }
            }
        }

        // Random can't be expressed as a comparator (it would violate the strict weak ordering
        // sorted(by:) requires), so shuffle with a seeded generator for a stable, repeatable order.
        if sortBy == .random {
            var generator = SeededGenerator(seed: randomSeed)
            return MediaStorageSection(items: filtered.shuffled(using: &generator), id: self.id)
        }

        // Create an on-the-fly sorting function
        let areInOrder: (MediaStorage, MediaStorage) -> Bool
        switch (sortBy, sortOrderAscending) {
        case (.sortTitle, true):  areInOrder = { ($0.sortTitle) < ($1.sortTitle) }
        case (.sortTitle, false): areInOrder = { ($0.sortTitle) > ($1.sortTitle) }
        case (.title, true): areInOrder = { ($0.title) < ($1.title) }
        case (.title, false): areInOrder = { ($0.title) > ($1.title) }
        case (.duration, true): areInOrder = { ($0.mediaMetadata?.duration ?? .zero) < ($1.mediaMetadata?.duration ?? .zero) }
        case (.duration, false): areInOrder = { ($0.mediaMetadata?.duration ?? .zero) > ($1.mediaMetadata?.duration ?? .zero) }
        case (.releaseDate, true):
            areInOrder = { ($0.mediaMetadata?.releaseDate ?? .distantPast) < ($1.mediaMetadata?.releaseDate ?? .distantPast) }
        case (.releaseDate, false):
            areInOrder = { ($0.mediaMetadata?.releaseDate ?? .distantPast) > ($1.mediaMetadata?.releaseDate ?? .distantPast) }
        case (.random, _): return MediaStorageSection(items: filtered, id: self.id) // Handled above
        }

        return MediaStorageSection(items: filtered.sorted(by: areInOrder), id: self.id)
    }
}

/// Orderings offered by the library and search sort menu.
fileprivate enum SortType: CaseIterable {
    /// The server's sort title, which honors user-set aliases. The default
    case sortTitle
    /// The media's original title, ignoring aliases
    case title
    /// Runtime, or per-episode runtime for shows
    case duration
    /// Original release date
    case releaseDate
    /// Seeded shuffle. Ignores sort direction and is reshuffled on demand
    case random

    /// User-facing, localized menu label
    var rawValue: String {
        switch self {
        case .sortTitle: return String(localized: "Sort Title")
        case .title: return String(localized: "Title")
        case .duration: return String(localized: "Duration")
        case .releaseDate: return String(localized: "Release Date")
        case .random: return String(localized: "Random")
        }
    }
}

/// A deterministic random number generator so a random sort stays stable across re-renders for a given seed.
/// AI Generated
fileprivate struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    /// Random number to base randomness on
    /// - Parameter seed: Some non-zero number
    init(seed: UInt64) {
        // Avoid an all-zero state, which would produce a degenerate sequence.
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        // SplitMix64
        self.state &+= 0x9E3779B97F4A7C15
        var z = self.state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

private struct MediaGridToggleView: View {
    @Environment(ThemeModel.self) var theme

    @State private var isExpanded: Bool
    @State private var maxFits: Int
    @State private var showShowAll: Bool

    @Binding public var navigation: NavigationPath

    private let media: MediaStorageSection
    private let showLabels: Bool
    public let streamingService: MediaImageProviding

    /// Horizontal spacing between cards when collapsed into a shelf
    public static let shelfCardSpacing: CGFloat = 50

    /// Create a MediaGridToggleView that can show and hide media with controls and type label
    /// - Parameters:
    ///   - showLabels: Whether or not to show a label
    ///   - startExpanded: Should this toggle start expanded
    ///   - media: Media to display
    ///   - streamingService: Streaming service that hosts the images
    ///   - navigation: App navigation
    public init(
        showLabels: Bool,
        startExpanded: Bool,
        media: MediaStorageSection,
        streamingService: MediaImageProviding,
        navigation: Binding<NavigationPath>
    ) {
        self.isExpanded = startExpanded
        self.media = media
        self.showLabels = showLabels
        self.streamingService = streamingService
        self._navigation = navigation
        self.maxFits = 0
        self.showShowAll = false
    }

    var body: some View {
        VStack {
            HStack(spacing: 0) {
                if self.showLabels {
                    Text(self.media.id.readablePlural)
                        .font(.title2.bold())
                        .foregroundStyle(self.theme.currentTheme.header1)
                    if self.media.items.count > self.maxFits {
                        Button { self.isExpanded.toggle() }
                        label: { Text(self.isExpanded ? "Show Less" : "Show All") }
                            .padding(.horizontal)
                    }
                }
                Spacer(minLength: 0)
            }
            .focusSection()
            if self.isExpanded { // Expanded grid-mode
                MediaGridView(
                    allMedia: self.media.items,
                    streamingService: self.streamingService,
                    navigation: $navigation
                )
            }
            else { // Shelf-mode
                ScrollView(.horizontal) { // Only shows one row of items
                    LazyHStack(spacing: Self.shelfCardSpacing) {
                        ForEach(Array(self.media.items.prefix(self.maxFits)), id: \.id) { mediaStore in
                            MediaCardView(
                                media: mediaStore,
                                streamingService: self.streamingService,
                                navigation: $navigation,
                                scale: .shelf
                            )
                        }
                    }
                }
                .scrollClipDisabled()
                .focusSection()
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } // Calculate the available space for MediaCards
        action: { _, newWidth in
            let mediaDimension = MediaCardView.size(for: self.media.id, size: .shelf).width
            self.maxFits = Int(newWidth / (mediaDimension + Self.shelfCardSpacing))
        }
    }
}

/// A lazily loaded, adaptive grid of media cards.
private struct MediaGridView: View {
    /// App navigation, forwarded to each media card
    @Binding public var navigation: NavigationPath

    /// Gap between cards, horizontally and vertically
    public static let cardSpacing = 50.0
    /// Media to display, already filtered and sorted
    public let allMedia: [MediaStorage]
    /// Streaming service used for card artwork
    public let streamingService: any MediaImageProviding

    /// Columns sized to exactly one card, so cards never stretch to fill the row
    private let columns: [GridItem]

    /// Create a grid of media
    /// - Parameters:
    ///   - allMedia: Media to create a grid from
    ///   - streamingService: Streaming service that owns the original data, like images
    ///   - navigation: App navigation
    public init(
        allMedia: [MediaStorage],
        streamingService: any MediaImageProviding,
        navigation: Binding<NavigationPath>
    ) {
        self.allMedia = allMedia
        self.streamingService = streamingService
        self._navigation = navigation

        let gridSize = MediaCardView.size(for: allMedia.first?.mediaType ?? .movie, size: .full).width
        self.columns = [GridItem(.adaptive(minimum: gridSize, maximum: gridSize), spacing: Self.cardSpacing)]
    }

    public var body: some View {
        LazyVGrid(columns: self.columns, spacing: Self.cardSpacing) {
            ForEach(self.allMedia, id: \.id) { media in
                MediaCardView(media: media, streamingService: self.streamingService, navigation: $navigation)
            }
        }
        .scrollTargetLayout()
    }
}

#if DEBUG
#Preview("Movies") {
    ScrollView {
        FilteredMediaGridView(
            availableGenres: ["Action", "Adventure", "Comedy", "Drama"],
            availableMaturityRatings: ["PG", "PG-13", "R"],
            streamingService: PreviewPosterService(),
            allMedia: [
                .movie(PreviewGridMovie(title: "Sintel", poster: "Sintel-poster", genres: ["Adventure"], maturity: "PG")),
                .movie(PreviewGridMovie(title: "Big Buck Bunny", poster: "BBB-poster", genres: ["Comedy"], maturity: "PG")),
                .movie(
                    PreviewGridMovie(
                        title: "Tears of Steel",
                        poster: "TOS-poster",
                        genres: ["Action", "Drama"],
                        maturity: "PG-13"
                    )
                ),
                .movie(PreviewGridMovie(title: "Cosmos Laundromat", poster: "Cosmos-poster", genres: ["Drama"], maturity: "R")),
                .movie(
                    PreviewGridMovie(title: "Spring", poster: "Spring-poster", genres: ["Adventure", "Drama"], maturity: "PG")
                ),
                .movie(
                    PreviewGridMovie(title: "Agent 327", poster: "Agent-poster", genres: ["Action", "Comedy"], maturity: "PG-13")
                )
            ],
            navigation: .constant(NavigationPath())
        ) {
            Button { } label: { Text("Refresh") }
        }
    }
    .previewEnvironment()
}

#Preview("With Error Card") {
    ScrollView {
        FilteredMediaGridView(
            availableGenres: ["Action"],
            availableMaturityRatings: ["PG-13"],
            streamingService: PreviewPosterService(),
            allMedia: [
                .movie(PreviewGridMovie(title: "Sintel", poster: "Sintel-poster", genres: ["Action"], maturity: "PG-13")),
                .error(MediaError.unknownMediaType("Preview"))
            ],
            navigation: .constant(NavigationPath())
        )
    }
    .previewEnvironment()
}

/// Serves a bundled poster by name. `PreviewGridMovie` uses its poster's file name as its ID, so each card gets its own art.
public final class PreviewPosterService: MediaImageProviding {
    public func getImageURL(imageType: MediaImageType, mediaID: String, width: Int) -> URL? {
        Bundle.main.url(forResource: mediaID, withExtension: "jpg")
    }

    public func getChapterImageURL(mediaID: String, chapterIndex: Int) -> URL? {
        Bundle.main.url(forResource: mediaID, withExtension: "jpg")
    }
}

/// A placeholder movie with configurable genres and maturity, forwarding the rest of its metadata to `PreviewMedia`
public final class PreviewGridMovie: MovieProtocol {
    private let base: PreviewMedia
    /// Bundled poster file name, doubling as the ID so `PreviewPosterService` can find the art
    public let id: String
    public let mediaSources: [any MediaSourceProtocol] = []

    public var parentID: String { self.base.parentID }
    public var title: String { self.base.title }
    public var sortTitle: String { self.base.sortTitle }
    public var genres: Set<String> {
        get { self.base.genres }
        set { self.base.genres = newValue }
    }
    public var maturity: String? { self.base.maturity }
    public var releaseDate: Date? { self.base.releaseDate }
    public var duration: Duration? { self.base.duration }
    public var description: String { self.base.description }
    public var people: [any MediaPersonProtocol] { self.base.people }
    public var tagline: String? { self.base.tagline }
    public var imageBlurHashes: (any MediaImagesProtocol)? { self.base.imageBlurHashes }
    public var imageTags: (any MediaImagesProtocol)? { self.base.imageTags }
    public var specialFeatures: SpecialFeaturesStatus {
        get { self.base.specialFeatures }
        set { self.base.specialFeatures = newValue }
    }
    public var chapters: [any MediaChapterProtocol] = []
    public var pixelCounts: Set<Int> { self.base.pixelCounts }

    /// Creates a placeholder movie
    /// - Parameters:
    ///   - title: Title of the movie
    ///   - poster: File name of the bundled poster, without extension
    ///   - genres: Genres the movie belongs to
    ///   - maturity: Maturity rating of the movie
    public init(title: String, poster: String, genres: Set<String>, maturity: String) {
        self.id = poster
        self.base = PreviewMedia(title: title, genres: genres, maturity: maturity)
    }
}
#endif

/// Displays some high-level info about libraries.
public struct LibraryInfoView: View {
    /// Library to display info for.
    public let library: any LibraryProtocol

    public var body: some View {
        HStack(spacing: 0) {
            switch self.library.media {
            case .complete(let media, _), .partial(let media, _):
                if media.count == 1 { Text("\(media.count.formatted()) Item") }
                else { Text("\(media.count.formatted()) Items") }
            default: Text("0 Items")
            }
        }
        .foregroundStyle(.tertiary)
    }
}
