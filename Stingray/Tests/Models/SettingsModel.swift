//
//  SettingsModel.swift
//  StingrayTVOSTests
//
//  Created by Ben Roberts on 12/15/26.
//

import Foundation
@testable import Stingray
import SwiftUI
import Testing

/// In-memory settings storage that records what the model writes to it
@MainActor
private final class MockSettingsStorage: SettingsStorageProtocol {
    var profileSwitchingMethod: SettingsModel.ProfileSwitching
    var bitrate: Int?
    var profileSwitchWrites: [SettingsModel.ProfileSwitching] = []
    var bitrateWrites: [Int?] = []

    /// Creates storage seeded with starting values
    /// - Parameters:
    ///   - profileSwitchingMethod: Method the storage starts with
    ///   - bitrate: Bitrate cap the storage starts with
    init(profileSwitchingMethod: SettingsModel.ProfileSwitching = .askOnLaunch, bitrate: Int? = nil) {
        self.profileSwitchingMethod = profileSwitchingMethod
        self.bitrate = bitrate
    }

    func setProfileSwitchingMethod(to method: SettingsModel.ProfileSwitching) {
        self.profileSwitchingMethod = method
        self.profileSwitchWrites.append(method)
    }

    func getProfileSwitchingMethod() -> SettingsModel.ProfileSwitching { self.profileSwitchingMethod }

    func getBitrateCap() -> Int? { self.bitrate }

    func setBitrateCap(_ bitrate: Int?) {
        self.bitrate = bitrate
        self.bitrateWrites.append(bitrate)
    }
}

/// User storage that only counts saves
@MainActor
private final class MockUserStorage: UserStorageProtocol {
    var upsertCount = 0
    let externalChanges: AsyncStream<[StorageKeys]> = AsyncStream.makeStream(of: [StorageKeys].self).stream

    func getUserIDs() -> [String] { [] }
    func setUserIDs(_ userIDs: [String]) {}
    func getActiveUserID() -> String? { nil }
    func setActiveUserID(id: String) {}
    func upsertUser(user: any UserProtocol) { self.upsertCount += 1 }
    func getUser(userID: String) -> User? { nil }
    func deleteUser(userID: String) {}
}

/// Builds a user with known, non-default settings
@MainActor
private func makeUser(storage: UserStorageProtocol) -> User {
    User(
        serviceURL: URL(string: "https://example.com")!,
        serviceType: .Jellyfin(UserJellyfin(accessToken: "token", sessionID: "session")),
        serviceID: "service",
        id: "user1",
        storage: storage,
        displayName: "Test",
        usesSubtitles: true,
        pin: "1234",
        autoplay: true,
        darkTheme: .void,
        lightTheme: .notesApp,
        playbackSpeed: .two,
        loadThumbnailArt: false,
        loadMediaBackgroundArt: false,
        replaceLogosWithText: true,
        preferredLanguage: Locale(identifier: "fr"),
        searchEpisodeTitles: true,
        showFilters: false,
        showSorting: false,
        showRefreshLibrary: false,
        flattenFolders: true,
        hiddenLibraryIDs: ["a", "b"]
    )
}

/// Builds a theme model with a fixed starting state
@MainActor
private func makeTheme() -> ThemeModel {
    ThemeModel(darkTheme: .deepSea, lightTheme: .beach, colorScheme: .dark)
}

/// Tests for `SettingsModel`
@Suite("Settings Model")
@MainActor
public struct SettingsModelTests {
    // MARK: ProfileSwitching

    /// Each case should survive a round trip through its raw value
    @Test
    public func profileSwitchingRoundTrips() {
        for method in SettingsModel.ProfileSwitching.allCases {
            #expect(SettingsModel.ProfileSwitching(rawValue: method.rawValue) == method)
        }
    }

    /// Raw values are persisted, so they must not change
    @Test
    public func profileSwitchingRawValues() {
        #expect(SettingsModel.ProfileSwitching.askOnResume.rawValue == "askOnResume")
        #expect(SettingsModel.ProfileSwitching.askOnLaunch.rawValue == "askOnLaunch")
        #expect(SettingsModel.ProfileSwitching.manual.rawValue == "manual")
    }

    /// Unknown strings fall back to manual
    @Test
    public func profileSwitchingUnknownFallsBackToManual() {
        #expect(SettingsModel.ProfileSwitching(rawValue: "garbage") == .manual)
        #expect(SettingsModel.ProfileSwitching(rawValue: "") == .manual)
    }

    // MARK: Bitrate options

    /// Options run from 100 Mbps down to 100 kbps in descending order
    @Test
    public func bitrateOptionsAreDescending() {
        let options = SettingsModel.bitrateOptions
        #expect(options.first == 100_000_000)
        #expect(options.last == 100_000)
        #expect(options == options.sorted(by: >))
        #expect(Set(options).count == options.count)
    }

    // MARK: Init

    /// Init reads the profile switching method and bitrate from storage
    @Test
    public func initReadsFromStorage() {
        let storage = MockSettingsStorage(profileSwitchingMethod: .manual, bitrate: 5_000_000)
        let model = SettingsModel(user: nil, storage: storage, theme: makeTheme())

        #expect(model.profileSwitchingMethod == .manual)
        #expect(model.bitrate == 5_000_000)
        #expect(storage.profileSwitchWrites.isEmpty)
        #expect(storage.bitrateWrites.isEmpty)
    }

    // MARK: Storage-backed settings

    /// Setting the profile switching method writes it through to storage
    @Test
    public func profileSwitchingWritesToStorage() {
        let storage = MockSettingsStorage()
        let model = SettingsModel(user: nil, storage: storage, theme: makeTheme())

        model.profileSwitchingMethod = .askOnResume

        #expect(model.profileSwitchingMethod == .askOnResume)
        #expect(storage.profileSwitchingMethod == .askOnResume)
        #expect(storage.profileSwitchWrites == [.askOnResume])
    }

    /// Setting the bitrate writes it through to storage, including nil for unlimited
    @Test
    public func bitrateWritesToStorage() {
        let storage = MockSettingsStorage(bitrate: 10_000_000)
        let model = SettingsModel(user: nil, storage: storage, theme: makeTheme())

        model.bitrate = 20_000_000
        model.bitrate = nil

        #expect(model.bitrate == nil)
        #expect(storage.bitrateWrites == [20_000_000, nil])
        #expect(storage.bitrate == nil)
    }

    // MARK: No user

    /// With no user, every user setting reports its default
    @Test
    public func defaultsWithoutUser() {
        let model = SettingsModel(user: nil, storage: MockSettingsStorage(), theme: makeTheme())

        #expect(model.usesSubtitles == false)
        #expect(model.autoplay == false)
        #expect(model.playbackSpeed == .one)
        #expect(model.searchEpisodeTitles == false)
        #expect(model.showFilters == true)
        #expect(model.showSorting == true)
        #expect(model.showRefreshLibrary == true)
        #expect(model.pin == nil)
        #expect(model.loadThumbnailArt == true)
        #expect(model.loadMediaBackgroundArt == true)
        #expect(model.replaceLogosWithText == false)
        #expect(model.langauge == nil)
        #expect(model.flattenFolders == false)
        #expect(model.hiddenLibraryIDs.isEmpty)
    }

    /// With no user, writes to user settings are dropped rather than crashing
    @Test
    public func writesWithoutUserAreIgnored() {
        let model = SettingsModel(user: nil, storage: MockSettingsStorage(), theme: makeTheme())

        model.autoplay = true
        model.showFilters = false
        model.hiddenLibraryIDs = ["x"]

        #expect(model.autoplay == false)
        #expect(model.showFilters == true)
        #expect(model.hiddenLibraryIDs.isEmpty)
    }

    // MARK: With user

    /// Reads pass through to the user
    @Test
    public func readsFromUser() {
        let user = makeUser(storage: MockUserStorage())
        let model = SettingsModel(user: user, storage: MockSettingsStorage(), theme: makeTheme())

        #expect(model.usesSubtitles == true)
        #expect(model.autoplay == true)
        #expect(model.playbackSpeed == .two)
        #expect(model.searchEpisodeTitles == true)
        #expect(model.showFilters == false)
        #expect(model.showSorting == false)
        #expect(model.showRefreshLibrary == false)
        #expect(model.pin == "1234")
        #expect(model.loadThumbnailArt == false)
        #expect(model.loadMediaBackgroundArt == false)
        #expect(model.replaceLogosWithText == true)
        #expect(model.langauge == Locale(identifier: "fr"))
        #expect(model.flattenFolders == true)
        #expect(model.hiddenLibraryIDs == ["a", "b"])
    }

    /// Writes pass through to the user, which then saves itself
    @Test
    public func writesToUser() {
        let userStorage = MockUserStorage()
        let user = makeUser(storage: userStorage)
        let model = SettingsModel(user: user, storage: MockSettingsStorage(), theme: makeTheme())

        model.usesSubtitles = false
        model.autoplay = false
        model.playbackSpeed = .half
        model.searchEpisodeTitles = false
        model.showFilters = true
        model.showSorting = true
        model.showRefreshLibrary = true
        model.pin = nil
        model.loadThumbnailArt = true
        model.loadMediaBackgroundArt = true
        model.replaceLogosWithText = false
        model.langauge = nil
        model.flattenFolders = false
        model.hiddenLibraryIDs = []

        #expect(user.usesSubtitles == false)
        #expect(user.autoplay == false)
        #expect(user.playbackSpeed == .half)
        #expect(user.searchEpisodeTitles == false)
        #expect(user.showFilters == true)
        #expect(user.showSorting == true)
        #expect(user.showRefreshLibrary == true)
        #expect(user.pin == nil)
        #expect(user.loadThumbnailArt == true)
        #expect(user.loadMediaBackgroundArt == true)
        #expect(user.replaceLogosWithText == false)
        #expect(user.preferredLangauge == nil)
        #expect(user.flattenFolders == false)
        #expect(user.hiddenLibraryIDs.isEmpty)
        #expect(userStorage.upsertCount == 14)
    }

    // MARK: Themes

    /// Theme reads come from the theme model, not the user
    @Test
    public func themeReadsFromThemeModel() {
        let user = makeUser(storage: MockUserStorage())
        let model = SettingsModel(user: user, storage: MockSettingsStorage(), theme: makeTheme())

        #expect(model.themeDark == .deepSea)
        #expect(model.themeLight == .beach)
        #expect(model.systemTheme == .dark)
    }

    /// Setting a theme updates both the theme model and the user
    @Test
    public func themeWritesToThemeAndUser() {
        let user = makeUser(storage: MockUserStorage())
        let theme = makeTheme()
        let model = SettingsModel(user: user, storage: MockSettingsStorage(), theme: theme)

        model.themeDark = .spaceVampires
        model.themeLight = .frosty

        #expect(theme.dark == .spaceVampires)
        #expect(theme.light == .frosty)
        #expect(user.darkTheme == .spaceVampires)
        #expect(user.lightTheme == .frosty)
    }

    /// Setting a theme without a user still updates the theme model
    @Test
    public func themeWritesWithoutUser() {
        let theme = makeTheme()
        let model = SettingsModel(user: nil, storage: MockSettingsStorage(), theme: theme)

        model.themeDark = .void
        model.themeLight = .notesApp

        #expect(theme.dark == .void)
        #expect(theme.light == .notesApp)
    }

    /// The system theme only touches the theme model
    @Test
    public func systemThemeWritesToThemeModel() {
        let userStorage = MockUserStorage()
        let user = makeUser(storage: userStorage)
        let theme = makeTheme()
        let model = SettingsModel(user: user, storage: MockSettingsStorage(), theme: theme)

        model.systemTheme = .light

        #expect(theme.systemColorScheme == .light)
        #expect(model.systemTheme == .light)
        #expect(userStorage.upsertCount == 0)
    }

    // MARK: switchUser

    /// Switching users loads that user's settings and themes
    @Test
    public func switchUserLoadsNewUser() {
        let theme = makeTheme()
        let model = SettingsModel(user: nil, storage: MockSettingsStorage(), theme: theme)
        let user = makeUser(storage: MockUserStorage())

        model.switchUser(to: user)

        #expect(model.autoplay == true)
        #expect(model.pin == "1234")
        #expect(model.themeDark == .void)
        #expect(model.themeLight == .notesApp)
        #expect(theme.dark == .void)
        #expect(theme.light == .notesApp)
    }

    /// After switching, writes go to the new user only
    @Test
    public func switchUserRedirectsWrites() {
        let first = makeUser(storage: MockUserStorage())
        let second = makeUser(storage: MockUserStorage())
        let model = SettingsModel(user: first, storage: MockSettingsStorage(), theme: makeTheme())

        model.switchUser(to: second)
        model.autoplay = false

        #expect(second.autoplay == false)
        #expect(first.autoplay == true)
    }
}
