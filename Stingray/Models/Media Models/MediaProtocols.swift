//
//  MediaProtocols.swift
//  Stingray
//
//  Created by Ben Roberts on 10/14/26.
//

import Foundation

/// General metadata that all media and media storage should have
public protocol MetadataProtocol: Identifiable, Displayable {
    /// Unique identifier for this media
    var id: String { get }
    /// The owner of this media
    var parentID: String { get }
    /// The name of the data
    var title: String { get }
    /// Title to use when running sorting algorithms
    var sortTitle: String { get }
    /// List of genres that describe the media. Ex `["Action", "Adventure", "Drama"]`
    var genres: Set<String> { get set }
    /// Total number of pixels for each media source
    var pixelCounts: Set<Int> { get }
}

/// The descriptive metadata shared by every kind of media, independent of how it is played.
public protocol MediaMetadataProtocol: Identifiable, MetadataProtocol {
    /// Rating of this media provided by the server. Ex PG, PG-13, R.
    var maturity: String? { get }
    /// Date the series first released. For shows with multiple episodes, this will be the date of the first episode.
    var releaseDate: Date? { get }
    /// Estimated runtime of the movie or per-episode.
    var duration: Duration? { get }
    /// A longer descriptor of the series
    var description: String { get }
    /// Those involved with the media in its entirety
    var people: [any MediaPersonProtocol] { get }
    /// Short descriptor of the media.
    var tagline: String? { get }
}

/// Media that can have special features. Ex. movies and TV shows, but not home videos.
public protocol SpecialFeaturesProtocol: AnyObject {
    /// Tracks if the special features have been fetched. If they have been successfully fetched, they'll available through this
    /// variable.
    var specialFeatures: SpecialFeaturesStatus { get set }
}

/// Describes how to hold data about a person for a piece of media
public protocol MediaPersonProtocol: Hashable {
    /// ID of the person
    var id: String { get }
    /// Person's full name
    var name: String { get }
    /// How they contributed to the media.
    var role: String { get }
    /// Preview hashes
    var imageHashes: (any MediaImagesProtocol)? { get }
    /// About the person
    var description: String? { get }
}

/// Track image IDs for a piece of media
public protocol MediaImagesProtocol {
    /// Thumbnail ID
    var thumbnail: String? { get }
    /// Logo ID
    var logo: String? { get }
    /// Primary image ID
    var primary: String? { get }
}

/// A simple protocol that ensures content has the expected image data.
public protocol Displayable: Identifiable {
    /// Set of strings to make a crude image with.
    var imageBlurHashes: (any MediaImagesProtocol)? { get }
    /// Set of strings to request fully detailed images with.
    var imageTags: (any MediaImagesProtocol)? { get }
    /// ID provided by the server.
    var id: String { get }
}

/// Special feature for a given media. Ex. BTS, extras, deleted scenes...
public protocol SpecialFeatureProtocol: Displayable {
    /// Feature type given by the server.
    var featureType: String { get }
    /// Data streams.
    var mediaSources: [any MediaSourceProtocol] { get }
}

/// Media contains at least one media source, like different versions of the same movie. Each version of the movie needs their own
/// video, audio, and subtitle streams, among other information.
public protocol MediaSourceProtocol: Identifiable {
    /// ID provided by the server
    var id: String { get }
    /// Name of the media source. Ex. different versions of the same movie.
    var name: String { get }
    /// All available video streams for the source.
    var videoStreams: [any MediaVideoStreamProtocol] { get }
    /// All available audio streams for the source. Ex. Different languages
    var audioStreams: [any MediaAudioStreamProtocol] { get }
    /// All available subtitle streams for the source. Ex. Different languages, signs and songs, etc.
    var subtitleStreams: [any MediaSubtitleStreamProtocol] { get }
    /// Where in the media source to begin playback.
    var startPoint: TimeInterval { get set }
    /// How long this media source is.
    var duration: TimeInterval { get }
}

/// Extend the MediaSourceProtocol to allow for getting similar streams
extension MediaSourceProtocol {
    /// Gets a streams based on stream type and title. This is good for having an existing stream for an episode, and finding a
    /// similar one for the next episode.
    /// - Parameters:
    ///   - baseStream: Initial stream to pull metadata from
    /// - Returns: A potential matching stream.
    public func getSimilarStream(from baseStream: any MediaVideoStreamProtocol) -> (any MediaVideoStreamProtocol)? {
        return self.videoStreams.first { $0.title == baseStream.title }
    }
    /// Gets a streams based on stream type and title. This is good for having an existing stream for an episode, and finding a
    /// similar one for the next episode.
    /// - Parameters:
    ///   - baseStream: Initial stream to pull metadata from
    /// - Returns: A potential matching stream.
    public func getSimilarStream(from baseStream: any MediaAudioStreamProtocol) -> (any MediaAudioStreamProtocol)? {
        return self.audioStreams.first { $0.title == baseStream.title }
    }
    /// Gets a streams based on stream type and title. This is good for having an existing stream for an episode, and finding a
    /// similar one for the next episode.
    /// - Parameters:
    ///   - baseStream: Initial stream to pull metadata from
    /// - Returns: A potential matching stream.
    public func getSimilarStream(from baseStream: any MediaSubtitleStreamProtocol) -> (any MediaSubtitleStreamProtocol)? {
        return self.subtitleStreams.first { $0.title == baseStream.title }
    }
}

/// Describes how to hold information regarding a stream's metadata.
public protocol MediaStreamProtocol: Identifiable {
    /// ID of the media stream given by the server.
    var id: String { get }
    /// Title of the media stream. Ex. for subtitles it may read "English [CC]"
    var title: String { get }
    /// Encoding the stream is using. Ex. The codec for a video stream may be H.264, HEVC, AV9, or VP9.
    var codec: String { get }
    /// Is considered the default stream by the server.
    var isDefault: Bool { get set }
}

public protocol MediaVideoStreamProtocol: MediaStreamProtocol {
    /// The bitrate of the stream in bits per second
    var bitrate: Int { get }
    /// The width of the video stream in pixels
    var width: Int { get }
    /// The height of the video stream in pixels
    var height: Int { get }
}

public protocol MediaAudioStreamProtocol: MediaStreamProtocol {
    /// The bitrate of the stream in bits per second
    var bitrate: Int { get }
}

public protocol MediaSubtitleStreamProtocol: MediaStreamProtocol { }

/// Describes a chapter of content within a piece of media
public protocol MediaChapterProtocol {
    /// When the chapter begins
    var startPoint: TimeInterval { get }
    /// Name of the chapter
    var title: String { get }
    /// Which chapter this is in the sequence
    var index: Int { get }
}
