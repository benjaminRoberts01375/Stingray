//
//  MetadataView.swift
//  Stingray
//
//  Created by Ben Roberts on 6/15/26.
//

import SwiftUI

/// Displays a synopsis of the provided media
public struct MediaOverviewView: View {
    @Environment(ThemeModel.self) private var theme

    /// Whether the overview currently has focus
    @FocusState private var isFocused: Bool

    /// What to read the synopsis from
    public let media: any MediaMetadataProtocol

    public var body: some View {
        Button { } label: {
            VStack(alignment: .leading) {
                if !self.media.description.isEmpty {
                    Text("Description")
                        .font(.headline.bold())
                        .lineLimit(2)
                        .foregroundStyle(self.isFocused ? AnyShapeStyle(.black) : self.theme.currentTheme.header2)
                    Text(self.media.description)
                        .multilineTextAlignment(.leading)
                }
                else {
                    Text("No description available")
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .focused($isFocused, equals: true)
    }
}

/// Displays data about the provided media
public struct MediaMetadataView: View {
    @Environment(ThemeModel.self) private var theme

    /// Whether the metadata currently has focus
    @FocusState private var isFocused: Bool

    /// What to read metadata for
    public let media: any MediaMetadataProtocol

    public var body: some View {
        Button { } label: {
            VStack(alignment: .leading, spacing: 16) {
                if !self.media.genres.isEmpty || self.media.releaseDate != nil || self.media.maturity != nil {
                    if !self.media.genres.isEmpty {
                        VStack(alignment: .leading) {
                            Text("Genres")
                                .font(.headline.bold())
                                .lineLimit(2)
                                .foregroundStyle(self.isFocused ? AnyShapeStyle(.black) : self.theme.currentTheme.header2)
                            Text(self.media.genres.joined(separator: ", "))
                                .multilineTextAlignment(.leading)
                        }
                    }
                    if let releaseDate = self.media.releaseDate {
                        VStack(alignment: .leading) {
                            Text("Released")
                                .font(.headline.bold())
                                .lineLimit(2)
                                .foregroundStyle(self.isFocused ? AnyShapeStyle(.black) : self.theme.currentTheme.header2)
                            Text(String(Calendar.current.component(.year, from: releaseDate)))
                                .lineLimit(1)
                        }
                    }
                    if let maturity = self.media.maturity {
                        Text("Maturity")
                            .font(.headline.bold())
                            .lineLimit(1)
                            .foregroundStyle(self.isFocused ? AnyShapeStyle(.black) : self.theme.currentTheme.header2)
                        Text(maturity)
                            .lineLimit(1)
                    }
                }
                else {
                    Text("No metadata available")
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .focused($isFocused, equals: true)
    }
}

// MARK: Previews
// AI Generated
#if DEBUG
#Preview("Overview") {
    HStack(alignment: .top, spacing: 40) {
        VStack {
            Text("Available Description")
            MediaOverviewView(media: PreviewMedia())
        }
        VStack {
            Text("No Description")
            MediaOverviewView(media: PreviewMedia(description: ""))
        }
    }
    .frame(height: 400)
    .padding()
    .previewEnvironment()
}

#Preview("Metadata") {
    HStack(alignment: .top, spacing: 40) {
        VStack {
            Text("Available Metadata")
            MediaMetadataView(media: PreviewMedia())
        }
        VStack {
            Text("No Metadata")
            MediaMetadataView(media: PreviewMedia(genres: [], maturity: nil, releaseDate: nil))
        }
    }
    .frame(height: 400)
    .padding()
    .previewEnvironment()
}
#endif
