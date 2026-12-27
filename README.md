![Stingray Logo](https://github.com/user-attachments/assets/1909af68-b4af-42cf-b562-906cb80c8527)

# Stingray

### A super native, super fast Jellyfin client

![License](https://img.shields.io/badge/License-MIT-red)
![platforms](https://img.shields.io/badge/platforms-tvOS-green) ![tvOS](https://img.shields.io/badge/tvOS-18%2E0%2B-blue)

[![Download on Apple TV](https://developer.apple.com/app-store/marketing/guidelines/images/badge-download-on-apple-tv.svg)](https://apps.apple.com/us/app/stingray-streaming/id6756280505)&nbsp;&nbsp;&nbsp;<a href="https://testflight.apple.com/join/GSgjYB22"><img src="https://testflight.apple.com/images/testflight-iOS-400x400_1x_40.png" width="50pt" alt="Download on TestFlight"></a>

## Key Features

- Stream full or partial bitrate content.
- Pick and choose your video streams, audio streams, and subtitles.
- Compatible with movies and shows.
- Switch episodes within the player.
- PiP.
- View content metadata like actors/directors, episode/series descriptions, and ratings.
- Resume movies and episodes.
- Multiple servers & profiles.
  - PIN Support.
  - Per-profile theming
- Integrates with optional loud noise reduction and voice boosting.
- Content fuzzy searching.
  - Search movies, show titles, and episode titles.
- Connect via HTTP or HTTPS.
- Quick Connect.
- Strong Accessibility Support.

This is an unofficial Jellyfin companion app to make watching your content easier on your Apple TV.
To use Stingray, you must have a Jellyfin server setup either on your own network or in the cloud. Find out more at [jellyfin.org](https://jellyfin.org).

## Walkthrough

### Home

![Home](https://github.com/user-attachments/assets/6da1375b-a57c-4829-9e6b-827d47d146d9)
Quickly continue shows, and browse newly uploaded content.

### Player

![Player](https://github.com/user-attachments/assets/4ce92a94-8e14-4853-9515-7437c7202d6b)
Supports last episode, picking episodes, next episode, subtitles, audio streams, video streams, reduce loud noises & vocal boosting, and PiP.

### Media Preview

![Media Details 1](https://github.com/user-attachments/assets/fce61426-a6e3-4388-8060-52c20c1ea315)
A clean view of the content art with quick access to content metadata.

### Media Details

![Media Details 2](https://github.com/user-attachments/assets/cf0954fb-7d0d-4a03-a412-3b0050f2d8a4)
Extensive content metadata.

### Settings

![Settings](https://github.com/user-attachments/assets/90a8dfb7-35ea-4bd3-bb44-acf37d9c754c)

Configure Stingray to look and feel how you want it.
## TO-DOne

- Features
  - Playback
    - Home video support
    - Apple TV 4k (4th gen) AV1 support
  - Settings
    - Optionally maintain media's sub-folder layout, or flatten sub-folders
    - Show and hide libraries from the UI
      - Content from these libraries may still be discoverable
  - Library
    - Support clicking on a person to view all media with that person in it
      - All people are synced ahead of time
  - UI
    - Allow `MediaCard`s to resize based on the type of content
      - Home videos and sub-folders have a 4:3 layout instead of 2:3 (2x in width)
    - Support Jellyfin Collections
    - Support Jellyfin Sub-Folders
    - Support mixed media types in library views
    - Media without a tagline no longer takes up the space for a tagline
    - Show library media counter digit separators
    - Disable resync button while syncing
    - Support displaying multiple errors
    - Introduce a pill-shaped error button
    - Remove ultraThinMaterial from metadata and description backgrounds
    - Hide season picker when there's 0-1 seasons
    - Use loaded image for background blur
    - All spinners now have their text to the right of the spinner
    - Play buttons use improved icons and provide more information when errors arise
    - Display TV episodes with no media sources and display them as unavailable
    - Lessen the padding around episode titles
- Bug Fixes
  - Fix inconsistent padding around filter and sorting divider
  - Fix edge case where TV shows in a movie (or other type of) library don't load episodes
  - Enable localizations for media types
  - Fixed clipping of top log entry when viewing logs
  - `String(duration:)` no longer crashes on `.nan` and `.infinity` and supports negative `TimeInterval`s
  - `String.pascalCaseToSpaces()` now correctly handles a sequence of uppercase letters, like in "HTTP", and resists adding extra spaces when a space already exists
  - When loading special features, set the special features status to loading
  - If seasons fail to load, inform the user instead of showing a spinner forever
    - When the detail media view becomes loaded, and seasons previously failed to load, try again
  - Support dropping pages when requesting library media
  - Support retrying when a library fails to load content
  - Improved bottom shelf sliding animation to fix overlapping issues
  - Fix movies not restarting when early or late into the playtime
  - Improve episode focusing by specifying the thumbnail, not the description
  - Skip TV episodes that have no media sources for next up
  - Fix episode titles not centering in no-thumbnail mode
  - Added several missing localizations by requiring `RError` summaries to be `LocalizedStringKey`
  - No image available icon now has a slash through it
  - Fix TV episodes not restarting when barely watched
  - Fix potential double playback
  - Fix lookup not searching collections
  - Fix maximum bitrate getting reset when the player gets stopped
- Performance
  - Reduced number of checks for library filters and maturity settings
  - Cache profile images
  - Improved real-world performance of library syncing
    - Paging uses data gathered from the Jellyfin API instead of full-sending it on the first library
    - Visible libraries load first
  - Fix searching libraries twice when opening media
- Cleanups
  - Renamed `TVSeasonsAvailable` to `TVSeasonsStatus`
  - Split out the `MediaModel` into `MovieModel`, `TVShowModel`, and `HomeVideoModel`
    - Specify media type in missing titles
      - Translation support
  - Reworked library storage to make media types more expressive, utilizing an enum that holds protocols that define the type of media, instead of a single generic media item
  - Reworked the TopShelf's access to code in the main Stingray application
  - Split the media card large title text into a separate view
  - Merge functionality between resyncing and initial library synching
  - Create a base `MetadataProtocol` and new `GroupMetadataProtocol`
  - Moved `MediaType` into `MediaStorage`, and made the Jellyfin API strings explicit
  - `MediaCard` sizes now refer to the art instead of the whole `MediaCard`, allowing for explicit aspect ratios
  - `MediaPersonProtocol` now requires a `MediaImagesProtocol` instead of a concrete `MediaImageBlurHashes`
  - Convert `Duration.roundedTime()` to a `String(from:)` init
  - Rework custom String inits to require "from" as the input parameter
  - Convert `Int.formatMegabitsPerSec(:)` to a `String(bits:)` init
    - Avoid scientific notation on extremely low bitrates
  - Allow passing `any AdvancedNetworkProtocol` to the `JellyfinModel`
  - Reorganize streaming service file naming to more closely mirror the media models
  - Preserve the default init for `APILoginResponse`
  - Make all `JellyfinModel` inits public
  - Move the navigation destination to the TV Show player into the `DashboardView`
  - Centralize maximum number of requests in-flight
  - Unify the status types to all use a single type with `typealias`es
  - Set the default build config to Debug instead of Release
  - Standardize view code layout. Optimized for a 27" display
  - Indentation fixes
  - Create a reusable `SettingsSectionView` to wrap all section views in a consistent style and enforce translation
  - Spread out the settings view into distinct views and previews
  - Require all `Spacer`s to contain a minLength
- Testing
  - It begins
  - SwiftLint support with a couple fewer rules
  - `String(duration:)` with positive, negative, `.nan`, and `.infinity`
  - `Array.chunked(init:)` with evenly even/oddly divisible, massive chunk sizes, empty starting array, and negative chunk sizes
  - `CGSize` divided by `CGFloat` testing with every type of `CGFloat`
  - `KeyedDecodingContainer.decodeAllAvailable(:, forKey: )` with all valid elements, mix of good and bad, all invalid, missing key, missing required elements in within an object
  - `String(from: Duration)` with positive and negative durations from a wide range of lengths
  - `String(bits: Int?)` with positive, negative, and nil cases
  - `Locale.languageDisplayName` testing with language, region, and nil tests
  - `String.pascalCaseToSpaces()` testing with uppercase, lowercase, punctuation, spaces, and non-ASCII characters
  - `TimeInterval` ticks for converting to and from Jellyfin ticks using negative, positive, and fractional numbers
  - `AppendableIterator` for advancing, inserting mid-advance, empty, inserting after empty, and more
  - `LibraryModel` init with good and bad JSON
  - `ISO8601DateFormatter` tests with fractional times, time zone conversions, and format changes
  - `SeasonArray` tests with no seasons, empty seasons, and empty media sources with varying amounts of watched content, and wrapping to the start
  - `URL` tests with building valid and invalid URLs
  - Add unique testing for each of the media model types, including grouped media
  - Broad testing of the `JellyfinModel`
  - Testing for People syncing
  - Testing for the `SettingsModel` with enum raw values, bitrate option ordering, reading/writing from/to storage with fallbacks, and themes
  - Testing for the `UserModel` with active user tests, iCloud reconciling, user encoding/decoding, saving, and adjusting user settings
- Tooling
  - It begins
  - Record/replay API tool to capture requests and responses, useful for offline development
  - All the previews

## TO-DO List

### Media Picker

- [ ] Unwatched media gets a marker.

### Detail Media Views

- [x] Episode thumbnails where the thumbnail cannot fill the container should use the loaded thumbnail to blur background, instead of the unreliable blur hash.
- [ ] Optionally blur unwatched TV episode thumbnails.

### Libraries

- [x] Rework library structure to support more library types, like collections and group by actor.
- [ ] Playlists.

### Playback

- [ ] Music Support.
- [ ] Trickplay.
- [ ] Live TV.
