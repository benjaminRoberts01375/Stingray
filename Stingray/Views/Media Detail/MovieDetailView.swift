//
//  MovieDetailView.swift
//  Stingray
//
//  Created by Ben Roberts on 6/15/26.
//

import AVKit
import BlurHashKit
import SwiftUI

// MARK: Main view
/// A movie's detail screen: logo over backdrop art, with a bottom shelf of metadata, special features, and cast that slides up
/// on focus.
public struct MovieDetailView: View {
    @Environment(SettingsModel.self) private var settings
    @Environment(ThemeModel.self) private var theme

    /// Blurs the backdrop once focus leaves the play button
    @State private var shouldBackgroundBlur: Bool = false
    /// Slides the metadata shelf up once focus leaves the play button
    @State private var shouldRevealBottomShelf: Bool = false
    /// Which element has focus. Drives both the blur and the shelf
    @FocusState private var focus: ButtonType?

    /// App navigation, used to push the player
    @Binding public var navigation: NavigationPath

    /// Movie that contains content to play
    public let media: any MovieProtocol
    /// Streaming service the user is using
    public let streamingService: MediaImageProviding & PlayerProviding & MediaProviding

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
                PlayNavigationView(navigation: $navigation, media: self.media, streamingService: self.streamingService)
                    .id("Play-button-view")
                    .focused($focus, equals: .play)
                    .frame(maxWidth: .infinity) // Spans the full width so the focus engine catches it
                    .focusSection()

                // Metadata
                // Skipped entirely when both panels would only show their "not available" placeholders
                if !self.media.description.isEmpty ||
                    !self.media.genres.isEmpty || self.media.releaseDate != nil || self.media.maturity != nil {
                    HStack(alignment: .top) {
                        MediaOverviewView(media: self.media)
                            .focused($focus, equals: .overview)
                        MediaMetadataView(media: self.media)
                            .focused($focus, equals: .metadata)
                    }
                }

                // Special features
                SpecialFeaturesView(navigation: self.$navigation, streamingService: self.streamingService, media: self.media)
                    .focused($focus, equals: .specialFeatures)

                // People
                if !self.media.people.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("People")
                            .font(.title3.bold())
                            .foregroundStyle(self.theme.currentTheme.header1)
                            .padding(.top)
                        PeopleBrowserView(people: self.media.people, streamingService: streamingService, navigation: $navigation)
                            .focused($focus, equals: .people)
                    }
                }
            }
            .contentMargins(.bottom, 60, for: .scrollContent)
            .scrollClipDisabled()
            .padding(32)
            .offset(y: shouldRevealBottomShelf ? 0 : 500)
            .animation(.spring(.smooth), value: shouldRevealBottomShelf)
        }
        .ignoresSafeArea()
        .colorScheme(self.settings.loadMediaBackgroundArt ? .dark : self.theme.currentTheme.colorScheme)
        .defaultFocus($focus, .play, priority: .userInitiated)
        .onChange(of: self.focus) { _, newValue in
            switch newValue {
            case .play:
                self.shouldRevealBottomShelf = false
                self.shouldBackgroundBlur = false
            case .metadata, .overview, .people, .specialFeatures:
                self.shouldRevealBottomShelf = true
                self.shouldBackgroundBlur = true
            case nil: break
            }
        }
    }
}

// MARK: Play button
/// Button for beginning playback. Renders a plain button for a single unwatched version, and a menu otherwise, splitting
/// into Resume and Restart sections once any version has progress.
fileprivate struct PlayNavigationView: View {
    @Environment(SettingsModel.self) var settings: SettingsModel

    /// App navigation, used to push the player
    @Binding var navigation: NavigationPath

    /// Movie being played
    public let media: any MovieProtocol
    /// Streaming service used to start playback
    public let streamingService: PlayerProviding & MediaImageProviding

    /// Pushes the movie player for one version at a given position.
    /// - Parameters:
    ///   - mediaSource: Version to play
    ///   - startPoint: Where to begin, in seconds. Pass `.zero` to restart
    func navigateToPlayer(for mediaSource: any MediaSourceProtocol, startPoint: TimeInterval) {
        self.navigation.append(
            MoviePlayerViewModel(
                settingsModel: self.settings,
                streamingService: self.streamingService,
                media: media,
                mediaSource: mediaSource,
                startTime: CMTimeMakeWithSeconds(startPoint, preferredTimescale: 1)
            )
        )
    }

    private func navigate(mediaSource: any MediaSourceProtocol, restart: Bool) {
        self.navigation.append(
            MoviePlayerViewModel(
                settingsModel: self.settings,
                streamingService: self.streamingService,
                media: self.media,
                mediaSource: mediaSource,
                startTime: restart ? .zero : CMTimeMakeWithSeconds(mediaSource.startPoint, preferredTimescale: 1)
            )
        )
    }

    var body: some View {
        if self.media.mediaSources.isEmpty { // No media sources
            Button { }
            label: { Label("No Media Sources Available", systemImage: "photo.slash.fill") }
        }
        else if self.media.mediaSources.count == 1, let mediaSource = self.media.mediaSources.first { // 1 media source
            if mediaSource.startPoint == .zero { // Single media is unwatched
                Button { self.navigate(mediaSource: mediaSource, restart: true) }
                label: { Label(self.media.title, systemImage: "play.fill") }
            }
            else { // Single media has been partially watched
                Menu(self.media.title, systemImage: "play") {
                    Button { self.navigate(mediaSource: mediaSource, restart: false) }
                    label: {
                        Label("Resume \(self.media.title)", systemImage: "play.fill")
                        Text("Continue from \(String(from: mediaSource.startPoint))")
                    }
                    Button { self.navigate(mediaSource: mediaSource, restart: true) }
                    label: { Label("Restart \(self.media.title)", systemImage: "memories") }
                }
            }
        }
        else { // Multiple media sources
            let (unwatched, partiallyWatched) = self.media.mediaSources.splitFilter({ $0.startPoint == .zero })
            if partiallyWatched.isEmpty { // No version of this episode has been watched
                Menu(self.media.title, systemImage: "play.square.stack") {
                    ForEach(unwatched, id: \.id) { mediaSource in
                        Button { self.navigate(mediaSource: mediaSource, restart: true) }
                        label: { Label(mediaSource.name, systemImage: "play.fill") }
                    }
                }
            }
            else { // Some version of this episode has already been watched
                Menu(self.media.title, image: .backwardFrameSquareStackFill) {
                    Section("Resume") {
                        ForEach(partiallyWatched, id: \.id) { mediaSource in
                            Button { self.navigate(mediaSource: mediaSource, restart: false) }
                            label: {
                                Label(mediaSource.name, systemImage: "play.fill")
                                Text("Continue from \(String(from: mediaSource.startPoint))")
                            }
                            .id(mediaSource.id)
                        }
                    }
                    Section("Restart") {
                        ForEach(self.media.mediaSources, id: \.id) { mediaSource in
                            Button { self.navigate(mediaSource: mediaSource, restart: true) }
                            label: { Label(mediaSource.name, systemImage: "backward.frame.fill") }
                                .id(mediaSource.id)
                        }
                    }
                }
            }

        }
    }
}

/// Types of buttons available on the `MovieDetailView`
fileprivate enum ButtonType: Hashable {
    /// The play button or play menu
    case play
    /// The description panel
    case overview
    /// The genres, release, and maturity panel
    case metadata
    /// The cast and crew row
    case people
    /// One of the special features rows
    case specialFeatures
}

// MARK: Previews
// AI Generated
#if DEBUG
#Preview("Play Buttons") {
    @Previewable @State var navigation = NavigationPath()
    // No sources, unwatched, resume, multiple unwatched sources, and multiple sources with one partially watched
    let sourceSets: [[any MediaSourceProtocol]] = [
        [],
        [PreviewMediaSource(name: "Version 1", startPoint: 0)],
        [PreviewMediaSource(name: "Version 1", startPoint: 754)],
        [PreviewMediaSource(name: "Version 1", startPoint: 0), PreviewMediaSource(name: "Version 2", startPoint: 0)],
        [PreviewMediaSource(name: "Version 1", startPoint: 754), PreviewMediaSource(name: "Version 2", startPoint: 0)]
    ]
    VStack(spacing: 20) {
        ForEach(sourceSets.indices, id: \.self) { index in
            PlayNavigationView(
                navigation: $navigation,
                media: PreviewMovie(mediaSources: sourceSets[index]),
                streamingService: PreviewStreamingService()
            )
        }
    }
    .previewEnvironment()
}

/// A placeholder movie with media sources, forwarding its metadata to `PreviewMedia`
fileprivate final class PreviewMovie: MovieProtocol {
    let pixelCounts: Set<Int> = [1920 * 1080]

    private let base = PreviewMedia()
    let mediaSources: [any MediaSourceProtocol]

    var id: String { self.base.id }
    var parentID: String { self.base.parentID }
    var title: String { self.base.title }
    var sortTitle: String { self.base.sortTitle }
    var genres: Set<String> {
        get { self.base.genres }
        set { self.base.genres = newValue }
    }
    var maturity: String? { self.base.maturity }
    var releaseDate: Date? { self.base.releaseDate }
    var duration: Duration? { self.base.duration }
    var description: String { self.base.description }
    var people: [any MediaPersonProtocol] { self.base.people }
    var tagline: String? { self.base.tagline }
    var imageBlurHashes: (any MediaImagesProtocol)? { self.base.imageBlurHashes }
    var imageTags: (any MediaImagesProtocol)? { self.base.imageTags }
    var specialFeatures: SpecialFeaturesStatus {
        get { self.base.specialFeatures }
        set { self.base.specialFeatures = newValue }
    }

    var chapters: [any MediaChapterProtocol] = [
        MediaChapter(title: "Chapter 1", startPoint: 0, index: 0),
        MediaChapter(title: "Chapter 2", startPoint: 10, index: 1),
        MediaChapter(title: "Chapter 3", startPoint: 20, index: 2)
    ]

    /// Creates a placeholder movie
    /// - Parameter mediaSources: Versions of the movie
    init(mediaSources: [any MediaSourceProtocol]) { self.mediaSources = mediaSources }
}
#endif
