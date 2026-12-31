//
//  SettingsView.swift
//  Stingray
//
//  Created by Ben Roberts on 12/17/25.
//

import SwiftUI

/// The settings tab: account management, playback, filtering, themes, accessibility, and supporter options.
public struct SettingsView: View {
    @Environment(SettingsModel.self) private var settings: SettingsModel

    /// Controls the sheet to show the supporting Stingray screen
    @State private var showSupportStingray: Bool = false

    /// Tracks if the user has logged in, is about to login, or needs to login.
    @Binding private var loginState: LoginState

    /// Location where all users are stored
    private var userModel: UserModelProtocol

    /// User whose settings are being edited
    private let user: UserProtocol

    /// Current connection to the server, used to log the user out
    private let streamingService: UserProviding & LibraryProviding

    /// Create a SettingsView view for altering user and app settings
    /// - Parameters:
    ///   - loginState: The login state machine
    ///   - userModel: Location where all users are stored
    ///   - user: User to load preferences for
    ///   - streamingService: Current connection to server
    public init(
        loginState: Binding<LoginState>,
        userModel: UserModelProtocol,
        user: UserProtocol,
        streamingService: UserProviding & LibraryProviding
    ) {
        self._loginState = loginState
        self.userModel = userModel
        self.user = user
        self.streamingService = streamingService
    }

    public var body: some View { // TODO: Check to make sure all the settings are accounted for
        Form {
            AccountSectionView(
                loginState: $loginState,
                streamingService: self.streamingService,
                userModel: self.userModel,
                user: self.user
            )

            ProfileSwitchingPickerView()

            PlaybackSettingsView()

            FiltersAndSortingSettingsView(streamingService: self.streamingService)

            LibraryFilterSettingsView(streamingService: self.streamingService)

            ThemeSelectorView(showSupportStingray: $showSupportStingray)

            AccessibilitySettingsView()

            StingraySettingsView(showSupportStingray: $showSupportStingray)

            ConnectionStatsView(loginState: $loginState)
        }
    }
}

fileprivate struct SettingsSectionView<Content: View>: View {
    /// View data to display within the section
    @ViewBuilder let content: () -> Content

    /// What to display on screen as the name of this section
    private let header: LocalizedStringKey
    /// What to display on screen at the bottom of this section
    private let footer: LocalizedStringKey?

    /// A convenience wrapper around Section to setup Stingray's formatting
    /// - Parameters:
    ///   - header: Header text
    ///   - footer: Optional footer text
    ///   - content: View to display within the section
    public init(header: LocalizedStringKey, footer: LocalizedStringKey? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.header = header
        self.footer = footer
        self.content = content
    }

    var body: some View {
        Section { self.content() }
        header: { Text(self.header).bold() }
        footer: {
            if let footer { Text(footer).bold() }
        }
    }
}

fileprivate struct AccountSectionView: View {
    @Environment(SettingsModel.self) var settings: SettingsModel

    /// Control the sheet for showing PIN setup
    @State private var showPinSetup: Bool = false

    /// Control the sheet for refreshing a user's login credentials
    @State private var showRefreshLogin: Bool = false

    /// Control the sheet for logout confirmation
    @State private var showLogoutAlert: Bool = false

    /// Control the alert for user settings reset confirmation
    @State private var showResetSettings: Bool = false

    /// Controls data regarding PIN entry
    @State private var enterPIN: PINModel

    /// Controls the current login state for all users
    @Binding private var loginState: LoginState

    /// The current connected streaming service
    private let streamingService: UserProviding

    /// Storage for all users
    private let userModel: any UserModelProtocol

    /// The current user
    private let user: any UserProtocol

    /// Create the account-related section of the settings view
    /// - Parameters:
    ///   - loginState: App state for the current user logged in
    ///   - streamingService: Streaming service the app is currently connected to
    ///   - userModel: Storage for all user models
    ///   - user: Current user
    public init(
        loginState: Binding<LoginState>,
        streamingService: UserProviding,
        userModel: any UserModelProtocol,
        user: any UserProtocol
    ) {
        self._loginState = loginState
        self.streamingService = streamingService
        self.userModel = userModel
        self.user = user
        self.enterPIN = PINModel(for: user)
    }

    var body: some View {
        SettingsSectionView(header: "Account") {
            ProfilePickerView(loginState: $loginState, userModel: self.userModel)
                .focusSection()
            // PIN button
            DoubleButtonView(label: "PIN", sublabel: self.settings.pin == nil ? "Configure..." : "Configured") {
                self.showPinSetup = true
            }
            .fullScreenCover(isPresented: $showPinSetup) {
                if self.settings.pin == nil {
                    PINSetupView(user: self.user)
                        .padding(64)
                        .stingrayBackground()
                        .ignoresSafeArea()
                } else {
                    PINDeleteView(user: self.user)
                        .padding(64)
                        .stingrayBackground()
                        .ignoresSafeArea()
                }
            }
            DoubleButtonView(label: "Update Login...", sublabel: "") { self.showRefreshLogin = true }
                .fullScreenCover(isPresented: $showRefreshLogin) {
                    // This view updates existing users access
                    AddServerView(loginState: $loginState, userModel: self.userModel)
                        .padding(64)
                        .stingrayBackground()
                        .ignoresSafeArea()
                }
            DoubleButtonView(label: "Logout...", sublabel: "", role: .destructive) { self.showLogoutAlert = true }
                .alert(
                    Text(String(localized: "Logout \(user.displayName)")),
                    isPresented: $showLogoutAlert
                ) {
                    Button("Logout", role: .destructive) {
                        Task {
                            if self.user.pin != nil {
                                self.enterPIN.isPresented = true
                                switch await enterPIN.status {
                                case .success: self.enterPIN = PINModel(for: self.user)
                                case .canceled:
                                    self.enterPIN = PINModel(for: self.user)
                                    return
                                }
                            }
                            self.userModel.deleteUser(self.user.id)
                            await self.streamingService.logout()
                            if self.userModel.userIDs.isEmpty { self.loginState = .loggedOut }
                            else { self.loginState = .pickingUser }
                        }
                    }
                }
            message: { Text(String(localized: "Are you sure you want \(self.user.displayName) to logout?")) }
                .fullScreenCover(isPresented: self.$enterPIN.isPresented) {
                    PINEntryView(model: self.enterPIN)
                        .padding(64)
                        .stingrayBackground()
                        .ignoresSafeArea()
                }
            DoubleButtonView(label: "Reset Settings...", sublabel: "", role: .destructive) { self.showResetSettings = true }
                .alert(
                    Text(String(localized: "Reset Settings")),
                    isPresented: self.$showResetSettings
                ) {
                    Button("Reset", role: .destructive) {
                        Task {
                            if self.user.pin != nil {
                                switch await self.enterPIN.status {
                                case .success: self.enterPIN = PINModel(for: self.user)
                                case .canceled:
                                    self.enterPIN = PINModel(for: self.user)
                                    return
                                }
                            }
                            self.userModel.reset(user: self.user)
                            self.settings.bitrate = nil
                            self.settings.profileSwitchingMethod = .askOnLaunch
                        }
                    }
                }
            message: {
                Text(String(localized: "Are you sure you want to reset all settings to default for \(self.user.displayName)"))
            }
            .fullScreenCover(isPresented: self.$enterPIN.isPresented) {
                PINEntryView(model: self.enterPIN)
                    .padding(64)
                    .stingrayBackground()
                    .ignoresSafeArea()
            }
        }
    }
}

fileprivate struct ProfileSwitchingPickerView: View {
    @Environment(SettingsModel.self) var settings: SettingsModel

    var body: some View {
        @Bindable var settings = settings

        SettingsSectionView(header: "Profile Switching", footer: self.settings.profileSwitchingMethod.description) {
            Picker("Profile Switching", selection: $settings.profileSwitchingMethod) {
                ForEach(SettingsModel.ProfileSwitching.allCases, id: \.self) { option in
                    Text(option.displayName).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .focusSection()
        }
        .listRowBackground(Color.clear)
    }
}

fileprivate struct PlaybackSettingsView: View {
    @Environment(SettingsModel.self) var settings: SettingsModel

    var body: some View {
        SettingsSectionView(header: "Playback Settings") {
            // Autoplay
            DoubleButtonView(label: "Autoplay Next Episode", sublabel: self.settings.autoplay ? "Enabled" : "Disabled") {
                self.settings.autoplay.toggle()
            }
            // Bitrate
            DoubleMenuView(
                label: "Target Video Bitrate",
                sublabel: {
                    guard let bitrate = self.settings.bitrate
                            else { return "Maximum" }
                    return "Limited to \(String(bitrate: bitrate))"
                }()
            ) {
                ForEach([nil] + SettingsModel.bitrateOptions, id: \.self) { bitrateOption in
                    Button { settings.bitrate = bitrateOption }
                    label: {
                        if settings.bitrate == bitrateOption {
                            Label(String(bitrate: bitrateOption) ?? "Maximum", systemImage: "checkmark")
                        }
                        else { Text(String(bitrate: bitrateOption) ?? "Maximum") }
                    }
                }
            }
            // Playback Speed
            DoubleMenuView(label: "Playback Speed", sublabel: LocalizedStringKey(self.settings.playbackSpeed.name)) {
                ForEach(PlaybackSpeed.allCases, id: \.value) { speed in
                    Button { self.settings.playbackSpeed = speed }
                    label: {
                        if self.settings.playbackSpeed == speed { Label(speed.name, systemImage: "checkmark") }
                        else { Text(speed.name) }
                    }
                }
            }
        }
    }
}

fileprivate struct FiltersAndSortingSettingsView: View {
    @Environment(SettingsModel.self) var settings: SettingsModel
    
    /// Streaming service the app is currently backed by
    let streamingService: LibraryProviding

    var body: some View {
        SettingsSectionView(header: "Filters and Sorting") {
            DoubleButtonView(label: "Display Sorting Options", sublabel: self.settings.showSorting ? "Enabled" : "Disabled") {
                self.settings.showSorting.toggle()
            }
            DoubleButtonView(label: "Display Filter Options", sublabel: self.settings.showFilters ? "Enabled" : "Disabled") {
                self.settings.showFilters.toggle()
            }
            DoubleButtonView(
                label: "Display Refresh Library Button",
                sublabel: self.settings.showRefreshLibrary ? "Enabled" : "Disabled"
            ) { self.settings.showRefreshLibrary.toggle() }
            DoubleButtonView(
                label: "Search TV Episode Titles",
                sublabel: self.settings.searchEpisodeTitles ? "Enabled" : "Disabled"
            ) {
                self.settings.searchEpisodeTitles.toggle()
            }
            DoubleButtonView(label: "Flatten Folders", sublabel: self.settings.flattenFolders ? "Enabled" : "Disabled") {
                self.settings.flattenFolders.toggle()

                Task {
                    await self.streamingService.retrieveLibraries(
                        flatten: self.settings.flattenFolders,
                        hiddenLibraryIDs: self.settings.hiddenLibraryIDs
                    )
                }
            }
        }
    }
}

fileprivate struct LibraryFilterSettingsView: View {
    /// Visible width of the library visibility row, so its buttons can stretch to fill it
    @State private var libraryRowWidth: CGFloat = 0
    
    /// Streaming service currently backing the app's data
    public let streamingService: LibraryProviding

    var body: some View {
        // MARK: Show and Hide Libraries
        switch self.streamingService.libraryStatus {
        case .partial(let libraries, _), .complete(let libraries, _):
            SettingsSectionView(
                header: "Library Visibility",
                footer: "Content from hidden libraries still appear on the home tab and search results."
            ) {
                // Only libraries the server returns are listed, so stale hidden IDs never appear
                ScrollView(.horizontal) {
                    HStack(spacing: 20) {
                        ForEach(libraries, id: \.id) { library in
                            LibraryFilterSettingView(library: library)
                        }
                    }
                    // Scrollviews don't have a set width, so stretch to at least the visible width to let the buttons
                    // fill that. If there are too many libraries, we just scroll
                    .frame(minWidth: self.libraryRowWidth)
                }
                .scrollClipDisabled()
                .onGeometryChange(for: CGFloat.self) { proxy in proxy.size.width }
                action: { width in self.libraryRowWidth = width }
                    .focusSection()
            }
            .listRowBackground(Color.clear)
        case .unloaded, .loading: EmptyView()
        }
    }
}

fileprivate struct LibraryFilterSettingView: View {
    @Environment(SettingsModel.self) var settings: SettingsModel
    
    /// Library to toggle its visibility
    public let library: any LibraryProtocol

    /// Convenience variable for checking if the library is visible in the nav bar or not
    private var isHidden: Bool { self.settings.hiddenLibraryIDs.contains(self.library.id) }

    var body: some View {
        // StingrayFormButtonStyle takes whatever width it's given rather than fitting its text, so a hidedn copy of the title
        // sets each button's minimum width. That keeps names untruncated and lets the row scroll when they don't all fit
        Text(self.library.title)
            .fontWeight(.semibold)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .hidden()
            .frame(maxWidth: .infinity)
            .overlay {
                Button {
                    if self.isHidden { self.settings.hiddenLibraryIDs.removeAll { $0 == self.library.id } }
                    else { self.settings.hiddenLibraryIDs.append(self.library.id) }
                }
                label: {
                    Text(self.library.title)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(StingrayFormButtonStyle())
                .background(.ultraThinMaterial)
            }
            .padding(.horizontal, 20) // We're kinda working around a minor StingrayFormButtonStyle limitation
            .opacity(self.isHidden ? 0.4 : 1)
            .accessibilityValue(self.isHidden ? Text("Hidden") : Text("Visible"))
    }
}

fileprivate struct ThemeSelectorView: View {
    @Environment(SettingsModel.self) var settings: SettingsModel

    @Binding public var showSupportStingray: Bool

    var body: some View {
        SettingsSectionView(header: "Themes") {
            // Light mode
            DoubleMenuView(label: "Light Mode", sublabel: self.settings.themeLight.displayName) {
                ThemesListView(showSupportStingray: $showSupportStingray, themeType: .light)
            }
            // Dark mode
            DoubleMenuView(label: "Dark Mode", sublabel: self.settings.themeDark.displayName) {
                ThemesListView(showSupportStingray: $showSupportStingray, themeType: .dark)
            }
        }
    }
}

fileprivate struct AccessibilitySettingsView: View {
    @Environment(SettingsModel.self) var settings: SettingsModel

    var body: some View {
        SettingsSectionView(header: "Accessibility") {
            DoubleMenuView(
                label: "Language",
                sublabel: self.settings.langauge?.languageDisplayName ?? LocalizedStringKey("System")
            ) {
                Button { self.settings.langauge = nil } // Use language from the Apple TV
                label: {
                    if self.settings.langauge == nil { Label("System", systemImage: "checkmark") }
                    else { Text("System") }
                }
                Divider()
                ForEach(SupportedLanguages.allCases, id: \.languageCode) { language in
                    Button { self.settings.langauge = language.locale }
                    label: {
                        if self.settings.langauge?.language.languageCode?.identifier == language.languageCode {
                            Label(language.name ?? String(localized: "Unknown"), systemImage: "checkmark")
                        }
                        else { Text(language.name ?? String(localized: "Unknown")) }
                    }
                }
                Text("Don't see your language? Contribute on GitHub at benjaminRoberts01375/Stingray!")
            }
            DoubleButtonView(label: "Load Poster Art", sublabel: self.settings.loadThumbnailArt ? "Enabled" : "Disabled") {
                self.settings.loadThumbnailArt.toggle()
            }
            DoubleButtonView(
                label: "Load Media Backgrounds",
                sublabel: self.settings.loadMediaBackgroundArt ? "Enabled" : "Disabled"
            ) {
                self.settings.loadMediaBackgroundArt.toggle()
            }
            DoubleButtonView(
                label: "Replace Logos with Text",
                sublabel: self.settings.replaceLogosWithText ? "Enabled" : "Disabled"
            ) {
                self.settings.replaceLogosWithText.toggle()
            }
        }
    }
}

fileprivate struct StingraySettingsView: View {
    @Environment(PurchasesModel.self) private var purchases: PurchasesModel

    @State private var showLogs: Bool = false

    @Binding public var showSupportStingray: Bool

    var body: some View {
        SettingsSectionView(header: "Support Stingray") {
            DoubleButtonView(
                label: "Support Stingray",
                sublabel: {
                    switch self.purchases.products {
                    case .failed: return "Error loading products"
                    case .fetching, .waiting: return "Loading..."
                    case .ready:
                        return self.purchases.boughtSupporter ? "Thanks for supporting Stingray!" : "Become a supporter..."
                    }
                }(),
                action: {
                    switch self.purchases.products {
                    case .ready: self.showSupportStingray = true
                    default: break
                    }
                }
            )
            .fullScreenCover(isPresented: $showSupportStingray) {
                SupportStingrayView()
                    .stingrayBackground()
                    .ignoresSafeArea()
            }
            DoubleButtonView(label: "Logs", sublabel: "Open Logs...") { self.showLogs = true }
                .fullScreenCover(isPresented: $showLogs) {
                    LogsView()
                        .stingrayBackground()
                        .ignoresSafeArea()
                }
        }
    }
}

fileprivate struct ConnectionStatsView: View {
    @Binding var loginState: LoginState

    var body: some View {
        Section {
            switch self.loginState {
            case .loggedIn(let streamingService, _):
                VStack {
                    SystemInfoView(streamingService: streamingService)
                    LibrariesInfoView(streamingService: streamingService)
                }
                .frame(maxWidth: .infinity)
            default: EmptyView()
            }
        }
        .listRowBackground(Color.clear)
    }
}

/// Lists all available themes and allows the user to update their theme preferences
public struct ThemesListView: View {
    @Environment(SettingsModel.self) private var settings
    @Environment(PurchasesModel.self) private var purchases

    /// Whether to show the supporter upsell when a locked theme is picked
    @Binding public var showSupportStingray: Bool

    /// Is the list meant to set dark or light mode themes
    public let themeType: ColorScheme

    public var body: some View {
        ForEach(Themes.allCases, id: \.self) { option in
            Button {
                if !self.purchases.boughtSupporter && option.requiresSupporter {
                    self.showSupportStingray = true
                }
                else if self.themeType == .dark { self.settings.themeDark = option }
                else { self.settings.themeLight = option }
            }
            label: {
                let currentTheme = self.themeType == .dark ? self.settings.themeDark : self.settings.themeLight
                if currentTheme == option {
                    Label(option.displayName, systemImage: "checkmark")
                    Text(option.description)
                }
                else if option.requiresSupporter && !self.purchases.boughtSupporter {
                    Label(option.displayName, systemImage: "lock.fill")
                    Text(option.description)
                }
                else {
                    Text(option.displayName)
                    Text(option.description)
                }
            }
        }
    }
}

/// Languages Stingray ships translations for, offered in the language picker alongside a "System" option.
public enum SupportedLanguages: CaseIterable {
    /// English
    case english
    /// German
    case german

    /// The name of the language in the language it is
    public var name: String? { self.locale.localizedString(forLanguageCode: self.languageCode) }

    /// Country code of the language
    public var languageCode: String {
        switch self {
        case .english: return "en"
        case .german: return "de"
        }
    }

    /// A locale object from this language
    public var locale: Locale { Locale(identifier: self.languageCode) }
}

#if DEBUG
#Preview("All Settings") {
    let user = previewUser()
    let service = PreviewLibraryService(userID: user.id)
    NavigationStack {
        SettingsView(
            loginState: .constant(.loggedIn(service, user)),
            userModel: PreviewUserModel(users: [user]),
            user: user,
            streamingService: service
        )
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
    .environment(PurchasesModel())
}

#Preview("Account Picker") {
    let user = previewUser(displayName: "Preview User")
    let service = PreviewLibraryService(userID: user.id)
    Form {
        AccountSectionView(
            loginState: .constant(.loggedIn(service, user)),
            streamingService: service,
            userModel: PreviewUserModel(users: [user]),
            user: user
        )
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
}

#Preview("Profile Switching Picker") {
    Form {
        ProfileSwitchingPickerView()
            .previewEnvironment()
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
}

#Preview("Playback Settings") {
    Form {
        PlaybackSettingsView()
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
}

#Preview("Filters and Sorting") {
    Form {
        FiltersAndSortingSettingsView(streamingService: PreviewLibraryService())
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
}

#Preview("Library Filtering") {
    Form {
        LibraryFilterSettingsView(streamingService: PreviewLibraryService())
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
}

#Preview("Theme Selector") {
    Form {
        ThemeSelectorView(showSupportStingray: .constant(false))
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .environment(PurchasesModel())
    .previewEnvironment()
}

#Preview("Accessibility") {
    Form {
        AccessibilitySettingsView()
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
}

#Preview("Stingray") {
    Form {
        StingraySettingsView(showSupportStingray: .constant(false))
    }
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
    .environment(PurchasesModel())
}

#Preview("Connection Stats") {
    let user = previewUser()
    let service = PreviewLibraryService(userID: user.id)
    ConnectionStatsView(loginState: .constant(.loggedIn(service, user)))
        .previewEnvironment()
}

#endif
