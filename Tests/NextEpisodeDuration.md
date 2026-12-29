# Next episode duration on tvOS

Use a tvOS simulator or Apple TV connected to Jellyfin. Choose a show with a 2,535-second episode followed by a 3,900-second episode. Use a long episode title for at least one of them.

1. Open the show with both episodes unwatched. Check that loading shows no duration. Once loaded, expect `42:15` beside the first episode’s play button. Move focus away and back with the remote. The title should remain readable and the duration should never take focus.
2. Play the episode to `10:00` and return to the show. Check that `42:15` still appears beside the menu and that Resume shows `10:00`. Verify that Resume continues there and Restart begins at zero.
3. Finish the first episode. When the play control changes to the second title, check that the duration changes to `1:05:00`.
4. Open an episode with two versions of different lengths. Check both before and after partially watching one version. Expect only the first version’s full duration beside the menu. Select each version and verify that the chosen version plays.
5. Open a show whose next episode has no source or a missing or zero runtime. Check that the play row has no duration or placeholder.
