//
//  SearchView.swift
//  Stingray
//
//  Created by Ben Roberts on 12/12/25.
//

import SwiftUI

/// Fuzzy search across every downloaded library, reusing the library grid for its results.
public struct SearchView: View {
    @Environment(SettingsModel.self) private var settings: SettingsModel

    @State private var searchText: String

    @Binding public var navigation: NavigationPath

    /// Streaming service supplying the libraries to search and the result artwork
    public var streamingService: LibraryProviding & MediaImageProviding
    /// Union of genres across every library, snapshotted at init to populate the filter menu
    public let availableGenres: Set<String>
    /// Union of maturity ratings across every library, snapshotted at init to populate the filter menu
    public let availableMaturityRatings: Set<String>
    /// Search results given the current library status and search term
    public var searchResults: SearchStatus { return self.search() }

    /// Search results
    public enum SearchStatus {
        /// Found search results
        case found([MediaStorage])
        /// None were found, but some may be found soon
        case temporarilyNotFound
        /// Nothing was found, and nothing will be found
        case notFound
        /// No search attempt has been made
        case empty
    }

    /// Creates the search tab, collecting the available filters from whatever libraries have loaded so far.
    /// - Parameters:
    ///   - streamingService: Streaming service to search
    ///   - navigation: App navigation, forwarded to each result card
    public init(
        streamingService: LibraryProviding & MediaImageProviding,
        navigation: Binding<NavigationPath>
    ) {
        self._navigation = navigation
        self.streamingService = streamingService
        self.searchText = ""

        switch self.streamingService.libraryStatus {
        case .partial(let libraries, _), .complete(let libraries, _):
            var genres: Set<String> = []
            var maturityReating: Set<String> = []
            for library in libraries {
                genres.formUnion(library.genres)
                maturityReating.formUnion(library.maturity)
            }
            self.availableGenres = genres
            self.availableMaturityRatings = maturityReating
        default:
            self.availableGenres = []
            self.availableMaturityRatings = []
        }
    }

    /// Finds every downloaded media item that matches the current search text
    /// - Returns: Every match, or a status explaining why there are none
    public func search() -> SearchStatus {
        // Looked up with the user's locale each search, so changing their language takes effect immediately
        let connectorWord = String(localized: "and")
        let query = SearchQuery(self.searchText, connectorWord: connectorWord)
        if query.text.isEmpty { return .empty }

        // Get all the media for each of the libraries
        var matchingMedia: [MediaStorage] = []
        switch self.streamingService.libraryStatus {
        case .unloaded, .loading: return .temporarilyNotFound
        case .complete where self.streamingService.libraryStatus.failed: return .notFound // Failed to sync
        case .partial(let libraries, _), .complete(let libraries, _):
            for library in libraries.compactMap(\.media) {
                switch library {
                case .complete(let medias, _), .partial(let medias, _): // We have at least some media to search for
                    matchingMedia += medias.filter { self.isMatch($0, for: query) }
                case .unloaded, .loading: break
                }
            }
        }

        return matchingMedia.isEmpty ? .notFound : .found(matchingMedia)
    }

    /// Checks a single piece of media against the query
    /// - Parameters:
    ///   - media: Media to check
    ///   - query: What the user searched for
    /// - Returns: True if the media is relevant to the query
    private func isMatch(_ media: MediaStorage, for query: SearchQuery) -> Bool {
        if query.matches(anyOf: [media.title, media.sortTitle]) { return true }

        // Optionally search through episodes
        if !self.settings.searchEpisodeTitles { return false }
        guard case .tvShow(let tvShow) = media,
              case .complete(let seasons) = tvShow.seasons
                else { return false }

        return query.matches(anyOf: seasons.flatMap { $0.episodes.map(\.title) })
    }

    public var body: some View {
        ScrollView {
            switch searchResults {
            case .found(let allMedia):
                FilteredMediaGridView(
                    availableGenres: self.availableGenres,
                    availableMaturityRatings: self.availableMaturityRatings,
                    streamingService: self.streamingService,
                    allMedia: allMedia,
                    navigation: $navigation,
                    additionalButtons: { }
                )
            case .temporarilyNotFound: LoadingView("Not found yet, but we're still getting your media...")
            case .notFound: Text("No results for \"\(self.searchText)\"")
            case .empty: EmptyView()
            }
            LibrariesInfoView(streamingService: self.streamingService)
        }
        .searchable(text: $searchText)
    }
}

/// What the user searched for, normalized and ready to be compared against media
fileprivate struct SearchQuery {
    /// The normalized search text
    let text: String
    /// The individual words in ``text``
    private let words: [String]
    /// How many typos a match may contain. Short searches allow none, otherwise a couple of letters would match nearly everything
    private let allowedTypos: Int
    /// The user's normalized word for "and", ignored in both the search and the titles it's compared against
    private let connectorWord: String

    /// Normalizes what the user typed so it can be compared against titles.
    /// - Parameters:
    ///   - rawText: Search text exactly as the user typed it
    ///   - connectorWord: The word for "and" in the user's language
    init(_ rawText: String, connectorWord: String) {
        self.connectorWord = connectorWord.normalizeForSearch()
        self.text = rawText.normalizeForSearch(ignoring: self.connectorWord)
        self.words = self.text.split(separator: " ").map { $0.base }

        // Setup max typos
        if rawText.count < 4 { self.allowedTypos = 0 }
        else if rawText.count >= 4 && rawText.count < 8 { self.allowedTypos = 1 }
        else { self.allowedTypos = 2 }
    }

    /// Checks whether the query matches at least one of several titles (ex. display title and sort title, or episode titles)
    /// - Parameter titles: Titles to compare against
    /// - Returns: True if any title matches
    func matches(anyOf titles: [String]) -> Bool {
        titles.contains { self.matches($0) }
    }

    /// Checks whether the query matches a single title.
    /// - Parameter title: Title to compare against
    /// - Returns: True if the title matches
    private func matches(_ title: String) -> Bool {
        let title = title.normalizeForSearch(ignoring: self.connectorWord)

        // "Does some word start with the search query?"
        let titleWords = title.split(separator: " ")
        let allWordsMatch = self.words.allSatisfy { word in
            return titleWords.contains { $0.hasPrefix(word) }
        }

        if allWordsMatch { return true }

        // Otherwise the search can be anywhere in the title, give or take a few typos. Ex. "trix" or "matrx" for "The Matrix"
        return self.text.calculateTypos(whenFoundIn: title) <= self.allowedTypos
    }
}

#if DEBUG
// The search text is private state, so these show the screen before anything has been typed
// I had these made by AI, but they're kinda crap because that's the next update's problem :)
#Preview("Libraries Loaded") {
    NavigationStack {
        SearchView(streamingService: PreviewLibraryService(), navigation: .constant(NavigationPath()))
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
}

#Preview("Libraries Loading") {
    NavigationStack {
        SearchView(streamingService: PreviewLibraryService(libraryStatus: .loading), navigation: .constant(NavigationPath()))
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
}
#endif
