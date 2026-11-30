//
//  People.swift
//  Stingray
//
//  Created by Ben Roberts on 6/15/26.
//

import SwiftUI

/// A horizontally scrolling row of cast and crew, with names that marquee while focused.
public struct PeopleBrowserView: View {
    /// Media to pull people from
    public let people: [any MediaPersonProtocol]
    /// Streaming service used to load each person's photo
    public let streamingService: MediaImageProviding

    @Environment(ThemeModel.self) private var theme

    @FocusState private var focusedPerson: Int?

    @Binding private var navigation: NavigationPath

    /// Displays a list of people's photos, names, and roles
    /// - Parameters:
    ///   - people: People to render
    ///   - streamingService: Location to load media from
    ///   - navigation: App navigation
    public init(people: [any MediaPersonProtocol], streamingService: MediaImageProviding, navigation: Binding<NavigationPath>) {
        self.people = people
        self.streamingService = streamingService
        self._navigation = navigation
    }

    public var body: some View {
        ScrollView(.horizontal) {
            LazyHStack {
                ForEach(Array(self.people.enumerated()), id: \.offset) { offset, person in
                    Button { self.navigation.append(person) }
                    label: {
                        VStack(spacing: 0) {
                            PersonImageView(person: person, streamingService: self.streamingService)
                                .frame(width: 350, height: 600)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            MarqueeText(text: person.name, animate: self.focusedPerson == offset, font: .headline)
                                .foregroundStyle(
                                    self.focusedPerson == offset ? AnyShapeStyle(.black) : self.theme.currentTheme.header2
                                )
                            MarqueeText(text: person.role, animate: self.focusedPerson == offset, font: .caption)
                        }
                    }
                    .buttonStyle(.plain)
                    .focused($focusedPerson, equals: offset)
                    .frame(width: 350)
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
                AsyncBlurImage(
                    blurHash: blurHash,
                    blurSize: geo.size / 10,
                    imageURL: self.streamingService.getImageURL(imageType: .primary, mediaID: self.person.id, width: Int(geo.size.width))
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
                        Text("No image available")
                            .font(.headline)
                            .multilineTextAlignment(.center)
                    }
                }
            }
        }
    }
}
