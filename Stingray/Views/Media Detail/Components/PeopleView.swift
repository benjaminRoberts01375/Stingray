//
//  PeopleView.swift
//  Stingray
//
//  Created by Ben Roberts on 6/15/26.
//

import SwiftUI

/// A horizontally scrolling row of cast and crew, with names that marquee while focused.
public struct PeopleBrowserView: View {
    @Environment(ThemeModel.self) private var theme

    @FocusState private var focusedPerson: Int?

    @Binding private var navigation: NavigationPath

    /// Media to pull people from
    public let people: [any MediaPersonProtocol]
    /// Streaming service used to load each person's photo
    public let streamingService: MediaImageProviding
    /// Size of each person's photo
    public let photoSize: CGSize

    /// Displays a list of people's photos, names, and roles
    /// - Parameters:
    ///   - people: People to render
    ///   - streamingService: Location to load media from
    ///   - navigation: App navigation
    ///   - photoSize: Size of each person's photo
    public init(
        people: [any MediaPersonProtocol],
        streamingService: MediaImageProviding,
        navigation: Binding<NavigationPath>,
        photoSize: CGSize = CGSize(width: 350, height: 600)
    ) {
        self.people = people
        self.streamingService = streamingService
        self._navigation = navigation
        self.photoSize = photoSize
    }

    public var body: some View {
        ScrollView(.horizontal) {
            LazyHStack {
                ForEach(Array(self.people.enumerated()), id: \.offset) { offset, person in
                    Button { self.navigation.append(person) }
                    label: {
                        VStack(spacing: 0) {
                            PersonImageView(person: person, streamingService: self.streamingService)
                                .frame(width: self.photoSize.width, height: self.photoSize.height)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            MarqueeTextView(text: person.name, animate: self.focusedPerson == offset, font: .headline)
                                .foregroundStyle(
                                    self.focusedPerson == offset ? AnyShapeStyle(.black) : self.theme.currentTheme.header2
                                )
                            MarqueeTextView(text: person.role, animate: self.focusedPerson == offset, font: .caption)
                        }
                    }
                    .buttonStyle(.plain)
                    .focused($focusedPerson, equals: offset)
                    .frame(width: self.photoSize.width)
                }
            }
        }
        .padding(.vertical)
        .scrollClipDisabled()
    }
}

public struct PersonImageView: View {
    /// Person to display
    public let person: any MediaPersonProtocol
    /// Streaming service to load the person's image from
    public let streamingService: any MediaImageProviding

    public var body: some View {
        GeometryReader { geo in
            if let blurHash = self.person.imageHashes?.primary {
                AsyncBlurImageView(
                    blurHash: blurHash,
                    blurSize: geo.size / 10,
                    imageURL: self.streamingService.getImageURL(
                        imageType: .primary,
                        mediaID: self.person.id,
                        width: Int(geo.size.width)
                    )
                )
            }
            else {
                ZStack {
                    Color.gray
                    VStack {
                        Image(systemName: "person.slash.fill")
                            .accessibilityLabel("Missing person icon")
                            .accessibilityHidden(true)
                            .font(.title)
                        Text("No Image Available")
                            .font(.headline)
                            .multilineTextAlignment(.center)
                    }
                }
            }
        }
    }
}

// MARK: Previews
// AI Generated
#if DEBUG
#Preview("People Browser") {
    @Previewable @State var navigation = NavigationPath()
    PeopleBrowserView(people: previewPeople, streamingService: PreviewStreamingService(), navigation: $navigation)
        .previewEnvironment()
}

#Preview("Person Image") {
    HStack(spacing: 40) {
        ForEach(Array(previewPeople.prefix(2).enumerated()), id: \.offset) { _, person in
            PersonImageView(person: person, streamingService: PreviewStreamingService())
                .frame(width: 350, height: 600)
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

/// Cast and crew covering a long, marquee-worthy name and a missing photo
public let previewPeople: [any MediaPersonProtocol] = [
    PreviewPerson(name: "Jane Doe", role: "Captain", hasImage: true),
    PreviewPerson(name: "John Smith", role: "First Mate", hasImage: false),
    PreviewPerson(
        name: "Maximilian Bartholomew Montgomery-Fitzgerald III",
        role: "Ship's Navigator and Cartographer",
        hasImage: true
    ),
    PreviewPerson(name: "Alex Rivera", role: "Director", hasImage: true)
]

/// A placeholder cast or crew member
public final class PreviewPerson: MediaPersonProtocol {
    public let id = UUID().uuidString
    public let name: String
    public let role: String
    public let imageHashes: (any MediaImagesProtocol)?
    public let description: String? = nil

    /// Used to create a preview for a person in a Canvas
    /// - Parameters:
    ///   - name: Name of the person
    ///   - role: Role the person played
    ///   - hasImage: Controls if the person has an image saved
    public init(name: String, role: String, hasImage: Bool) {
        self.name = name
        self.role = role
        self.imageHashes = hasImage ? MediaImages(thumbnail: nil, logo: nil, primary: previewBlurHash) : nil
    }

    // Hashable conformance
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
    public static func == (lhs: PreviewPerson, rhs: PreviewPerson) -> Bool { lhs.id == rhs.id }
}
#endif
