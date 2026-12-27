//
//  DashboardView.swift
//  Stingray
//
//  Created by Ben Roberts on 11/13/25.
//

import SwiftUI

/// The signed-in shell: a tab per library alongside the settings, search, and home tabs.
///
/// Also owns every `navigationDestination` for media, so both deep links and in-app cards resolve to a detail view from here.
public struct DashboardView: View {
    @Environment(SettingsModel.self) public var settings: SettingsModel

    /// Selected tab. Holds either a fixed name or a library ID
    @State private var selectedTab: String = "home"

    /// App navigation, shared with every tab and detail view
    @Binding public var navigationPath: NavigationPath
    /// A pending deep link. Appended to the navigation path and then cleared
    @Binding public var deepLinkRequest: DeepLinkRequest?
    /// Login state, so the settings tab can sign the user out or switch profiles
    @Binding public var loggedIn: LoginState

    /// Streaming service backing every tab
    public var streamingService: UserProviding & LibraryProviding & SystemInfoProviding & MediaImageProviding & MediaProviding &
    PlayerProviding & RecommendationProviding
    /// Currently signed-in user
    public let user: UserProtocol
    /// Location where all users are stored
    public let userModel: UserModelProtocol

    public var body: some View {
        VStack {
            switch self.streamingService.libraryStatus {
            case .unloaded, .loading: LoadingView("Loading Your Dashboard...")
            case .complete(_, let errors) where self.streamingService.libraryStatus.failed:
                let err = errors[0]
                VStack {
                    Text("Failed to Load Libraries")
                        .font(.title)
                        .bold()
                    Spacer(minLength: 0)
                    ProfilePickerView(loginState: $loggedIn, userModel: self.userModel)
                        .padding(.vertical)
                    VStack(alignment: .center) {
                        ErrorView(error: err, summary: "The server formatted the library's metadata unexpectedly.")
                        HStack(alignment: .center) {
                            NavigationLink { AddServerView(loginState: $loggedIn, userModel: self.userModel) }
                            label: { Text("Update Login...") }
                            Button {
                                switch self.user.serviceType {
                                case .Jellyfin(let userJellyfin):
                                    self.loggedIn = .loggedIn(
                                        JellyfinModel(
                                            userDisplayName: self.user.displayName,
                                            userID: self.user.id,
                                            serviceID: self.user.serviceID,
                                            accessToken: userJellyfin.accessToken,
                                            sessionID: userJellyfin.sessionID,
                                            serviceURL: self.user.serviceURL,
                                            flattenFolders: self.user.flattenFolders,
                                            hiddenLibraryIDs: self.user.hiddenLibraryIDs
                                        ), self.user
                                    )
                                }
                            }
                            label: { Text("Retry") }
                        }
                    }
                    .padding(.vertical)
                    Spacer(minLength: 0)
                    SystemInfoView(streamingService: self.streamingService)
                }
            case .partial(let libraries, _), .complete(let libraries, _):
                TabView(selection: $selectedTab) {
                    Tab(value: "users") {
                        SettingsView(
                            loginState: $loggedIn,
                            userModel: self.userModel,
                            user: self.user,
                            streamingService: self.streamingService
                        )
                    }
                    label: { Text(self.streamingService.usersName) }

                    Tab(value: "search") { SearchView(streamingService: self.streamingService, navigation: $navigationPath) }
                    label: { Text("Search") }
                    Tab(value: "home") {
                        ScrollView {
                            HomeView(navigation: $navigationPath, streamingService: self.streamingService)
                                .scrollClipDisabled()
                        }
                    }
                    label: { Text("Home") }
                    ForEach(libraries.indices, id: \.self) { index in
                        if !self.settings.hiddenLibraryIDs.contains(libraries[index].id) {
                            Tab(value: libraries[index].id) {
                                LibraryView(
                                    navigation: $navigationPath,
                                    library: libraries[index],
                                    streamingService: self.streamingService
                                )
                            }
                            label: { Text(libraries[index].title) }
                        }
                    }
                }
            }
        }
        .navigationDestination(for: DeepLinkRequest.self) { request in
            MediaDetailLoaderView(
                navigation: $navigationPath,
                mediaID: request.mediaID,
                parentID: request.parentID,
                streamingService: self.streamingService
            )
        }
        .navigationDestination(for: MediaStorage.self) { media in
            switch media {
            case .error(let error): ErrorView(error: error, summary: "Failed to load library media")
            default:
                // Always resolve through the libraries, since media from the dashboard is a slim copy without sources or seasons
                MediaDetailLoaderView(
                    navigation: $navigationPath,
                    mediaID: media.id ?? "",
                    parentID: media.parentID,
                    streamingService: self.streamingService
                )
            }
        }
        .navigationDestination(for: MoviePlayerViewModel.self) { vm in
            MoviePlayerView(vm: vm, navigation: $navigationPath)
        }
        .navigationDestination(for: TVPlayerViewModel.self) { vm in
            TVPlayerView(vm: vm, navigation: $navigationPath)
        }
        .navigationDestination(for: MediaPerson.self) { person in
            PersonLoaderView(person: person, streamingService: self.streamingService, navigation: $navigationPath)
        }
        .onChange(of: deepLinkRequest) { _, newValue in
            guard let request = newValue else { return }
            navigationPath.append(request) // Navigate to requested media
            deepLinkRequest = nil // Clear the request
        }
    }
}

#if DEBUG
#Preview("Loaded") {
    let user = previewUser()
    let service = PreviewLibraryService(userID: user.id)
    NavigationStack {
        DashboardView(
            navigationPath: .constant(NavigationPath()),
            deepLinkRequest: .constant(nil),
            loggedIn: .constant(.loggedIn(service, user)),
            streamingService: service,
            user: user,
            userModel: PreviewUserModel(users: [user])
        )
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
    .environment(PurchasesModel())
}

#Preview("Loading") {
    let user = previewUser()
    NavigationStack {
        DashboardView(
            navigationPath: .constant(NavigationPath()),
            deepLinkRequest: .constant(nil),
            loggedIn: .constant(.pickingUser),
            streamingService: PreviewLibraryService(userID: user.id, libraryStatus: .loading),
            user: user,
            userModel: PreviewUserModel(users: [user])
        )
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
    .environment(PurchasesModel())
}

#Preview("Failed to Load Libraries") {
    let user = previewUser()
    NavigationStack {
        DashboardView(
            navigationPath: .constant(NavigationPath()),
            deepLinkRequest: .constant(nil),
            loggedIn: .constant(.pickingUser),
            streamingService: PreviewLibraryService(
                userID: user.id,
                libraryStatus: .complete([], [NetworkError.decodeJSONFailed(nil, url: nil)])
            ),
            user: user,
            userModel: PreviewUserModel(users: [user])
        )
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
    .environment(PurchasesModel())
}
#endif
