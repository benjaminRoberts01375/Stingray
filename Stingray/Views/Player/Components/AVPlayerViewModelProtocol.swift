//
//  AVPlayerViewModelProtocol.swift
//  Stingray
//
//  Created by Ben Roberts on 7/4/26.
//

import AVFoundation
import AVKit

/// Chapter support for a player item, shown in tvOS's Chapters panel
public extension AVPlayerItem {
    /// Shows chapters in tvOS's Chapters panel.
    ///
    /// tvOS only reads the first marker group, and treats it as the chapter list when its title is `nil`.
    /// - Parameters:
    ///   - chapters: Chapters to show. Nothing is set when empty
    ///   - duration: Length of the content, used as the end of the final chapter
    ///   - thumbnails: Image data for each chapter, keyed by `MediaChapterProtocol.index`. Chapters without an entry show
    ///     only their title
    func setChapters(_ chapters: [any MediaChapterProtocol], duration: TimeInterval, thumbnails: [Int: Data] = [:]) {
        let sorted = chapters.sorted { $0.startPoint < $1.startPoint }
        let timescale: CMTimeScale = 600

        var markers: [AVTimedMetadataGroup] = []
        for (index, chapter) in sorted.enumerated() {
            // A chapter lasts until the next one starts, or until the content ends
            let end = index + 1 < sorted.count ? sorted[index + 1].startPoint : duration
            guard end > chapter.startPoint else { continue } // Zero-length ranges can't be navigated to

            var items = [Self.makeChapterMetadata(.commonIdentifierTitle, value: chapter.title as NSString)]
            if let thumbnail = thumbnails[chapter.index] {
                items.append(Self.makeChapterMetadata(.commonIdentifierArtwork, value: thumbnail as NSData))
            }

            let range = CMTimeRange(
                start: CMTime(seconds: chapter.startPoint, preferredTimescale: timescale),
                end: CMTime(seconds: end, preferredTimescale: timescale)
            )
            markers.append(AVTimedMetadataGroup(items: items, timeRange: range))
        }

        guard !markers.isEmpty else { return }
        self.navigationMarkerGroups = [AVNavigationMarkersGroup(title: nil, timedNavigationMarkers: markers)]
    }

    /// Downloads chapter thumbnails, then reapplies the chapters with them attached.
    ///
    /// Chapters should already be set with `setChapters` so titles show immediately. A chapter whose image fails to download
    /// keeps showing just its title.
    /// - Parameters:
    ///   - chapters: Chapters to show
    ///   - mediaID: ID of the item the chapters belong to (a movie or an episode, not a media source)
    ///   - duration: Length of the content
    ///   - streamingService: Generates the image URLs
    func addChapterThumbnails(
        for chapters: [any MediaChapterProtocol],
        mediaID: String,
        duration: TimeInterval,
        streamingService: any MediaImageProviding
    ) async {
        let requests: [(index: Int, url: URL)] = chapters.compactMap { chapter in
            streamingService.getChapterImageURL(mediaID: mediaID, chapterIndex: chapter.index).map { (chapter.index, $0) }
        }

        let thumbnails = await withTaskGroup(of: (Int, Data?).self) { group in
            for request in requests {
                group.addTask {
                    guard let (data, response) = try? await URLSession.shared.data(from: request.url),
                          (response as? HTTPURLResponse)?.statusCode == 200
                    else { return (request.index, nil) }
                    return (request.index, data)
                }
            }

            var result: [Int: Data] = [:]
            for await (index, data) in group { if let data { result[index] = data } }
            return result
        }

        guard !thumbnails.isEmpty, !Task.isCancelled else { return }
        self.setChapters(chapters, duration: duration, thumbnails: thumbnails)
    }

    /// Builds an immutable metadata item for a chapter marker
    /// - Parameters:
    ///   - identifier: What the value represents, ex. the title or the thumbnail
    ///   - value: The title string or image data
    /// - Returns: A metadata item with an undetermined language
    private static func makeChapterMetadata(
        _ identifier: AVMetadataIdentifier,
        value: NSCopying & NSObjectProtocol
    ) -> AVMetadataItem {
        let item = AVMutableMetadataItem()
        item.identifier = identifier
        item.value = value
        item.extendedLanguageTag = "und"
        return item.copy() as? AVMetadataItem ?? item
    }
}

/// Basic structure for a view model that a video player to make use of
public protocol AVPlayerViewModelProtocol {
    /// Current player that's rendering content
    var player: AVPlayer { get }
    /// Syncing player progress to the server
    var playerProgress: PlayerProtocol? { get }
    /// Media source that's currently playing
    var mediaSource: any MediaSourceProtocol { get }

    /// Creates a new player based on current state
    /// - Parameters:
    ///   - startTime: Where the video should start from
    ///   - videoID: Video stream identifier. Nil = existing video ID
    ///   - audioID: Audio stream identifier. Nil = existing audio ID
    ///   - subtitleID: Subtitle stream identifier (empty for no subtitles). Nil = existing subtitle ID
    ///   - bitrate: The video's bitrate in bits per second
    func newPlayer(
        startTime: CMTime,
        videoID: StreamTransitionType,
        audioID: StreamTransitionType,
        subtitleID: StreamTransitionType,
        bitrate: Int?
    )

    /// Change the speed of the player
    /// - Parameter speed: Speed to play at
    func changeSpeed(_ speed: PlaybackSpeed)
}
