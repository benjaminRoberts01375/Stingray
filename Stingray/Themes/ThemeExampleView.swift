//
//  ThemeExampleView.swift
//  Stingray
//
//  Created by Ben Roberts on 4/12/26.
//

import SwiftUI

/// A non-interactive preview of the current theme, showing a sample card alongside the theme's name and description.
/// Reads the theme from the environment, so wrapping it in `.environment(someThemeModel)` renders that theme instead of the
/// user's.
public struct ThemeExampleView: View {
    @Environment(ThemeModel.self) private var theme

    /// Placeholder media so the card has a title and artwork to render
    private let exampleMedia = MediaStorage.example(ExampleMedia(title: "Example"))
    /// Serves bundled sample posters in place of a real server
    private let exampleService = ExampleStreamingService()

    public var body: some View {
        HStack(alignment: .center, spacing: 20) {
            MediaCardView(
                media: self.exampleMedia,
                streamingService: self.exampleService,
                reserveTextSpace: false
            )
            .padding(.horizontal, 17)
            VStack(alignment: .leading) {
                Text(self.theme.currentTheme.representation.displayName)
                    .font(.title)
                    .fontWeight(.bold)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .foregroundStyle(self.theme.currentTheme.header1)
                Text("Ain't it great?")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundStyle(self.theme.currentTheme.header2)
                Text(self.theme.currentTheme.representation.description)
                    .foregroundStyle(self.theme.currentTheme.labelPrimary)
            }
            Spacer(minLength: 0)
        }
        .allowsHitTesting(false)
        .focusable(false)
    }
}

/// Some media designed to be displayed as an example
fileprivate final class ExampleMedia: MovieProtocol {
    public let sortTitle: String
    public let tagline: String?
    public let maturity: String?
    public let releaseDate: Date?
    public var genres: Set<String>
    public let duration: Duration?
    public let description: String
    public let people: [any MediaPersonProtocol]
    public let id: String
    public let parentID: String
    public let title: String
    public let imageBlurHashes: (any MediaImagesProtocol)?
    public let imageTags: (any MediaImagesProtocol)?
    public let mediaSources: [any MediaSourceProtocol]
    public var specialFeatures: SpecialFeaturesStatus
    public var chapters: [any MediaChapterProtocol]
    public let pixelCounts: Set<Int> = [1920 * 1080]

    public static func == (lhs: ExampleMedia, rhs: ExampleMedia) -> Bool {
        return lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) { hasher.combine(id) }

    /// Creates example media with fixed placeholder metadata, used by the theme previews.
    /// - Parameter title: Title to display
    public init(title: String) {
        self.title = title
        self.sortTitle = title
        self.tagline = "A short tagline"
        self.maturity = "NA"
        self.releaseDate = Date.now
        self.genres = ["Drama", "Fantasy"]
        self.duration = .seconds(90 * 60) // 90 minutes
        self.description = "A wonderful story"
        self.people = []
        self.id = UUID().uuidString
        self.parentID = UUID().uuidString
        self.imageBlurHashes = nil
        self.imageTags = MediaImages(thumbnail: "Example", logo: "Example", primary: "Example")
        self.mediaSources = []
        self.specialFeatures = .complete([])
        self.chapters = []
    }
}

/// Load example art work
fileprivate final class ExampleStreamingService: MediaImageProviding {
    public func getImageURL(imageType: MediaImageType, mediaID: String, width: Int) -> URL? {
        let poster: String = [
            "Agent-poster",
            "BBB-poster",
            "Charge-poster",
            "Coffee-poster",
            "Cosmos-poster",
            "Glass-poster",
            "Hero-poster",
            "Llama-poster",
            "Llama3-poster",
            "SF-poster",
            "Sintel-poster",
            "Spring-poster",
            "TOS-poster",
            "WingIt-poster"
        ].randomElement() ?? "Agent-poster"
        Log.debug("Loaded poster: \(poster)")
        return Bundle.main.url(forResource: poster, withExtension: "jpg")
    }

    public func getChapterImageURL(mediaID: String, chapterIndex: Int) -> URL? {
        let poster: String = [
            "Agent-poster",
            "BBB-poster",
            "Charge-poster",
            "Coffee-poster",
            "Cosmos-poster",
            "Glass-poster",
            "Hero-poster",
            "Llama-poster",
            "Llama3-poster",
            "SF-poster",
            "Sintel-poster",
            "Spring-poster",
            "TOS-poster",
            "WingIt-poster"
        ].randomElement() ?? "Agent-poster"
        Log.debug("Loaded poster: \(poster)")
        return Bundle.main.url(forResource: poster, withExtension: "jpg")
    }
}

#if DEBUG
#Preview("Deep Sea") {
    ThemeExamplePreviewView(theme: ThemeModel(darkTheme: .deepSea, lightTheme: .deepSea, colorScheme: .dark))
        .previewEnvironment()
}

#Preview("Beach") {
    ThemeExamplePreviewView(theme: ThemeModel(darkTheme: .beach, lightTheme: .beach, colorScheme: .light))
        .previewEnvironment()
}

#Preview("Synth") {
    ThemeExamplePreviewView(theme: ThemeModel(darkTheme: .retro, lightTheme: .retro, colorScheme: .dark))
        .previewEnvironment()
}

/// Frames a `ThemeExampleView` the way `SupportStingrayView` does, so the preview matches what the user sees
fileprivate struct ThemeExamplePreviewView: View {
    /// Theme to show
    let theme: ThemeModel

    var body: some View {
        ThemeExampleView()
            .padding(.vertical)
            .stingrayBackground()
            .colorScheme(self.theme.currentTheme.colorScheme)
            .environment(self.theme)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .shadow(radius: 15)
            .frame(width: 850, height: 280) // Roughly one of the three stacked examples on the support screen
            .padding(64)
    }
}
#endif
