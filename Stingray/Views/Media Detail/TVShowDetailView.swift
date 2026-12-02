//
//  TVShowDetailView.swift
//  Stingray
//
//  Created by Ben Roberts on 11/17/25.
//

import AVKit
import BlurHashKit
import SwiftUI

// MARK: Main view
/// A show's detail screen: logo over backdrop art, with a season selector, episode strip, metadata, and cast on the bottom shelf.
public struct TVShowDetailView: View {
    /// Show that contains content to play. The episode strip stays hidden until its seasons are `.loaded`
    public let media: any TVShowProtocol
    /// Streaming service the user is using
    public let streamingService: PlayerProviding & MediaImageProviding & MediaProviding

    /// App navigation, used to push the player
    @Binding public var navigation: NavigationPath

    /// Blurs the backdrop once focus leaves the play button
    @State private var shouldBackgroundBlur: Bool = false
    /// Slides the episode and metadata shelf up once focus leaves the play button
    @State private var shouldRevealBottomShelf: Bool = false
    /// Which element has focus. Drives the blur, the shelf, and season/episode coordination
    @FocusState private var focus: ButtonType?

    @Environment(SettingsModel.self) private var settings
    @Environment(ThemeModel.self) private var theme

    public var body: some View {
        ZStack(alignment: .bottom) {
            // Background
            if self.settings.loadMediaBackgroundArt {
                MediaBackgroundView(
                    media: self.media,
                    streamingService: self.streamingService,
                    shouldBlurBackground: $shouldBackgroundBlur
                )
            }

            // Content
            ScrollView {
                // Logo and basic metadata
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    MediaLogoView(media: self.media, streamingService: self.streamingService)
                        .background(alignment: .bottom) { // Subtle black shadow
                            if self.settings.loadMediaBackgroundArt {
                                let titleShadowSize = 800.0
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            gradient: Gradient(stops: [
                                                .init(color: .black, location: 0),
                                                .init(color: .black.opacity(0), location: 1)
                                            ]),
                                            center: UnitPoint(x: 0.5, y: 0.5),
                                            startRadius: 0,
                                            endRadius: titleShadowSize
                                        )
                                        .opacity(0.9)
                                    )
                                    .frame(width: titleShadowSize * 2, height: titleShadowSize * 2)
                                    .offset(y: titleShadowSize)
                            }
                        }
                }
                .padding(.top)
                .frame(height: 350)

                // Play buttons
                PlayNavigationView(
                    navigation: $navigation,
                    media: self.media,
                    seasons: self.media.seasons,
                    streamingService: self.streamingService
                )
                .id("play-button-view")
                .focused($focus, equals: .play)
                .disabled({
                    switch self.focus {
                    case .play, .overview, .metadata, .season, .person, nil: return false
                    case .media, .episodeDetails: return self.media.seasons.contentAvailable
                    }
                }())
                .task {
                    // Seasons usually load with the library, but if that (or an earlier attempt) failed, try again once per visit
                    switch self.media.seasons {
                    case .unloaded, .loading, .error: self.streamingService.getExtraMediaData(for: self.media, priority: .high)
                    case .complete: break
                    }
                }

                VStack {
                    // TV Episodes
                    switch self.media.seasons {
                    case .complete(let seasons):
                        // Season selector
                        ScrollViewReader { svrProxy in
                            if seasons.count > 1 { // Only show if there's multiple seasons
                                ScrollView(.horizontal) {
                                    HStack {
                                        SeasonSelectorView(
                                            seasons: seasons,
                                            focus: $focus,
                                            scrollProxy: svrProxy
                                        )
                                    }
                                }
                                .scrollClipDisabled()
                                .padding(32)
                                .opacity(self.shouldRevealBottomShelf ? 1 : 0)
                            }

                            // Episode selector
                            ScrollView(.horizontal) {
                                LazyHStack {
                                    EpisodeSelectorView(
                                        media: self.media,
                                        seasons: seasons,
                                        streamingService: self.streamingService,
                                        focus: $focus,
                                        navigation: $navigation
                                    )
                                }
                            }
                            .task {
                                if let nextEpisodeID = seasons.nextUp()?.id {
                                    svrProxy.scrollTo(nextEpisodeID, anchor: .center)
                                }
                            }
                            .scrollClipDisabled()
                            .padding(.horizontal)
                            .padding(.bottom)
                        }
                    case .unloaded, .loading: ProgressView("Loading Seasons...")
                    case .error(let error): ErrorView(error: error, summary: "Failed to load seasons")
                    }

                    // Metadata
                    HStack(alignment: .top) {
                        MediaOverview(media: self.media)
                            .focused($focus, equals: .overview)
                        MediaMetadata(media: self.media)
                            .focused($focus, equals: .metadata)
                    }

                    // Special features
                    SpecialFeaturesView(
                        navigation: self.$navigation,
                        streamingService: self.streamingService,
                        media: self.media
                    )

                    // People
                    if !self.media.people.isEmpty {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("People")
                                .font(.title3.bold())
                                .foregroundStyle(self.theme.currentTheme.header1)
                                .padding(.top)
                            PeopleBrowserView(
                                people: self.media.people,
                                streamingService: streamingService,
                                navigation: $navigation
                            )
                            .focused($focus, equals: .person)
                        }
                    }
                }
                .offset(y: {
                    switch self.media.seasons {
                    case .unloaded, .loading, .error: return self.shouldRevealBottomShelf ? 100 : 0
                    case .complete(let seasons):
                        if seasons.count <= 1 { return 35 }
                        return self.shouldRevealBottomShelf ? 0 : -100
                    }
                }())
            }
            .scrollClipDisabled()
            .padding(32)
            .offset(y: self.shouldRevealBottomShelf ? 0 : 500)
            .animation(.spring(.smooth), value: self.shouldRevealBottomShelf)
        }
        .ignoresSafeArea()
        .task { // Yep. I hate it too. Apple TVs are having issues selecting the play button if it changes type.
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(500)) {
                self.focus = .play
            }
        }
        .defaultFocus($focus, .play)
        .onChange(of: self.focus) { _, newValue in
            switch newValue {
            case .media, .episodeDetails, .season, .overview, .metadata, .person:
                self.shouldBackgroundBlur = true
                self.shouldRevealBottomShelf = true
            case .play:
                self.shouldBackgroundBlur = false
                self.shouldRevealBottomShelf = false
            case nil: break
            }
        }
        .colorScheme(self.settings.loadMediaBackgroundArt ? .dark : self.theme.currentTheme.colorScheme)
    }
}

// MARK: Play button
/// The play control, targeting whichever episode is up next. Shows a spinner until seasons finish downloading, since the next episode
/// isn't known before then. Resolves "next up" once at init.
fileprivate struct PlayNavigationView: View {
    /// Show being played
    private let media: any MediaMetadataProtocol
    /// Streaming service used to start playback
    private let streamingService: PlayerProviding & MediaImageProviding
    /// Button label, taken from the next episode's title
    private var title: String
    /// Sources for the next episode. Empty until seasons load
    private let mediaSources: [any MediaSourceProtocol]
    /// Season download progress
    private let seasons: TVSeasonsStatus

    /// App navigation, used to push the player
    @Binding var navigation: NavigationPath

    @Environment(SettingsModel.self) var settings: SettingsModel

    /// Creates the play control for a show, resolving the next episode to watch.
    /// - Parameters:
    ///   - navigation: App navigation, used to push the player
    ///   - media: Show to play
    ///   - seasonsAvailable: Season download progress. Anything but `.loaded` renders a spinner
    ///   - streamingService: Streaming service used to start playback
    init(
        navigation: Binding<NavigationPath>,
        media: any MediaMetadataProtocol,
        seasons seasonsAvailable: TVSeasonsStatus,
        streamingService: PlayerProviding & MediaImageProviding
    ) {
        self._navigation = navigation
        self.media = media
        self.streamingService = streamingService
        self.seasons = seasonsAvailable
        switch seasonsAvailable {
        case .unloaded, .loading:
            self.mediaSources = []
            self.title = String(localized: "Loading...")
        case .error:
            self.title = String(localized: "Failed to Load")
            self.mediaSources = []
        case .complete(let seasons):
            guard let nextEpisode = seasons.nextUp()
            else {
                self.title = String(localized: "No Playable Episodes")
                self.mediaSources = []
                break
            }
            self.title = nextEpisode.title
            self.mediaSources = nextEpisode.mediaSources
        }
    }

    var body: some View {
        Group {
            if !self.seasons.contentAvailable {
                Button { }
                label: {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Loading...")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            else if self.mediaSources.isEmpty {
                Button { }
                label: { Label(self.title, systemImage: "play.slash") }
                    .accessibilityLabel(self.title)
            }
            else {
                // Single source button and menu
                if self.mediaSources.count == 1 {
                    let mediaSource = self.mediaSources[0]
                    // Single item that's unwatched - show button
                    if mediaSource.startPoint == 0 {
                        Button {
                            switch self.seasons {
                            case .complete(let seasons):
                                self.navigation.append(
                                    TVPlayerViewModel(
                                        media: self.media,
                                        mediaSource: mediaSource,
                                        startTime: CMTimeMakeWithSeconds(mediaSource.startPoint, preferredTimescale: 1),
                                        streamingService: self.streamingService,
                                        seasons: seasons,
                                        settingsModel: self.settings,
                                    )
                                )
                            default: break
                            }
                        }
                        label: { Label(self.title, systemImage: "play.fill") }
                            .accessibilityLabel("Play button")
                    }
                    // Single item that's partially watched - show streamlined menu
                    else {
                        Menu("\(Image(systemName: "backward.frame.fill")) \(self.title)") {
                            Button { self.navigateToPlayer(for: mediaSource, startPoint: mediaSource.startPoint) }
                            label: {
                                Label("Resume \(self.media.title)", systemImage: "play.fill")
                                Text("Continue from \(String(from: mediaSource.startPoint))")
                            }
                            Button { self.navigateToPlayer(for: mediaSource, startPoint: .zero) }
                            label: { Label("Restart \(self.media.title)", systemImage: "memories") }
                        }
                        .accessibilityLabel("Play button menu")
                    }
                }
                // Multiple media sources
                else {
                    // If there are multiple sources but all unwatched, show only "play" options that start from beginning
                    if (self.mediaSources.allSatisfy { $0.startPoint == 0 }) {
                        Menu("\(Image(systemName: "play.square.stack")) \(title)") {
                            ForEach(self.mediaSources, id: \.id) { mediaSource in
                                Button { self.navigateToPlayer(for: mediaSource, startPoint: mediaSource.startPoint) }
                                label: { Label(mediaSource.name, systemImage: "play.fill") }
                                    .id(mediaSource.id)
                            }
                        }
                        .accessibilityLabel("Play button menu")
                    }
                    // If there's any that are somewhat played, present options to restart
                    else {
                        Menu("\(Image("backward.frame.square.stack.fill")) \(title)") {
                            Section("Resume") {
                                ForEach(self.mediaSources, id: \.id) { mediaSource in
                                    if mediaSource.startPoint != 0 {
                                        Button { self.navigateToPlayer(for: mediaSource, startPoint: mediaSource.startPoint)
                                        } label: {
                                            Label(mediaSource.name, systemImage: "play.fill")
                                            Text("Continue from \(String(from: mediaSource.startPoint))")
                                        }
                                        .id(mediaSource.id)
                                    }
                                }
                            }
                            Section("Restart") {
                                ForEach(self.mediaSources, id: \.id) { mediaSource in
                                    Button { self.navigateToPlayer(for: mediaSource, startPoint: .zero) }
                                    label: { Label(mediaSource.name, systemImage: "memories") }
                                        .id(mediaSource.id)
                                }
                            }
                        }
                        .accessibilityLabel("Play button menu")
                    }
                }
            }
        }
    }

    /// Pushes the TV player for one episode source at a given position. No-op until seasons have loaded.
    /// - Parameters:
    ///   - mediaSource: Episode source to play
    ///   - startPoint: Where to begin, in seconds. Pass `.zero` to restart
    func navigateToPlayer(for mediaSource: any MediaSourceProtocol, startPoint: TimeInterval) {
        switch self.seasons {
        case .unloaded, .loading, .error: break
        case .complete(let seasons):
            self.navigation.append(
                TVPlayerViewModel(
                    media: media,
                    mediaSource: mediaSource,
                    startTime: CMTimeMakeWithSeconds(startPoint, preferredTimescale: 1),
                    streamingService: self.streamingService,
                    seasons: seasons,
                    settingsModel: self.settings
                )
            )
        }
    }
}

// MARK: Season selector
/// The season tabs above the episode strip. Selecting a season scrolls the episode strip to its first episode and hands focus over. Only
/// the active season stays focusable, so left/right movement walks episodes rather than jumping between season tabs.
fileprivate struct SeasonSelectorView: View {
    /// Seasons to offer, in display order
    let seasons: [any TVSeasonProtocol]

    /// Shared focus state, used to move focus into the episode strip
    @FocusState.Binding var focus: ButtonType?
    /// Season containing the most recently focused episode, used to highlight the active tab
    @State private var lastFocusedSeasonID: String?
    /// Proxy for the episode strip, used to scroll to a season's first episode
    let scrollProxy: ScrollViewProxy
    /// Keeps every tab enabled regardless of focus. Lets previews show the enabled tabs, since focus can't be driven there
    var enablesAllSeasons = false

    var body: some View {
        ForEach(seasons, id: \.id) { season in
            Button {
                if let firstEpisode = season.episodes.first {
                    // Scroll to the first episode of the season
                    withAnimation {
                        self.scrollProxy.scrollTo(firstEpisode.id, anchor: .center)
                    }
                    // Small delay to ensure the view is loaded before transferring focus
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        self.focus = .media(firstEpisode.id)
                    }
                }
            }
            label: { Text(season.title) }
                .padding(16)
                .background {
                    if season.id == self.lastFocusedSeasonID {
                        Capsule()
                            .opacity(0.25)
                    }
                    else { EmptyView() }
                }
                .padding(-16)
                .padding(.horizontal)
                .buttonStyle(.plain)
                .onMoveCommand { direction in
                    if direction == .up { self.focus = .play }
                }
                .focused($focus, equals: .season(season.id))
                .disabled({
                    if self.enablesAllSeasons { return false }
                    switch focus {
                    case .play, .overview, .metadata: return true
                    case .media(let mediaID), .episodeDetails(let mediaID): return !season.episodes.contains { $0.id == mediaID }
                    case nil: return season.id != self.lastFocusedSeasonID
                    case .season, .person: return false
                    }
                }())
        }
        .onChange(of: focus) { _, newValue in
            // Track which season is active when focus changes
            switch newValue {
            case .media(let mediaID), .episodeDetails(let mediaID):
                if let season = seasons.first(where: { $0.episodes.contains { $0.id == mediaID } }) {
                    lastFocusedSeasonID = season.id
                }
            default: break
            }
        }
    }
}

#if DEBUG
/// Preview-only setup for states that otherwise need focus to reach
extension SeasonSelectorView {
    /// Creates the season tabs in a state that otherwise needs focus to reach, for previews
    /// - Parameters:
    ///   - seasons: Seasons to offer, in display order
    ///   - focus: Shared focus state, used to move focus into the episode strip
    ///   - scrollProxy: Proxy for the episode strip, used to scroll to a season's first episode
    ///   - highlightedSeasonID: Season to highlight before any episode has been focused
    ///   - enablesAllSeasons: Keeps every tab enabled regardless of focus
    fileprivate init(
        seasons: [any TVSeasonProtocol],
        focus: FocusState<ButtonType?>.Binding,
        scrollProxy: ScrollViewProxy,
        highlightedSeasonID: String? = nil,
        enablesAllSeasons: Bool = false
    ) {
        self.seasons = seasons
        self._focus = focus
        self.scrollProxy = scrollProxy
        self._lastFocusedSeasonID = State(initialValue: highlightedSeasonID)
        self.enablesAllSeasons = enablesAllSeasons
    }
}
#endif

// MARK: Episode selector
/// Every episode of every season, flattened into one continuous strip.
fileprivate struct EpisodeSelectorView: View {
    /// Show the episodes belong to
    let media: any MediaMetadataProtocol
    /// Seasons to flatten, in display order
    let seasons: [any TVSeasonProtocol]
    /// Streaming service used for artwork and playback
    let streamingService: PlayerProviding & MediaImageProviding

    /// Shared focus state, so the season tabs can track the active episode
    @FocusState.Binding var focus: ButtonType?
    /// App navigation, used to push the player
    @Binding var navigation: NavigationPath

    var body: some View {
        ForEach(self.seasons, id: \.id) { season in
            ForEach(season.episodes, id: \.id) { episode in
                EpisodeView(
                    media: self.media,
                    source: episode.mediaSources.first,
                    streamingService: self.streamingService,
                    seasons: self.seasons,
                    episode: episode,
                    focus: $focus,
                    navigation: $navigation
                )
            }
        }
    }
}

// MARK: Episode summary and navigation
/// One episode in the strip: its thumbnail above a tappable summary that expands into a sheet.
fileprivate struct EpisodeView: View {
    /// Show the episode belongs to
    let media: any MediaMetadataProtocol
    /// Source to play when the thumbnail is selected. `nil` for episodes that can't be played (missing or unaired)
    let source: (any MediaSourceProtocol)?
    /// Streaming service used for artwork and playback
    let streamingService: PlayerProviding & MediaImageProviding
    /// Every season, used to label this episode with its season name
    let seasons: [any TVSeasonProtocol]
    /// Episode being represented
    let episode: any TVEpisodeProtocol

    /// Shared focus state, used to move focus up to the season tabs
    @FocusState.Binding var focus: ButtonType?
    /// App navigation, used to push the player
    @Binding var navigation: NavigationPath

    /// Whether this specific card (thumbnail or summary) has focus, which lifts it and tints its summary
    private var isFocused: Bool {
        switch self.focus {
        case .media(let id), .episodeDetails(let id): return id == self.episode.id
        default: return false
        }
    }
    /// Controls the full description sheet. Only opens when the episode has an overview
    @State var showDetails = false

    var body: some View {
        VStack {
            // Episode thumbnail with navigation capabilities
            EpisodeNavigationView(
                media: self.media,
                mediaSource: self.source,
                streamingService: self.streamingService,
                seasons: self.seasons,
                episode: self.episode,
                navigation: $navigation
            )
            .focused($focus, equals: .media(self.episode.id))
            .offset(y: self.isFocused ? -16 : 0)
            .animation(.easeOut(duration: 0.5), value: self.isFocused)
            .onMoveCommand { direction in
                if direction == .up, let seasonID = (self.seasons.first { $0.episodes.contains { $0.id == self.episode.id } }?.id) {
                    self.focus = .season(seasonID)
                }
            }

            Button { self.showDetails = self.episode.overview != nil }
            label: {
                VStack(alignment: .leading) {
                    // Season and episode number
                    HStack(spacing: 0) {
                        if let season = (self.seasons.first { $0.episodes.contains { $0.id == self.episode.id } }) {
                            Text("\(season.title), Episode \(self.episode.episodeNumber)")
                        }
                        else { Text("Episode \(self.episode.episodeNumber)") }
                        Spacer()
                    }
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .opacity(self.episode.overview != nil ? 0.5 : 1)

                    if let overview = self.episode.overview {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(overview)
                                .lineLimit(5)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .sheet(isPresented: $showDetails) {
                            VStack {
                                Spacer()
                                MediaLogoView(media: self.media, streamingService: self.streamingService)
                                    .padding()
                                Spacer()
                                Text(overview)
                                    .padding()
                                Spacer()
                            }
                        }
                    } else {
                        Text("No description available")
                            .foregroundStyle(.tertiary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(width: 400, height: 225)
                .padding(16)
                .background {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.white.opacity(self.isFocused ? 0.1 : 0))
                }
                .padding(-16)
            }
            .buttonStyle(.plain)
            .focused($focus, equals: .episodeDetails(self.episode.id))
        }
    }
}

// MARK: Episode thumbnail navigator
/// An episode's thumbnail as a card button that starts playback from its saved resume point. Episodes without a source do nothing, but
/// remain focusable so any auto-selections still work, and displayed as unavailable
fileprivate struct EpisodeNavigationView: View {
    /// Show the episode belongs to
    let media: any MediaMetadataProtocol
    /// Source to play. `nil` for episodes that can't be played (missing or unaired)
    let mediaSource: (any MediaSourceProtocol)?
    /// Streaming service used for artwork and playback
    let streamingService: PlayerProviding & MediaImageProviding
    /// Every season, handed to the player for autoplay and the episode picker
    let seasons: [any TVSeasonProtocol]
    /// Episode being represented
    let episode: any TVEpisodeProtocol

    /// App navigation, used to push the player
    @Binding var navigation: NavigationPath

    @Environment(SettingsModel.self) var settings: SettingsModel

    var body: some View {
        Button {
            guard let mediaSource = self.mediaSource else { return }
            self.navigation.append(
                TVPlayerViewModel(
                    media: self.media,
                    mediaSource: mediaSource,
                    startTime: CMTimeMakeWithSeconds(mediaSource.startPoint, preferredTimescale: 1),
                    streamingService: self.streamingService,
                    seasons: self.seasons,
                    settingsModel: self.settings
                )
            )
        } label: {
            VStack(spacing: 0) {
                if !self.settings.loadThumbnailArt { Spacer(minLength: 0) }
                MediaArtView(media: self.episode, streamingService: self.streamingService, title: self.episode.title)
                    .clipped()
                    .opacity(self.mediaSource == nil ? 0.4 : 1)
                    .overlay {
                        if self.mediaSource == nil {
                            VStack {
                                Image(systemName: "play.slash")
                                    .font(.largeTitle)
                                    .accessibilityLabel("\(self.episode.title) has no media sources")
                                Text("No Media Sources")
                                    .padding(.top)
                            }
                        }
                    }
                if self.settings.loadThumbnailArt {
                    Text(self.episode.title)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding()
                }
                Spacer(minLength: 0)
            }
            .frame(width: 400, height: 325)
            .background(.ultraThinMaterial)
        }
        .buttonStyle(.card)
    }
}

/// Types of buttons available on the `TVShowDetailView`
///
/// Focus on `.play` keeps the bottom shelf hidden and the background sharp; focus on anything else reveals the shelf and blurs the
/// background. The associated IDs let focus move to one specific season or episode rather than the row as a whole.
fileprivate enum ButtonType: Hashable {
    /// The play button or play menu
    case play
    /// A season tab, identified by season ID
    case season(String)
    /// An episode card's thumbnail, identified by episode ID
    case media(String)
    /// An episode card's summary button, identified by episode ID
    case episodeDetails(String)
    /// The description panel
    case overview
    /// The genres, release, and maturity panel
    case metadata
    /// The cast and crew row
    case person
}

// MARK: Previews
// AI Generated
#if DEBUG
#Preview("Play Buttons") {
    @Previewable @State var navigation = NavigationPath()
    // Loading, error, no playable episodes, unwatched, resume, multiple unwatched sources, and multiple partially watched sources
    let statuses: [TVSeasonsStatus] = [
        .loading,
        .error(NetworkError.decodeJSONFailed(nil, url: nil)),
        .complete([]),
        .complete(previewSeasons()),
        .complete(previewSeasons(startPoint: 754)),
        .complete(previewSeasons(sourcesPerEpisode: 2)),
        .complete(previewSeasons(startPoint: 754, sourcesPerEpisode: 2))
    ]
    VStack(spacing: 20) {
        ForEach(statuses.indices, id: \.self) { index in
            PlayNavigationView(
                navigation: $navigation,
                media: previewShow(),
                seasons: statuses[index],
                streamingService: PreviewStreamingService()
            )
        }
    }
    .previewEnvironment()
}

#Preview("Season Selectors") {
    VStack {
        let seasons = previewSeasons()
        HStack(spacing: 5) {
            Text("Season Picker Idle")
                .frame(width: 275)
            PreviewFocusHost { focus, _ in
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        HStack {
                            SeasonSelectorView(seasons: seasons, focus: focus, scrollProxy: proxy, highlightedSeasonID: seasons[1].id)
                        }
                    }
                    .scrollClipDisabled()
                    .padding(32)
                }
            }
        }
        HStack(spacing: 5) {
            Text("Season Picker Active")
                .frame(width: 275)
            PreviewFocusHost { focus, _ in
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        HStack {
                            SeasonSelectorView(
                                seasons: seasons,
                                focus: focus,
                                scrollProxy: proxy,
                                highlightedSeasonID: seasons[1].id,
                                enablesAllSeasons: true
                            )
                        }
                    }
                    .scrollClipDisabled()
                    .padding(32)
                }
            }
        }
    }
    .previewEnvironment()
}

#Preview("Episode Selector") {
    // Drop the last episode to make room for a title-only one
    let seasons = previewSeasons()
    let artSeasons: [any TVSeasonProtocol] = [seasons[0], TVSeason(title: seasons[1].title, episodes: [seasons[1].episodes[0]])]
    let titleOnlySeasons: [any TVSeasonProtocol] = [
        TVSeason(title: seasons[1].title, episodes: [
            TVEpisode(
                id: "S2E2",
                title: "Title Only Episode",
                episodeNumber: 2,
                mediaSources: [PreviewMediaSource(name: "Version 1", duration: 45 * 60)],
                overview: nil,
                people: []
            )
        ])
    ]
    PreviewFocusHost { focus, navigation in
        ScrollView(.horizontal) {
            LazyHStack {
                EpisodeSelectorView(
                    media: previewShow(),
                    seasons: artSeasons,
                    streamingService: PreviewStreamingService(),
                    focus: focus,
                    navigation: navigation
                )
                EpisodeSelectorView(
                    media: previewShow(),
                    seasons: titleOnlySeasons,
                    streamingService: PreviewStreamingService(),
                    focus: focus,
                    navigation: navigation
                )
                .previewEnvironment(loadThumbnailArt: false)
            }
        }
        .scrollClipDisabled()
        .padding()
    }
    .previewEnvironment()
}

/// Owns the focus and navigation state that sub-views bind to. `@Previewable @FocusState` can't be used here since `ButtonType`'s
/// `Hashable` conformance is main actor-isolated
fileprivate struct PreviewFocusHost<Content: View>: View {
    @FocusState private var focus: ButtonType?
    @State private var navigation = NavigationPath()
    /// Builds the previewed view from the focus and navigation bindings
    let content: (FocusState<ButtonType?>.Binding, Binding<NavigationPath>) -> Content

    var body: some View { self.content($focus, $navigation) }
}

/// Two seasons of two episodes covering each combination of media sources and overview. Season 1's episodes are playable, season 2's
/// aren't. Each season's first episode has an overview, its second doesn't.
/// - Parameters:
///   - startPoint: Resume point of every source, in seconds
///   - sourcesPerEpisode: Number of media sources on each playable episode
fileprivate func previewSeasons(startPoint: TimeInterval = 0, sourcesPerEpisode: Int = 1) -> [any TVSeasonProtocol] {
    (1...2).map { season in
        TVSeason(title: "Season \(season)", episodes: (1...2).map { number in
            let isPlayable = season == 1
            let hasOverview = number == 1
            return TVEpisode(
                id: "S\(season)E\(number)",
                title: isPlayable ? "Episode \(number)" : "Unaired Episode \(number)",
                episodeNumber: number,
                mediaSources: isPlayable ? (1...sourcesPerEpisode).map {
                    PreviewMediaSource(name: "Version \($0)", startPoint: startPoint, duration: 45 * 60)
                } : [],
                overview: hasOverview ? "Our heroes face a new challenge that tests their friendship and resolve." : nil,
                people: []
            )
        })
    }
}

/// A placeholder show
fileprivate func previewShow() -> PreviewMedia {
    PreviewMedia(title: "Preview Show", genres: ["Comedy", "Drama"], maturity: "TV-14", duration: .seconds(45 * 60))
}
#endif
