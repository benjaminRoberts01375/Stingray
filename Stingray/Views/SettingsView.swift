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
    @Environment(PurchasesModel.self) private var purchases: PurchasesModel

    /// Controls the pin configuration screen showing and hiding
    @State private var showPinSetup: Bool
    /// Controls when to show a dialog box for logging out
    @State private var showLogoutAlert: Bool
    /// Controls the sheet to show the supporting Stingray screen
    @State private var showSupportStingray: Bool
    /// Controlls the sheet to show the current session's logs
    @State private var showLogs: Bool

    /// Controls the sheet for re-entering server credentials
    @State private var showRefreshLogin: Bool

    /// Gates destructive actions behind the profile's PIN. Replaced after each use so the next prompt starts fresh
    @State private var enterPIN: PINModel

    /// Controls when to show a dialog box for resetting settings
    @State private var showResetSettings: Bool

    /// Visible width of the library visibility row, so its buttons can stretch to fill it
    @State private var libraryRowWidth: CGFloat

    /// Tracks if the user has logged in, is about to login, or needs to login.
    @Binding public var loginState: LoginState

    /// Location where all users are stored
    public var userModel: UserModelProtocol

    /// User whose settings are being edited
    public let user: UserProtocol

    /// Current connection to the server, used to log the user out
    public let streamingService: UserProviding & LibraryProviding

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
        self.showPinSetup = false
        self.showLogoutAlert = false
        self.showSupportStingray = false
        self.showLogs = false
        self.showRefreshLogin = false
        self.showResetSettings = false
        self.libraryRowWidth = 0
        self._loginState = loginState
        self.userModel = userModel
        self.user = user
        self.streamingService = streamingService
        self.enterPIN = PINModel(for: user)
    }

    public var body: some View {
        @Bindable var settings = settings
        Form {
            // MARK: Profiles
            // Profile picker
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
                                self.userModel.deleteUser(user.id)
                                await self.streamingService.logout()
                                if self.userModel.userIDs.isEmpty { self.loginState = .loggedOut }
                                else { self.loginState = .pickingUser }
                            }
                        }
                    }
                message: { Text(String(localized: "Are you sure you want \(user.displayName) to logout?")) }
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

            // Profile switching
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

            // MARK: Playback settings
            SettingsSectionView(header: "Playback Settings") {
                DoubleButtonView(label: "Autoplay Next Episode", sublabel: self.settings.autoplay ? "Enabled" : "Disabled") {
                    self.settings.autoplay.toggle()
                }
                DoubleMenuView(
                    label: "Target Video Bitrate",
                    sublabel: {
                        guard let bitrate = settings.bitrate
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
                DoubleMenuView(label: "Playback Speed", sublabel: LocalizedStringKey(self.settings.playbackSpeed.name)) {
                    ForEach(PlaybackSpeed.allCases, id: \.value) { speed in
                        Button { settings.playbackSpeed = speed }
                        label: {
                            if settings.playbackSpeed == speed { Label(speed.name, systemImage: "checkmark") }
                            else { Text(speed.name) }
                        }
                    }
                }
            }

            // MARK: Filters and Sorting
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

            // MARK: Show and Hide Libraries
            switch self.streamingService.libraryStatus {
            case .partial(let libraries, _), .complete(let libraries, _):
                Section(
                    header: Text(String(localized: "Library Visibility")).bold(),
                    footer: Text(
                        String(localized: "Content from hidden libraries still appear on the home tab and search results.")
                    )
                ) {
                    // Only libraries the server returns are listed, so stale hidden IDs never appear
                    ScrollView(.horizontal) {
                        HStack(spacing: 5) {
                            ForEach(libraries, id: \.id) { library in
                                let isHidden = self.settings.hiddenLibraryIDs.contains(library.id)
                                Button {
                                    if isHidden { self.settings.hiddenLibraryIDs.removeAll { $0 == library.id } }
                                    else { self.settings.hiddenLibraryIDs.append(library.id) }
                                }
                                label: {
                                    Text(library.title)
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(StingrayFormButtonStyle())
                                .background(.ultraThinMaterial)
                                .padding(.horizontal, 20) // We're kinda working around a minor StingrayFormButtonStyle limitation
                                .opacity(isHidden ? 0.4 : 1)
                                .accessibilityValue(isHidden ? Text("Hidden") : Text("Visible"))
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

            // MARK: Themes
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

            // MARK: Accessibility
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

            // MARK: Supporting Stingray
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

            // MARK: Connection info
            Section {
                switch loginState {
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
#Preview("Settings") {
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
#endif
