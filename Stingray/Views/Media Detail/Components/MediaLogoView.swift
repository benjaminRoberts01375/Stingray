//
//  MediaLogoView.swift
//  Stingray
//
//  Created by Ben Roberts on 6/15/26.
//

import SwiftUI

/// A media's logo art, tagline, and one-line metadata header.
/// Falls back to plain text when the server has no logo, or when the user has turned logos off for legibility.
public struct MediaLogoView: View {
    @Environment(SettingsModel.self) private var settings
    @Environment(ThemeModel.self) private var theme
    
    /// Controls the logo's fade-in once loaded
    @State private var logoOpacity: Double
    
    /// Media to display the logo and tagline for
    public let media: any MediaMetadataProtocol
    /// Logo artwork URL, resolved once at init
    public let logoImageURL: URL?
    
    /// Displays the logo for some media type
    /// - Parameters:
    ///   - media: Media to display the logo for
    ///   - streamingService: Streaming service to load image from
    public init(media: any MediaMetadataProtocol, streamingService: MediaImageProviding) {
        self.logoOpacity = 0
        self.media = media
        self.logoImageURL = streamingService.getImageURL(imageType: .logo, mediaID: media.id, width: 0)
    }
    
    public var body: some View {
        VStack(spacing: 15) {
            if logoImageURL != nil && !self.settings.replaceLogosWithText {
                AsyncImage(url: logoImageURL) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .opacity(logoOpacity)
                        .animation(.easeOut(duration: 0.5), value: logoOpacity)
                        .onAppear { logoOpacity = 1 }
                }
                placeholder: { EmptyView() }
                    .frame(width: 400)
            }
            else {
                Text(self.media.title)
                    .font(.title.bold())
                    .foregroundStyle(self.theme.currentTheme.header1)
            }
            if let tagline = self.media.tagline {
                Text(tagline)
                    .italic()
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 800, alignment: .center)
            }
            MediaLogoHeaderView(media: self.media)
        }
    }
}

/// Shows very basic metadata 
public struct MediaLogoHeaderView: View {
    /// Media to display info about
    public let media: any MediaMetadataProtocol

    public var body: some View {
        if self.media.maturity != nil || self.media.releaseDate != nil || !self.media.genres.isEmpty || self.media.duration != nil {
            let items: [String] = [
                self.media.maturity,
                self.media.releaseDate.map { String(Calendar.current.component(.year, from: $0)) },
                self.media.genres.isEmpty ? nil : self.media.genres.prefix(3).joined(separator: ", "),
                String(from: self.media.duration)
            ].compactMap { $0 }
            
            Text(items.joined(separator: " • "))
        }
        else { EmptyView() }
    }
}

// MARK: Previews
// AI Generated
#if DEBUG
#Preview("Logo") {
    MediaLogoView(media: fullMetadataMedia(), streamingService: PreviewStreamingService())
        .previewEnvironment()
}

#Preview("Text Fallback") {
    MediaLogoView(media: fullMetadataMedia(), streamingService: PreviewStreamingService(hasLogo: false))
        .previewEnvironment()
}

#Preview("Logos Replaced With Text") {
    MediaLogoView(media: fullMetadataMedia(), streamingService: PreviewStreamingService())
        .previewEnvironment(replaceLogosWithText: true)
}

#Preview("No Metadata") {
    MediaLogoView(
        media: PreviewMedia(genres: [], maturity: nil, releaseDate: nil, duration: nil, tagline: nil),
        streamingService: PreviewStreamingService(hasLogo: false)
    )
    .previewEnvironment()
}

/// A movie with more genres than the header shows, and a tagline long enough to wrap
fileprivate func fullMetadataMedia() -> PreviewMedia {
    PreviewMedia(
        genres: ["Action", "Adventure", "Fantasy", "Drama"],
        tagline: "A short tagline that is not so short and keeps running on longer than it was originally welcome but doesn't wait for " +
        "anyone to approve its crazy long nature and run-on-sentenceness"
    )
}
#endif
