//
//  AsyncBlurImageView.swift
//  Stingray
//
//  Created by Ben Roberts on 6/14/26.
//

import BlurHashKit
import SwiftUI

/// Shows a blur hash placeholder immediately, then cross-fades to the full-resolution image once it loads.
/// Failed loads are retried up to three times with backoff, since a large library can briefly overwhelm the server.
public struct AsyncBlurImageView: View {
    /// The preview image generated from a blur hash
    @State private var blurImage: UIImage?
    /// Opacity of the full-resolution image
    @State private var fadeIn: Double = 0
    /// Number of times the full-resolution load has been retried.
    @State private var retryAttempt: Int = 0

    /// Blurry hash of the preview image
    private let blurHash: String?
    /// Resolution of the image preview
    private let blurSize: CGSize
    /// Image to download the full resolution image
    private let imageURL: URL?
    /// Describes the scaling of just the image
    private let scaleType: ContentMode
    
    /// Aligns content within the parent ZStack based on desired scaling behavior
    private var alignment: Alignment { self.scaleType == .fill ? .center : .top }

    /// Async load an image with a blur hash placeholder
    /// - Parameters:
    ///   - blurHash: Hash to display preview with
    ///   - blurSize: Resolution of the preview to show
    ///   - imageURL: URL to get the base image from
    ///   - scaleType: Describes the scaling of just the image, not the blur
    public init(blurHash: String?, blurSize: CGSize, imageURL: URL?, scaleType: ContentMode = .fill) {
        self.blurHash = blurHash
        self.imageURL = imageURL
        self.blurSize = blurSize
        self.scaleType = scaleType
    }
    
    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: self.alignment) {
                if let blurImage {
                    Image(uiImage: blurImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .accessibilityHint("Placeholder image", isEnabled: false)
                }
                if let imageURL {
                    AsyncImage(url: imageURL) { phase in
                        switch phase {
                        case .success(let image):
                            ZStack {
                                image // Background blur takeover
                                    .resizable()
                                    .frame(width: geo.size.width, height: geo.size.height)
                                    .blur(radius: 30)
                                    .scaleEffect(x: 1.2, y: 1.2)
                                image // Actual image
                                    .resizable()
                                    .aspectRatio(contentMode: self.scaleType)
                                    .frame(width: geo.size.width, height: geo.size.height, alignment: self.alignment)
                                    .clipped()
                            }
                            .frame(width: geo.size.width, height: geo.size.height)
                            .opacity(self.fadeIn)
                            .animation(.smooth(duration: 0.5), value: self.fadeIn)
                            .onAppear { self.fadeIn = 1 }
                        case .failure: // Re-attempt loading the image
                            Color.clear
                                .task {
                                    if self.retryAttempt < 3 { // Attempt 3 times
                                        let retryDelay = pow(2, Double(self.retryAttempt)) // 1s, 2s, 4s
                                        try? await Task.sleep(for: .seconds(retryDelay))
                                        self.retryAttempt += 1
                                    }
                                }
                        default: EmptyView()
                        }
                    }
                    .id(self.retryAttempt)
                }
            }
        }
        .clipped()
        .task(id: self.blurHash) { // Re-decode only when the hash changes, and never on the main actor.
            self.blurImage = await BlurHashImageCache.shared.image(hash: self.blurHash, size: self.blurSize)
        }
    }
}

#Preview {
    let posterURL = Bundle.main.url(forResource: "Sintel-poster", withExtension: "jpg")
    let blurHash = "LEHV6nWB2yk8pyo0adR*.7kCMdnj"
    let blurSize = CGSize(width: 32, height: 48)
    let frame = CGSize(width: 300, height: 600)
    let spacing: CGFloat = 120

    HStack(spacing: spacing) {
        VStack {
            AsyncBlurImageView(blurHash: blurHash, blurSize: blurSize, imageURL: posterURL)
                .frame(width: frame.width, height: frame.height)
                .clipped()
                .background(.gray.opacity(1))
            Text("Blur hash + image")
        }
        VStack {
            AsyncBlurImageView(blurHash: blurHash, blurSize: blurSize, imageURL: nil)
                .frame(width: frame.width, height: frame.height)
                .clipped()
                .background(.gray.opacity(1))
            Text("Blur hash only")
        }
        VStack {
            AsyncBlurImageView(blurHash: nil, blurSize: blurSize, imageURL: posterURL, scaleType: .fit)
                .frame(width: frame.width, height: frame.height)
                .clipped()
                .background(.gray.opacity(1))
            Text("Image only (fit)")
        }
    }
}

/// Caches decoded blur hash placeholder images and performs the expensive decode off the main actor.
///
/// Blur hash decoding is CPU-heavy. This actor moves the work off the main
/// thread and memoizes results so repeated hashes (and re-appearing cells) skip the decode entirely.
private actor BlurHashImageCache {
    /// Cache to pull `UIImage`s from
    static let shared = BlurHashImageCache()
    
    /// A thread-safe, memory-pressure-aware cache of decoded placeholder images keyed by hash + size.
    /// Since a large library may have a couple thousand images, we have to work by approximate image size otherwise we'll just be
    /// clearing the cache left right and center
    private let cache = NSCache<NSString, UIImage>()
    
    /// Singleton setup for allowed memory usage
    private init() { self.cache.totalCostLimit = 16 * 1024 * 1024 }
    
    /// Returns the decoded placeholder for the given hash, decoding (and caching) off the main actor on a miss.
    /// - Parameters:
    ///   - hash: The blur hash to decode. A `nil` hash yields a `nil` image.
    ///   - size: The resolution to decode the placeholder at.
    /// - Returns: The decoded image, or `nil` if there is no hash or decoding fails.
    func image(hash: String?, size: CGSize) -> UIImage? {
        guard let hash else { return nil }
        
        let key = "\(hash)|\(Int(size.width))x\(Int(size.height))" as NSString
        if let cached = self.cache.object(forKey: key) { return cached }
        
        guard let decoded = UIImage(blurHash: hash, size: size)
        else { return nil }
        // Cost = decoded RGBA pixel bytes, so the cache evicts based on real memory footprint.
        let cost = Int(decoded.size.width * decoded.scale * decoded.size.height * decoded.scale) * 4
        self.cache.setObject(decoded, forKey: key, cost: cost)
        return decoded
    }
}
