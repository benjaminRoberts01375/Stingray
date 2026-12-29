//
//  UserModel.swift
//  StingrayTVOSTests
//
//  Created by Ben Roberts on 12/15/26.
//

import Foundation
@testable import Stingray
import Testing

/// In-memory user storage that records what the model writes to it, and lets a test simulate iCloud changes
@MainActor
private final class MockUserStorage: UserStorageProtocol {
    var userIDs: [String]
    var activeUserID: String?
    var users: [String: User] = [:]

    var upsertCount = 0
    var deletedIDs: [String] = []
    var setUserIDsWrites: [[String]] = []
    var activeUserIDWrites: [String] = []

    let externalChanges: AsyncStream<[StorageKeys]>
    private let continuation: AsyncStream<[StorageKeys]>.Continuation

    /// Creates storage seeded with starting values
    /// - Parameters:
    ///   - userIDs: IDs the storage starts out knowing about
    ///   - activeUserID: ID of the signed in user, if any
    init(userIDs: [String] = [], activeUserID: String? = nil) {
        self.userIDs = userIDs
        self.activeUserID = activeUserID
        let (stream, continuation) = AsyncStream.makeStream(of: [StorageKeys].self)
        self.externalChanges = stream
        self.continuation = continuation
    }

    /// Pretends another device changed the given keys
    func simulateExternalChange(_ keys: [StorageKeys]) { self.continuation.yield(keys) }

    func getUserIDs() -> [String] { self.userIDs }

    func setUserIDs(_ userIDs: [String]) {
        self.userIDs = userIDs
        self.setUserIDsWrites.append(userIDs)
    }

    func getActiveUserID() -> String? { self.activeUserID }

    func setActiveUserID(id: String) {
        self.activeUserID = id
        self.activeUserIDWrites.append(id)
    }

    func upsertUser(user: any UserProtocol) {
        self.upsertCount += 1
        if let user = user as? User { self.users[user.id] = user }
    }

    func getUser(userID: String) -> User? { self.users[userID] }

    func deleteUser(userID: String) {
        self.deletedIDs.append(userID)
        self.users[userID] = nil
    }
}

/// Builds a user with known, non-default settings
@MainActor
private func makeUser(
    id: String = "user1",
    storage: UserStorageProtocol,
    autoplay: Bool = true
) -> User {
    User(
        serviceURL: URL(string: "https://example.com")!,
        serviceType: .Jellyfin(UserJellyfin(accessToken: "token", sessionID: "session")),
        serviceID: "service",
        id: id,
        storage: storage,
        displayName: "Test",
        usesSubtitles: true,
        pin: "1234",
        autoplay: autoplay,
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

/// Polls until a condition holds, for state that is updated from a background observation task
/// - Parameter condition: Condition to wait for
/// - Returns: `true` if the condition held before the timeout
@MainActor
private func waitUntil(_ condition: () -> Bool) async -> Bool {
    for _ in 0..<200 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}

/// Minimal JSON for a user containing only the required fields
private let minimalUserJSON = """
{
    "serviceURL": "https://example.com",
    "serviceType": {"type": "Jellyfin", "jellyfinData": {"accessToken": "t", "sessionID": "s"}},
    "serviceID": "service",
    "id": "user1",
    "displayName": "Test"
}
"""

/// Tests for `UserModel`, `User`, and their supporting types
@Suite("User Model")
@MainActor
public struct UserModelTests {
    // MARK: Init

    /// With nothing stored there is no active user and no known IDs
    @Test
    public func initWithEmptyStorage() {
        let storage = MockUserStorage()
        let model = UserModel(storage: storage)

        #expect(model.activeUser == nil)
        #expect(model.userIDs.isEmpty)
        #expect(storage.activeUserIDWrites.isEmpty)
        #expect(storage.upsertCount == 0)
    }

    /// Init loads the known IDs and restores the active user.
    /// Restoring goes through `activeUser`'s `didSet`, so it also re-saves the user. That is not asserted either way.
    @Test
    public func initRestoresActiveUser() {
        let storage = MockUserStorage(userIDs: ["user1", "user2"], activeUserID: "user1")
        let user = makeUser(storage: storage)
        storage.users["user1"] = user

        let model = UserModel(storage: storage)

        #expect(model.userIDs == ["user1", "user2"])
        #expect(model.activeUser === user)
        #expect(storage.activeUserID == "user1")
    }

    /// An active ID whose user can't be loaded leaves the model signed out
    @Test
    public func initWithMissingActiveUser() {
        let storage = MockUserStorage(userIDs: ["ghost"], activeUserID: "ghost")
        let model = UserModel(storage: storage)

        #expect(model.activeUser == nil)
    }

    // MARK: activeUser

    /// Signing a user in records them as active and saves them
    @Test
    public func settingActiveUserPersists() {
        let storage = MockUserStorage()
        let model = UserModel(storage: storage)
        let user = makeUser(storage: storage)
        storage.upsertCount = 0

        model.activeUser = user

        #expect(storage.activeUserIDWrites == ["user1"])
        #expect(storage.activeUserID == "user1")
        #expect(storage.upsertCount == 1)
        #expect(storage.users["user1"] === user)
    }

    /// Signing out doesn't touch storage
    @Test
    public func clearingActiveUserDoesNotWrite() {
        let storage = MockUserStorage()
        let model = UserModel(storage: storage)
        model.activeUser = makeUser(storage: storage)
        let writes = storage.activeUserIDWrites.count
        let upserts = storage.upsertCount

        model.activeUser = nil

        #expect(storage.activeUserIDWrites.count == writes)
        #expect(storage.upsertCount == upserts)
    }

    // MARK: Creating users

    /// New users get Stingray's defaults and the supplied identity
    @Test
    public func createUserAppliesDefaults() {
        let model = UserModel(storage: MockUserStorage())
        let serviceType = ServiceType.Jellyfin(UserJellyfin(accessToken: "token", sessionID: "session"))

        let user = model.createUser(
            serviceURL: URL(string: "https://example.com")!,
            serviceType: serviceType,
            serviceID: "service",
            id: "abc",
            displayName: "Ben"
        )

        #expect(user.id == "abc")
        #expect(user.displayName == "Ben")
        #expect(user.serviceID == "service")
        #expect(user.serviceURL == URL(string: "https://example.com")!)
        #expect(user.serviceType == serviceType)

        #expect(user.usesSubtitles == false)
        #expect(user.pin == nil)
        #expect(user.autoplay == false)
        #expect(user.darkTheme == .deepSea)
        #expect(user.lightTheme == .beach)
        #expect(user.playbackSpeed == .one)
        #expect(user.loadThumbnailArt == true)
        #expect(user.loadMediaBackgroundArt == true)
        #expect(user.replaceLogosWithText == false)
        #expect(user.preferredLangauge == nil)
        #expect(user.searchEpisodeTitles == false)
        #expect(user.showFilters == true)
        #expect(user.showSorting == true)
        #expect(user.showRefreshLibrary == true)
        #expect(user.flattenFolders == false)
        #expect(user.hiddenLibraryIDs.isEmpty)
    }

    /// Creating a user stores them and registers their ID
    @Test
    public func createUserStoresAndRegisters() {
        let storage = MockUserStorage()
        let model = UserModel(storage: storage)

        let user = model.createUser(
            serviceURL: URL(string: "https://example.com")!,
            serviceType: .Jellyfin(UserJellyfin(accessToken: "t", sessionID: "s")),
            serviceID: "service",
            id: "abc",
            displayName: "Ben"
        )

        #expect(storage.users["abc"] === user)
        #expect(model.userIDs == ["abc"])
        #expect(storage.userIDs == ["abc"])
    }

    /// A created user is attached to storage, so later changes save themselves
    @Test
    public func createdUserSavesChanges() {
        let storage = MockUserStorage()
        let model = UserModel(storage: storage)
        let user = model.createUser(
            serviceURL: URL(string: "https://example.com")!,
            serviceType: .Jellyfin(UserJellyfin(accessToken: "t", sessionID: "s")),
            serviceID: "service",
            id: "abc",
            displayName: "Ben"
        )
        let before = storage.upsertCount

        user.autoplay = true

        #expect(storage.upsertCount == before + 1)
    }

    /// Signing in as the same account twice maps to one ID
    @Test
    public func createUserTwiceWithSameIDDoesNotDuplicate() {
        let storage = MockUserStorage()
        let model = UserModel(storage: storage)

        for _ in 0..<2 {
            _ = model.createUser(
                serviceURL: URL(string: "https://example.com")!,
                serviceType: .Jellyfin(UserJellyfin(accessToken: "t", sessionID: "s")),
                serviceID: "service",
                id: "abc",
                displayName: "Ben"
            )
        }

        #expect(model.userIDs == ["abc"])
        #expect(storage.userIDs == ["abc"])
    }

    // MARK: Reading users

    /// `getUsers` returns every known user
    @Test
    public func getUsersReturnsAllKnownUsers() {
        let storage = MockUserStorage(userIDs: ["a", "b"])
        storage.users["a"] = makeUser(id: "a", storage: storage)
        storage.users["b"] = makeUser(id: "b", storage: storage)
        let model = UserModel(storage: storage)

        #expect(Set(model.getUsers().map(\.id)) == ["a", "b"])
    }

    /// IDs whose user can't be loaded are skipped
    @Test
    public func getUsersSkipsUnloadableUsers() {
        let storage = MockUserStorage(userIDs: ["a", "missing"])
        storage.users["a"] = makeUser(id: "a", storage: storage)
        let model = UserModel(storage: storage)

        #expect(model.getUsers().map(\.id) == ["a"])
    }

    /// `getUser` finds a stored user, and returns nil for unknown IDs
    @Test
    public func getUserByID() {
        let storage = MockUserStorage(userIDs: ["a"])
        storage.users["a"] = makeUser(id: "a", storage: storage)
        let model = UserModel(storage: storage)

        #expect(model.getUser(id: "a")?.id == "a")
        #expect(model.getUser(id: "nope") == nil)
    }

    // MARK: Deleting users

    /// Deleting a user removes them from storage and from the known IDs
    @Test
    public func deleteUserRemovesFromStorage() {
        let storage = MockUserStorage(userIDs: ["a", "b"])
        storage.users["a"] = makeUser(id: "a", storage: storage)
        storage.users["b"] = makeUser(id: "b", storage: storage)
        let model = UserModel(storage: storage)

        model.deleteUser("a")

        #expect(model.userIDs == ["b"])
        #expect(storage.userIDs == ["b"])
        #expect(storage.deletedIDs == ["a"])
        #expect(model.getUser(id: "a") == nil)
    }

    /// Deleting someone other than the signed in user leaves the session alone
    @Test
    public func deleteOtherUserKeepsActiveUser() {
        let storage = MockUserStorage(userIDs: ["a", "b"], activeUserID: "a")
        storage.users["a"] = makeUser(id: "a", storage: storage)
        storage.users["b"] = makeUser(id: "b", storage: storage)
        let model = UserModel(storage: storage)

        model.deleteUser("b")

        #expect(model.activeUser?.id == "a")
    }

    /// Deleting the signed in user signs them out, and they can no longer write themselves back to storage
    @Test
    public func deleteActiveUserSignsOutAndDetaches() {
        let storage = MockUserStorage(userIDs: ["a"], activeUserID: "a")
        let user = makeUser(id: "a", storage: storage)
        storage.users["a"] = user
        let model = UserModel(storage: storage)

        model.deleteUser("a")
        let upserts = storage.upsertCount
        user.autoplay.toggle()

        #expect(model.activeUser == nil)
        #expect(storage.upsertCount == upserts)
        #expect(storage.users["a"] == nil)
    }

    // MARK: Reset

    /// Resetting puts the resettable settings back to their defaults
    @Test
    public func resetRestoresDefaults() {
        let storage = MockUserStorage()
        let model = UserModel(storage: storage)
        let user = makeUser(storage: storage)

        model.reset(user: user)

        #expect(user.usesSubtitles == false)
        #expect(user.pin == nil)
        #expect(user.autoplay == false)
        #expect(user.darkTheme == .deepSea)
        #expect(user.lightTheme == .beach)
        #expect(user.loadThumbnailArt == true)
        #expect(user.loadMediaBackgroundArt == true)
        #expect(user.replaceLogosWithText == false)
        #expect(user.preferredLangauge == nil)
        #expect(user.searchEpisodeTitles == false)
        #expect(user.showFilters == true)
        #expect(user.showSorting == true)
    }

    /// Reset never changes who the user is
    @Test
    public func resetKeepsIdentity() {
        let storage = MockUserStorage()
        let model = UserModel(storage: storage)
        let user = makeUser(storage: storage)

        model.reset(user: user)

        #expect(user.id == "user1")
        #expect(user.displayName == "Test")
        #expect(user.serviceID == "service")
        #expect(user.serviceType == .Jellyfin(UserJellyfin(accessToken: "token", sessionID: "session")))
    }

    // MARK: iCloud changes

    /// A change to the active user's record is folded into the same instance
    @Test
    public func externalChangeUpdatesActiveUserInPlace() async {
        let storage = MockUserStorage(userIDs: ["a"], activeUserID: "a")
        let user = makeUser(id: "a", storage: storage, autoplay: true)
        storage.users["a"] = user
        let model = UserModel(storage: storage)

        // The "other device" stored a copy of the user with a different setting
        storage.users["a"] = makeUser(id: "a", storage: storage, autoplay: false)
        storage.simulateExternalChange([.user("a")])

        #expect(await waitUntil { user.autoplay == false })
        #expect(model.activeUser === user)
    }

    /// Applying a change from the cloud doesn't echo it straight back to the cloud
    @Test
    public func externalChangeDoesNotEchoBackToStorage() async {
        let storage = MockUserStorage(userIDs: ["a"], activeUserID: "a")
        let user = makeUser(id: "a", storage: storage, autoplay: true)
        storage.users["a"] = user
        let model = UserModel(storage: storage)
        let upserts = storage.upsertCount

        storage.users["a"] = makeUser(id: "a", storage: storage, autoplay: false)
        storage.simulateExternalChange([.user("a")])

        #expect(await waitUntil { user.autoplay == false })
        #expect(storage.upsertCount == upserts)
        _ = model
    }

    /// A change to the list of IDs refreshes the known IDs
    @Test
    public func externalChangeRefreshesUserIDs() async {
        let storage = MockUserStorage(userIDs: ["a"])
        let model = UserModel(storage: storage)

        storage.userIDs = ["a", "b"]
        storage.simulateExternalChange([.userIDs])

        #expect(await waitUntil { model.userIDs == ["a", "b"] })
    }

    /// Changes to users who aren't signed in are ignored, since they're re-read when shown
    @Test
    public func externalChangeToInactiveUserIsIgnored() async {
        let storage = MockUserStorage(userIDs: ["a", "b"], activeUserID: "a")
        let user = makeUser(id: "a", storage: storage, autoplay: true)
        storage.users["a"] = user
        storage.users["b"] = makeUser(id: "b", storage: storage, autoplay: false)
        let model = UserModel(storage: storage)

        storage.simulateExternalChange([.user("b")])
        // A later, observable change proves the earlier one has already been processed
        storage.userIDs = ["a", "b", "c"]
        storage.simulateExternalChange([.userIDs])

        #expect(await waitUntil { model.userIDs.contains("c") })
        #expect(user.autoplay == true)
    }

    /// If the changed user can't be reloaded the in-memory copy is kept
    @Test
    public func externalChangeWithUnloadableUserKeepsMemoryCopy() async {
        let storage = MockUserStorage(userIDs: ["a"], activeUserID: "a")
        let user = makeUser(id: "a", storage: storage, autoplay: true)
        storage.users["a"] = user
        let model = UserModel(storage: storage)

        storage.users["a"] = nil
        storage.simulateExternalChange([.user("a")])
        storage.userIDs = ["a", "c"]
        storage.simulateExternalChange([.userIDs])

        #expect(await waitUntil { model.userIDs.contains("c") })
        #expect(model.activeUser === user)
        #expect(user.autoplay == true)
    }

    // MARK: User saving

    /// Every setting writes the user back to storage when changed
    @Test
    public func userSavesOnEveryChange() {
        let storage = MockUserStorage()
        let user = makeUser(storage: storage)
        storage.upsertCount = 0

        user.usesSubtitles = false
        user.pin = nil
        user.autoplay = false
        user.darkTheme = .deepSea
        user.lightTheme = .beach
        user.playbackSpeed = .half
        user.loadThumbnailArt = true
        user.loadMediaBackgroundArt = true
        user.replaceLogosWithText = false
        user.preferredLangauge = nil
        user.searchEpisodeTitles = false
        user.showFilters = true
        user.showSorting = true
        user.showRefreshLibrary = true
        user.flattenFolders = false
        user.hiddenLibraryIDs = []

        #expect(storage.upsertCount == 16)
    }

    /// Changing connection details also saves
    @Test
    public func userSavesServiceChanges() {
        let storage = MockUserStorage()
        let user = makeUser(storage: storage)
        storage.upsertCount = 0

        user.serviceURL = URL(string: "https://other.example.com")!
        user.serviceType = .Jellyfin(UserJellyfin(accessToken: "new", sessionID: "new"))
        user.serviceID = "other"

        #expect(storage.upsertCount == 3)
    }

    /// A detached user keeps changing in memory without crashing
    @Test
    public func detachedUserDoesNotSave() {
        let storage = MockUserStorage()
        let user = makeUser(storage: storage)
        user.attach(storage: nil)
        storage.upsertCount = 0

        user.autoplay = false

        #expect(user.autoplay == false)
        #expect(storage.upsertCount == 0)
    }

    /// Reattaching storage resumes saving
    @Test
    public func reattachedUserSaves() {
        let first = MockUserStorage()
        let second = MockUserStorage()
        let user = makeUser(storage: first)

        user.attach(storage: second)
        user.autoplay = false

        #expect(first.upsertCount == 0)
        #expect(second.upsertCount == 1)
    }

    // MARK: apply(from:)

    /// Applying copies every setting onto the existing instance
    @Test
    public func applyCopiesSettings() {
        let storage = MockUserStorage()
        let target = makeUser(storage: storage)
        let source = User(
            serviceURL: URL(string: "https://other.example.com")!,
            serviceType: .Jellyfin(UserJellyfin(accessToken: "new", sessionID: "new")),
            serviceID: "other",
            id: "user1",
            storage: MockUserStorage(),
            displayName: "Test",
            usesSubtitles: false,
            pin: nil,
            autoplay: false,
            darkTheme: .deepSea,
            lightTheme: .beach,
            playbackSpeed: .half,
            loadThumbnailArt: true,
            loadMediaBackgroundArt: true,
            replaceLogosWithText: false,
            preferredLanguage: nil,
            searchEpisodeTitles: false,
            showFilters: true,
            showSorting: true,
            showRefreshLibrary: true,
            flattenFolders: false,
            hiddenLibraryIDs: []
        )

        target.apply(from: source)

        #expect(target.serviceURL == source.serviceURL)
        #expect(target.serviceType == source.serviceType)
        #expect(target.serviceID == "other")
        #expect(target.usesSubtitles == false)
        #expect(target.pin == nil)
        #expect(target.autoplay == false)
        #expect(target.darkTheme == .deepSea)
        #expect(target.lightTheme == .beach)
        #expect(target.playbackSpeed == .half)
        #expect(target.loadThumbnailArt == true)
        #expect(target.loadMediaBackgroundArt == true)
        #expect(target.replaceLogosWithText == false)
        #expect(target.preferredLangauge == nil)
        #expect(target.searchEpisodeTitles == false)
        #expect(target.showFilters == true)
        #expect(target.showSorting == true)
        #expect(target.showRefreshLibrary == true)
        #expect(target.flattenFolders == false)
        #expect(target.hiddenLibraryIDs.isEmpty)
    }

    /// Applying never writes to storage, but later changes still do
    @Test
    public func applyDoesNotSave() {
        let storage = MockUserStorage()
        let target = makeUser(storage: storage)
        let source = makeUser(storage: MockUserStorage(), autoplay: false)
        storage.upsertCount = 0

        target.apply(from: source)
        #expect(storage.upsertCount == 0)

        target.autoplay = true
        #expect(storage.upsertCount == 1)
    }

    // MARK: Identity

    /// Users are equal and hash alike when their IDs match, regardless of settings
    @Test
    public func equalityAndHashingUseID() {
        let storage = MockUserStorage()
        let first = makeUser(id: "same", storage: storage, autoplay: true)
        let second = makeUser(id: "same", storage: storage, autoplay: false)
        let other = makeUser(id: "different", storage: storage)

        #expect(first == second)
        #expect(first != other)
        #expect(Set([first, second, other]).count == 2)
    }

    // MARK: Codable

    /// A user survives an encode/decode round trip
    @Test
    public func userRoundTrips() throws {
        let user = makeUser(storage: MockUserStorage())

        let data = try JSONEncoder().encode(user)
        let decoded = try JSONDecoder().decode(User.self, from: data)

        #expect(decoded.id == user.id)
        #expect(decoded.displayName == user.displayName)
        #expect(decoded.serviceURL == user.serviceURL)
        #expect(decoded.serviceType == user.serviceType)
        #expect(decoded.serviceID == user.serviceID)
        #expect(decoded.usesSubtitles == user.usesSubtitles)
        #expect(decoded.pin == user.pin)
        #expect(decoded.autoplay == user.autoplay)
        #expect(decoded.darkTheme == user.darkTheme)
        #expect(decoded.lightTheme == user.lightTheme)
        #expect(decoded.playbackSpeed == user.playbackSpeed)
        #expect(decoded.loadThumbnailArt == user.loadThumbnailArt)
        #expect(decoded.loadMediaBackgroundArt == user.loadMediaBackgroundArt)
        #expect(decoded.replaceLogosWithText == user.replaceLogosWithText)
        #expect(decoded.preferredLangauge == user.preferredLangauge)
        #expect(decoded.searchEpisodeTitles == user.searchEpisodeTitles)
        #expect(decoded.showFilters == user.showFilters)
        #expect(decoded.showSorting == user.showSorting)
        #expect(decoded.showRefreshLibrary == user.showRefreshLibrary)
        #expect(decoded.flattenFolders == user.flattenFolders)
        #expect(decoded.hiddenLibraryIDs == user.hiddenLibraryIDs)
    }

    /// Only the user's data is encoded, never the storage or internal state
    @Test
    public func encodingExcludesStorage() throws {
        let user = makeUser(storage: MockUserStorage())

        let data = try JSONEncoder().encode(user)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(object["storage"] == nil)
        #expect(object["isApplyingExternalChange"] == nil)
        #expect(object["id"] as? String == "user1")
    }

    /// Optional settings are omitted rather than written as null
    @Test
    public func encodingOmitsNilOptionals() throws {
        let user = makeUser(storage: MockUserStorage())
        user.pin = nil
        user.preferredLangauge = nil

        let data = try JSONEncoder().encode(user)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        #expect(object["pin"] == nil)
        #expect(object["preferredLangauge"] == nil)
    }

    /// Settings added in later versions fall back to defaults when absent from stored data
    @Test
    public func decodingMissingSettingsUsesDefaults() throws {
        let user = try JSONDecoder().decode(User.self, from: Data(minimalUserJSON.utf8))

        #expect(user.id == "user1")
        #expect(user.pin == nil)
        #expect(user.usesSubtitles == false)
        #expect(user.autoplay == false)
        #expect(user.darkTheme == .deepSea)
        #expect(user.lightTheme == .beach)
        #expect(user.playbackSpeed == .one)
        #expect(user.loadThumbnailArt == true)
        #expect(user.loadMediaBackgroundArt == true)
        #expect(user.replaceLogosWithText == false)
        #expect(user.preferredLangauge == nil)
        #expect(user.searchEpisodeTitles == false)
        #expect(user.showFilters == true)
        #expect(user.showSorting == true)
        #expect(user.showRefreshLibrary == true)
        #expect(user.flattenFolders == false)
        #expect(user.hiddenLibraryIDs.isEmpty)
    }

    /// A malformed setting falls back to its default rather than failing the whole user
    @Test
    public func decodingMalformedSettingUsesDefault() throws {
        var object = try #require(
            try JSONSerialization.jsonObject(with: Data(minimalUserJSON.utf8)) as? [String: Any]
        )
        object["autoplay"] = "not a bool"
        object["showFilters"] = 7
        let data = try JSONSerialization.data(withJSONObject: object)

        let user = try JSONDecoder().decode(User.self, from: data)

        #expect(user.autoplay == false)
        #expect(user.showFilters == true)
    }

    /// Each required field is reported by name when missing
    @Test(arguments: ["serviceURL", "serviceType", "serviceID", "id", "displayName"])
    public func decodingMissingRequiredKeyThrows(key: String) throws {
        var object = try #require(
            try JSONSerialization.jsonObject(with: Data(minimalUserJSON.utf8)) as? [String: Any]
        )
        object[key] = nil
        let data = try JSONSerialization.data(withJSONObject: object)

        #expect(throws: JSONError.self) {
            try JSONDecoder().decode(User.self, from: data)
        }
    }

    // MARK: PlaybackSpeed

    /// Rates handed to the player must not change
    @Test
    public func playbackSpeedValues() {
        #expect(PlaybackSpeed.quarter.value == 0.25)
        #expect(PlaybackSpeed.half.value == 0.5)
        #expect(PlaybackSpeed.one.value == 1)
        #expect(PlaybackSpeed.oneAndQuarter.value == 1.25)
        #expect(PlaybackSpeed.oneAndHalf.value == 1.5)
        #expect(PlaybackSpeed.two.value == 2)
    }

    /// Labels shown to the viewer
    @Test
    public func playbackSpeedNames() {
        #expect(PlaybackSpeed.quarter.name == "0.25x")
        #expect(PlaybackSpeed.half.name == "0.5x")
        #expect(PlaybackSpeed.one.name == "1x")
        #expect(PlaybackSpeed.oneAndQuarter.name == "1.25x")
        #expect(PlaybackSpeed.oneAndHalf.name == "1.5x")
        #expect(PlaybackSpeed.two.name == "2x")
    }

    /// Speeds are listed slowest to fastest, each with a distinct rate
    @Test
    public func playbackSpeedCasesAreOrdered() {
        let values = PlaybackSpeed.allCases.map(\.value)

        #expect(values.count == 6)
        #expect(values == values.sorted())
        #expect(Set(values).count == values.count)
    }

    /// Every speed survives a round trip through JSON
    @Test
    public func playbackSpeedRoundTrips() throws {
        for speed in PlaybackSpeed.allCases {
            let data = try JSONEncoder().encode([speed])
            #expect(try JSONDecoder().decode([PlaybackSpeed].self, from: data) == [speed])
        }
    }

    // MARK: ServiceType

    /// The persisted name for Jellyfin must not change
    @Test
    public func serviceTypeRawValue() {
        #expect(ServiceType.Jellyfin(UserJellyfin(accessToken: "t", sessionID: "s")).rawValue == "Jellyfin")
    }

    /// A service type keeps its credentials through a round trip, tagged with its type
    @Test
    public func serviceTypeRoundTrips() throws {
        let serviceType = ServiceType.Jellyfin(UserJellyfin(accessToken: "token", sessionID: "session"))

        let data = try JSONEncoder().encode(serviceType)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let decoded = try JSONDecoder().decode(ServiceType.self, from: data)

        #expect(object["type"] as? String == "Jellyfin")
        #expect(decoded == serviceType)
    }

    /// An unrecognised service tag is rejected
    @Test
    public func serviceTypeUnknownTypeThrows() {
        let json = #"{"type": "Plex", "jellyfinData": {"accessToken": "t", "sessionID": "s"}}"#

        #expect(throws: JSONError.self) {
            try JSONDecoder().decode(ServiceType.self, from: Data(json.utf8))
        }
    }

    /// Jellyfin credentials missing from a Jellyfin entry are rejected
    @Test
    public func serviceTypeMissingCredentialsThrows() {
        let json = #"{"type": "Jellyfin"}"#

        #expect(throws: JSONError.self) {
            try JSONDecoder().decode(ServiceType.self, from: Data(json.utf8))
        }
    }
}
