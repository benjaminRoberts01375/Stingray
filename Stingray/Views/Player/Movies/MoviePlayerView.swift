//
//  MoviePlayerView.swift
//  Stingray
//
//  Created by Ben Roberts on 7/4/26.
//

import AVKit
import SwiftUI

/// Hosts the movie player, keeping playback alive across a Picture in Picture handoff.
public struct MoviePlayerView: View {
    @Environment(\.dismiss) private var dismiss

    /// Playback state for this movie
    @State public var vm: MoviePlayerViewModel
    /// App navigation. Stashed on the view model when entering PiP and restored on the way back
    @Binding public var navigation: NavigationPath

    public var body: some View {
        VStack {
            PlayerViewControllerRepresentableView(vm: self.vm) {
                self.vm.navigationPath = self.navigation
                dismiss()
            }
            onRestoreFromPiP: {
                if let restoredPath = self.vm.navigationPath {
                    self.navigation = restoredPath
                }
            }
            onStopFromPiP: { self.vm.stopPlayer() }
                .id( // Force reload the AVPlayerViewControllerRepresentable when the underlying content changes
                    self.vm.mediaSource.id +
                    (self.vm.playerProgress?.subtitleID ?? "") +
                    (self.vm.playerProgress?.videoID ?? "") +
                    (self.vm.playerProgress?.audioID ?? "") +
                    (String(self.vm.transportBarNeedsUpdate))
                )
        }
        .onDisappear { // Only stop the player if PiP is not active
            if AVPlayerCoordinator.activePiPCoordinator == nil {
                Log.info("Stopping player")
                self.vm.stopPlayer()
            }
        }
        .ignoresSafeArea(.all)
    }
}

// MARK: Launcher
/// Since we don't have a nice detail view for launching home videos, this is just a little wrapper around the movie player.
public struct HomeVideoPlayerLauncherView: View {
    @Environment(SettingsModel.self) private var settings

    /// Guards against swapping the path more than once if the view reappears mid-transition
    @State private var hasLaunched = false

    /// App navigation. This view's entry is replaced with the player's view model
    @Binding public var navigation: NavigationPath

    /// Media the home video belongs to
    public let media: any MediaMetadataProtocol
    /// Source to play
    public let mediaSource: any MediaSourceProtocol
    /// Server to stream from
    public let streamingService: PlayerProviding & MediaImageProviding

    public var body: some View {
        LoadingView()
            .onAppear {
                guard !self.hasLaunched
                        else { return }
                self.hasLaunched = true
                let vm = MoviePlayerViewModel(
                    settingsModel: self.settings,
                    streamingService: self.streamingService,
                    media: self.media,
                    mediaSource: self.mediaSource,
                    startTime: nil
                )
                self.navigation.removeLast() // Prevent the user having to do a double back button
                self.navigation.append(vm)
            }
    }
}

/// Wraps `AVPlayerViewController` for the movie player, wiring up the transport bar and the Description, People, and Stats tabs.
/// An existing PiP stream for different content is killed on creation, so only one movie plays at a time.
fileprivate struct PlayerViewControllerRepresentableView: UIViewControllerRepresentable {
    @Environment(ThemeModel.self) private var theme

    /// Playback state for this movie
    public let vm: MoviePlayerViewModel

    // Let's keep SwiftUI to SwiftUI, and UIKit to UIKit
    /// Called when PiP first begins
    public let onStartPiP: () -> Void
    /// Called when a PiP stream is becoming full-screen again
    public let onRestoreFromPiP: () -> Void
    /// Called when PiP ends without being restored
    public let onStopFromPiP: () -> Void

    public func makeCoordinator() -> AVPlayerCoordinator {
        let coordinator = AVPlayerCoordinator(
            id: self.vm.mediaSource.id,
            onStartPiP: self.onStartPiP,
            onRestoreFromPiP: self.onRestoreFromPiP,
            onStopFromPiP: self.onStopFromPiP,
        )

        // Should we kill the current PiP stream because the user is now watching something new?
        if AVPlayerCoordinator.activePiPCoordinator?.id != nil &&
            self.vm.mediaSource.id != AVPlayerCoordinator.activePiPCoordinator?.id {
            Log.info("Killing PiP Coordinator")
            // Stop the previous player to kill PiP
            AVPlayerCoordinator.activePiPCoordinator?.stopPlayer()
            AVPlayerCoordinator.activePiPCoordinator = nil
        }
        return coordinator
    }

    public func makeUIViewController(context: Context) -> AVPlayerViewController {
        Log.info("Loading movie player...")
        let controller = AVPlayerViewController()
        controller.player = self.vm.player
        controller.showsPlaybackControls = true
        controller.transportBarCustomMenuItems = PlayerButtons.AVPlayerTransportBarItems(vm: self.vm)
        controller.appliesPreferredDisplayCriteriaAutomatically = true
        controller.allowsPictureInPicturePlayback = true
        controller.allowedSubtitleOptionLanguages = .init(["nerd"])
        controller.delegate = context.coordinator

        context.coordinator.playerViewController = controller
        context.coordinator.observeFailures(of: self.vm.player)

        var playerTabs: [UIViewController] = []

        if !self.vm.media.description.isEmpty {
            // Series & episode description
            let descTab = UIHostingController(rootView: MoviePlayerDescriptionView(media: self.vm.media).frame(height: 350))
            descTab.title = "Description"
            descTab.preferredContentSize = CGSize(width: 0, height: 350)
            playerTabs.append(descTab)
        }

        if !self.vm.media.people.isEmpty {
            let peopleTab = UIHostingController(
                rootView: PlayerPeopleView(
                    navigation: .constant(NavigationPath()),
                    people: self.vm.media.people,
                    streamingService: self.vm.streamingService
                )
                .environment(self.theme)
                .frame(height: 450)
            )
            peopleTab.title = "People"
            peopleTab.preferredContentSize = CGSize(width: 0, height: 450)
            playerTabs.append(peopleTab)
        }

        let streamingStatsTab = UIHostingController(rootView: PlayerStreamingStatsView(vm: self.vm).frame(height: 350))
        streamingStatsTab.title = "Stats"
        streamingStatsTab.preferredContentSize = CGSize(width: 0, height: 350)
        playerTabs.append(streamingStatsTab)

        controller.customInfoViewControllers = playerTabs
        return controller
    }

    public func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        uiViewController.player = self.vm.player
        uiViewController.transportBarCustomMenuItems = PlayerButtons.AVPlayerTransportBarItems(vm: self.vm)
    }
}
