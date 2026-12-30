//
//  MediaCardView.swift
//  Stingray
//
//  Created by Ben Roberts on 11/14/25.
//

import BlurHashKit
import SwiftUI

public struct MediaCardView: View {
    @Environment(SettingsModel.self) private var settings
    @Environment(ThemeModel.self) private var theme

    @Binding public var navigation: NavigationPath

    public static let minimumDimension: CGFloat = 200
    /// Does not include height of text
    public static let maximumDimension: CGFloat = 300

    public let media: MediaStorage
    public let url: URL?
    public let reserveTextSpace: Bool
    public let size: CGSize

    /// Dictates the desired scale of the MediaCard
    public enum Scale {
        case full, shelf
    }

    private var blurSize: CGSize { self.size / 10 }

    /// Creates a button based on the media's available art. This button navigates to the media's detail view
    /// - Parameters:
    ///   - media: Media to display and navigate on
    ///   - streamingService: Streaming service to derrive URLs from
    ///   - navigation: The app's `NavigationPath`
    ///   - reserveTextSpace: Allow the MediaCard to reserve the maximum amount of space for text
    ///   - scale: Desired size of this media card
    /// - Note: While navigation is optional, this is purely for display purposes and should be filled in.
    public init(
        media: MediaStorage,
        streamingService: MediaImageProviding,
        navigation: Binding<NavigationPath>? = nil,
        reserveTextSpace: Bool = true,
        scale: Scale = .full
    ) {
        self.media = media
        self._navigation = navigation ?? .constant(NavigationPath())
        self.reserveTextSpace = reserveTextSpace

        let cardSize = Self.size(for: media.mediaType, size: scale)
        self.size = cardSize
        if let mediaID = media.id {
            self.url = streamingService.getImageURL(imageType: .primary, mediaID: mediaID, width: Int(cardSize.width * 2))
        }
        else { self.url = nil }
    }

    /// Get the size for any media type
    /// - Parameter mediaType: Media type to get the size for
    /// - Parameter size: Intended use case for this MediaCard
    /// - Returns: Size
    public static func size(for mediaType: MediaStorage.MediaType, size: Scale) -> CGSize {
        let baseHeight: Int = switch size {
        case .full: 300
        case .shelf: 225
        }

        switch mediaType {
        case .movie, .tvShow, .collection: return CGSize(width: baseHeight / 3 * 2, height: baseHeight) // 2:3
        case .subFolder, .homeVideo, .error: return CGSize(width: baseHeight / 3 * 4, height: baseHeight) // 4:3
        case .episode, .library: return CGSize(width: baseHeight / 9 * 16, height: baseHeight) // 16:9
        case .example: return CGSize(width: 150, height: 200) // Different height since this doesn't go in libraries
        }
    }

    public var body: some View {
        Button { self.navigation.append(self.media) }
        label: {
            VStack(alignment: .center, spacing: 0) {
                if self.settings.loadThumbnailArt {
                    if media.imageTags?.primary != nil {
                        AsyncBlurImageView(
                            blurHash: self.media.imageBlurHashes?.primary,
                            blurSize: self.blurSize,
                            imageURL: self.url,
                            scaleType: .fill
                        )
                        .frame(width: self.size.width, height: self.size.height)
                    }
                    else {
                        MediaCardNoImageView()
                            .frame(width: self.size.width, height: self.size.height)
                    }
                    MediaCardTitleTextView(title: self.media.title, reserveTextSpace: self.reserveTextSpace)
                        .frame(width: self.size.width)
                }
                else {
                    MediaCardAccessibleTextView(title: self.media.title)
                        .frame(width: self.size.width, height: self.size.height)
                }
            }
            .background(.ultraThinMaterial)
        }
        .buttonStyle(.card)
    }
}

fileprivate struct MediaCardTitleTextView: View {
    @Environment(ThemeModel.self) private var theme

    /// Title of the media being presented
    var title: String

    /// Reserve 2 lines of vertical space to display the title. False if we really need all the space we can get
    var reserveTextSpace: Bool

    var body: some View {
        Spacer(minLength: 0)
        Text(self.title)
            .multilineTextAlignment(.center)
            .lineLimit(2, reservesSpace: self.reserveTextSpace)
            .truncationMode(.tail)
            .foregroundStyle(self.theme.currentTheme.header2)
            .frame(minHeight: 50)
        Spacer(minLength: 0)
    }
}

/// Large text used in the place of media art
fileprivate struct MediaCardAccessibleTextView: View {
    @Environment(ThemeModel.self) private var theme

    /// Title of the media being presented
    let title: String

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Text(self.title)
                .font(.system(size: 30))
                .bold()
                .multilineTextAlignment(.center)
                .truncationMode(.tail)
                .foregroundStyle(self.theme.currentTheme.header2)
                .padding(.horizontal)
            Spacer(minLength: 0)
        }
    }
}

/// Stand-in artwork for media the server has no poster for.
public struct MediaCardNoImageView: View {
    public var body: some View {
        ZStack {
            Color.gray.opacity(0.15)
            VStack(spacing: 8) {
                Image(systemName: "photo.slash")
                    .font(.system(size: 48))
                    .foregroundStyle(.secondary)
                    .accessibilityHint("Temporary placeholder for missing image", isEnabled: false)
                Text("No Image Available")
                    .multilineTextAlignment(.center)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: Previews
// AI Generated
#if DEBUG

#Preview {
    let longTitle = "The Extremely Long and Winding Title of a Very Adventurous Film"
    let padding: CGFloat = 20
    HStack(alignment: .center, spacing: 40) {
        VStack(spacing: padding) {
            MediaCardView(media: .movie(PreviewCardMovie(title: "Sintel")), streamingService: PreviewStreamingService())
                .fixedSize()
            Text("Normal Movie")
        }
        VStack(spacing: padding) {
            MediaCardView(media: .movie(PreviewCardMovie(title: longTitle)), streamingService: PreviewStreamingService())
                .fixedSize()
            Text("Long Movie Title")
        }
        VStack(spacing: padding) {
            MediaCardView(
                media: .movie(PreviewCardMovie(title: "Sintel", hasImage: false)),
                streamingService: PreviewStreamingService()
            )
            .fixedSize()
            Text("Missing Image")
        }
        VStack(spacing: padding) {
            MediaCardView(
                media: .movie(PreviewCardMovie(title: "Sintel")),
                streamingService: PreviewStreamingService(),
                scale: .shelf
            )
            .fixedSize()
            Text("Shelf")
        }
        VStack(spacing: padding) {
            MediaCardView(media: .error(MediaError.unknownMediaType("Preview")), streamingService: PreviewStreamingService())
                .fixedSize()
            Text("Error")
        }
    }
    .previewEnvironment()
    .background(.gray.opacity(0.2)) // For alignment checking
}

#Preview("Poster Art Disabled") {
    let longTitle = "The Extremely Long and Winding Title of a Very Adventurous Film"
    let padding: CGFloat = 20
    HStack(alignment: .center, spacing: 40) {
        VStack(spacing: padding) {
            MediaCardView(media: .movie(PreviewCardMovie(title: "Sintel")), streamingService: PreviewStreamingService())
            Text("Normal Movie")
        }
        VStack(spacing: padding) {
            MediaCardView(media: .movie(PreviewCardMovie(title: longTitle)), streamingService: PreviewStreamingService())
            Text("Long Movie Title")
        }
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(40)
    .previewEnvironment(loadThumbnailArt: false)
}

/// A placeholder movie that can pretend the server has no poster, forwarding its metadata to `PreviewMedia`
fileprivate final class PreviewCardMovie: MovieProtocol {
    private let base: PreviewMedia
    private let hasImage: Bool
    let mediaSources: [any MediaSourceProtocol] = []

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
    var imageBlurHashes: (any MediaImagesProtocol)? { self.hasImage ? self.base.imageBlurHashes : nil }
    var imageTags: (any MediaImagesProtocol)? { self.hasImage ? self.base.imageTags : nil }
    var specialFeatures: SpecialFeaturesStatus {
        get { self.base.specialFeatures }
        set { self.base.specialFeatures = newValue }
    }
    var chapters: [any MediaChapterProtocol] = []
    var pixelCounts: Set<Int> { self.base.pixelCounts }

    /// Creates a placeholder movie
    /// - Parameters:
    ///   - title: Title of the movie
    ///   - hasImage: Whether the server has a poster for this movie
    init(title: String, hasImage: Bool = true) {
        self.base = PreviewMedia(title: title)
        self.hasImage = hasImage
    }
}
#endif
