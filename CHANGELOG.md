## 1.2.0

- **Change**: On phones in landscape the thumbnail strip is now hidden, so the photo and its caption get the limited height. The top bar, caption, and video/audio seekbar stay; tapping still hides everything. Portrait and tablets are unchanged. Pass `showThumbnailsInLandscape: true` to `KGallery` or `KGallery.show(...)` to keep the strip.
- **Fix**: In landscape the caption, top bar buttons, and seekbar no longer sit behind the iPhone Dynamic Island or notch, or an Android camera cutout. They now respect the left and right safe areas.
- **Fix**: In landscape the fullscreen button (and the YouTube CC button) now sits at the end of the seekbar row, after the duration. Previously it was hidden and untappable under the thumbnail strip. Portrait keeps it over the video.
- **Requirements**: The declared minimum is now Flutter 3.35 / Dart 3.9. Dependencies already required this, so no working setup is affected; the package previously claimed Flutter 3.10.
- **Docs**: README covers landscape behavior, corrects the platform minimums (Android `minSdk` 24; iOS 13.0, or 15.0 with Xcode 27), says where the Android internet permission goes, and adds the setting apps on Android Gradle Plugin 9 need.
- **Example**: Builds with Xcode 27 and Flutter 3.50.3. Release builds on Android now load remote media; the internet permission was missing.

## 1.1.6

- **Fix**: YouTube videos no longer start with captions on. Captions are now off by default and stay off even when the uploader set a default caption track or the WebView remembered an earlier caption choice. Previously the player only asked YouTube not to *force* captions, so they still appeared for those videos and there was no way to turn them off.
- **New**: An opt-in **CC button** on YouTube items (`showYoutubeCaptionToggle: true`), next to the fullscreen button and in the fullscreen controls, lets the viewer turn captions on or off. Filled icon while on, outlined while off; labelled "Captions on" / "Captions off" for screen readers. It auto-hides with the other controls. The choice lasts for the gallery session: it carries over fullscreen and swiping to other YouTube items, and the next gallery starts from the default again.
- **New**: `youtubeCaptionsEnabled` (default `false`), `youtubeCaptionLanguage` (default `'en'`), and `showYoutubeCaptionToggle` (default `false`) on `KGallery` and `KGallery.show(...)`. Existing callers get captions off and no CC button without code changes; pass `true` to either to opt in. When the video has no track in the preferred language, YouTube's default track is shown instead.
- **Note**: When enabled, the CC button shows for every YouTube video. YouTube's player API doesn't list auto-generated caption tracks, so it can't tell a video with no captions from one that has only auto-generated captions, and hiding the button would remove it from the latter.
- **Example**: Adds a captioned YouTube item (Koalas 101, Nat Geo Wild) and an app bar menu to choose whether captions start on and whether the CC button is shown. The demo turns the CC button on by default to show it off.
- **Example**: Replaces the demo photos, which no longer loaded because loremflickr.com returns server errors, with 93 fixed nature photos from Picsum (picsum.photos). The video thumbnails, which also failed, now use Picsum nature photos, and the YouTube items show their YouTube thumbnails in the grid. The bee video is no longer mislabelled "Big Buck Bunny".

## 1.1.5

- **Fix**: Keep the screen on while a video or YouTube item is playing; release it on pause, end, swipe away and close. Adds `keepScreenOnWhilePlaying` (default `true`). Previously a playing YouTube item let the screen sleep after the normal auto-lock timeout, which also stopped playback. Applies inline and in fullscreen, on Android and iOS. Images and audio never keep the screen on, and a wakelock the host app already holds is never turned off.
- **Deps**: Adds `wakelock_plus: ^1.2.0` as a direct dependency. It was already a transitive dependency through `media_kit_video`, so no new platform setup is needed and the platform minimums don't change.
- **Docs**: README documents `keepScreenOnWhilePlaying` (features list, parameter table, and a "Keeping the screen on during playback" section) and bumps the install snippet to `^1.1.5`. Also corrects the stated platform minimums to Android `minSdkVersion` 19 and iOS 12.0, which the YouTube WebView (`flutter_inappwebview`) already required; the README previously said Android 16.

## 1.1.4

- **Breaking**: Removed `noInternetMessage` (from `KGallery`, `KGallery.show(...)`, and `GalleryTheme`). It only drove the old no-connectivity SnackBar, which the in-viewer offline placeholder (added in 1.1.3) replaces. Use `offlineBuilder` for a custom offline UI instead.
- **New**: `GalleryTheme.textPanelGradientStartColor` / `GalleryTheme.textPanelGradientEndColor` — the two colors of the title/description panel's background gradient (start = behind the text, end = fading out over the media). Default to `thumbnailStripColor` → `Colors.transparent`, i.e. the previous look.
- **New**: `GalleryTheme.thumbnailStripColor` — colors the bottom thumbnail strip independently of the top bar. Defaults to black at 65% opacity.
- **Fix**: The thumbnail strip and top bar now honor the theme color instead of a hardcoded semi-transparent black with a backdrop blur. With a light or custom color the strip previously stayed dark; it now renders the configured color exactly, fixing the light-mode background.
- **Docs**: README refreshed for bidirectional swipe-to-dismiss and the offline placeholder, and bumped the install snippet to `^1.1.4`.

## 1.1.3

- **New**: In-viewer **offline / load-failure placeholder**. When a remote item (image, video, audio, or YouTube) can't load because the device is offline, the viewer now shows a built-in placeholder (`GalleryOfflineView`) — an icon, title, and subtitle that adapt to the gallery background (dark or light) — instead of a blank or broken frame. The item reloads automatically when the user slides back to it after connectivity returns (no retry button).
- **New**: `offlineBuilder` parameter on `KGallery` / `KGallery.show(...)` to render your own offline placeholder instead of the default.
- **New**: `ConnectivityService` — a shared singleton wrapping `connectivity_plus` with `isConnected()` and an `onConnectivityChanged` stream — is now exported from `package:k_gallery`, along with `GalleryOfflineView` and the `GalleryOfflineBuilder` typedef.
- **Refactor**: Media items (video, audio, YouTube) now track offline state through the BLoC (new `GallerySetItemOffline` event + `offlineItems` state) instead of local `setState`, so the placeholder stays in sync across rebuilds and clears automatically on a successful load.

## 1.1.2

- **New**: Drag-to-dismiss now works in **both directions** — swipe up *or* down to close the gallery. The upward threshold is intentionally smaller (90px vs the 150px downward threshold) for an easy one-handed upward flick, and the image flies off the matching edge (top or bottom) before the route pops. Applies to both zoomed and unzoomed images.
- **Fix (iPadOS)**: YouTube videos no longer keep playing audio in the background after the gallery is dismissed. On iPadOS the `WKWebView` kept its audio session alive after the platform view was disposed; the gallery now pauses and mutes the active YouTube player while the WebView is still mounted (deferring the route pop briefly), and also pauses on other teardown paths (e.g. swiping to another item).

## 1.1.1

- **Fix**: Video and YouTube items no longer flash a **black screen while loading**. Swiping to a video previously revealed the raw (black) video texture / YouTube WebView until the first frame rendered. A loading spinner (`GalleryMediaLoader`) now covers the media until it is actually ready — the video controller paints its first frame (`VideoController.rect` becomes non-null) or the YouTube player reports `isReady`.
- **Improve**: YouTube **fullscreen** controls now match the inline media controls — the play/pause button and seekbar auto-hide after 3s of playback and toggle on tap, and the buffering spinner shows whenever the player is buffering.
- **Example**: Added a second YouTube item to the demo gallery to exercise the fullscreen auto-hide controls.

## 1.1.0

- **New**: `KGallery.show(context, contentList: ..., initialIndex: ...)` — opens the gallery on a **non-opaque route** so the screen behind stays visible through the background fade during swipe-to-dismiss. Returns the last-viewed index. This is now the recommended way to present the gallery; pushing `KGallery` on a normal opaque route (e.g. `MaterialPageRoute`) makes the swipe-down fade reveal only black. Mirrors the `showDialog`/`showModalBottomSheet` convention. The `KGallery` widget constructor is unchanged.
- **New**: `cacheManager` and `memCacheWidth` parameters on `KGallery` / `KGallery.show(...)`, forwarded to the underlying `CachedNetworkImage`. Pass your own `BaseCacheManager` (e.g. `CacheManager(Config(...))`) to share a disk cache with the rest of your app or control its policy, and `memCacheWidth` to cap the in-memory bitmap width of full-screen images. `BaseCacheManager`, `CacheManager`, `Config`, and `DefaultCacheManager` are now re-exported from `package:k_gallery`.
- **New**: Inline **base64 image** support — pass a data URI (`data:image/png;base64,...`) in the existing `url` or `thumbnailUrl` fields and it renders everywhere an image appears (full-screen viewer, thumbnail strip, audio/video posters). No network request is made; no `GalleryItem` change is required. Detection is automatic on the `;base64,` marker, and decoded bytes are kept in a bounded LRU cache so repeated rebuilds (zoom, thumbnail scroll) neither re-decode nor miss Flutter's image cache.
- **Improve**: Max pinch-zoom raised from 3.0× to 8.0×.
- **Fix**: Drag-to-dismiss no longer fires while an image is zoomed in — single-finger drags pan the zoomed image instead, and only fall through to vertical dismiss / horizontal page navigation at 1.0× scale.
- **Fix**: Eliminated a sudden transform jump mid-pinch. Toggling `InteractiveViewer.panEnabled` during a live gesture rebuilt its gesture recognisers and reset pointer tracking; the flip is now deferred to the end of the gesture.
- **Fix**: Double-tap zoom now centers on the tapped point instead of the image center.
- **Polish**: Swipe-to-dismiss now uses an Apple Photos–style fly-away animation (the image flies off-screen before the route pops) with a spring snap-back when released below the threshold.

## 1.0.3

- **Change**: Migrated image rendering from `extended_image` to `cached_network_image`. Full-size images and thumbnails now share a disk-backed cache, which dramatically reduces repeat-network fetches when the same item is revisited and shrinks the dependency footprint.
- **Perf**: New `DeferredInit` widget delays expensive media initialization (`media_kit` `Player` setup, YouTube WebView, audio playback) by 150 ms inside the `PageView`. Pages scrolled past quickly never instantiate a player, eliminating wasted network calls and AVAudioSession churn during fast swipes.
- **Refactor**: Image viewing was split into focused widgets — `GalleryImageItem`, `ZoomableImage`, `DismissibleDragArea`, and `ZoomAwarePageView`. Zoom is now backed by Flutter's `InteractiveViewer` (with a `ValueNotifier<double>` exposing the current scale), and the parent `PageView` automatically disables horizontal swipe while zoomed.
- **Improve**: Vertical drag-to-dismiss is now a dedicated `DismissibleDragArea` recognizer that reports normalized drag progress (0.0–1.0) so the backdrop can fade in sync with the gesture, with a velocity-based dismiss in addition to the existing distance threshold.
- **Deps**: Removed `extended_image`. Added `cached_network_image: ^3.4.1`.

## 1.0.2

- **New**: `GalleryItemType.youtube` — play any YouTube URL (`youtu.be/...`, `youtube.com/watch?v=...`, `/shorts/...`, `/embed/...`) directly in the gallery with the same play/pause button, buffering indicator, and themed seekbar as regular video items.
- **New**: YouTube fullscreen — tap the `⤢` button to open a landscape fullscreen route with a position/duration timer (`00:42 / 10:23`), seekbar (colors from `GalleryTheme`), and exit button — matching the media_kit video fullscreen layout.
- **New**: Seekbar shown above the thumbnail strip for video, audio, and YouTube items while controls are visible.
- **Fix (iOS)**: Video playback stopped ~1 s after swiping past an adjacent audio item. Each item now lazily creates and disposes its `media_kit` `Player` — only one `Player` is alive at a time, eliminating AVAudioSession conflicts.
- **Fix**: YouTube fullscreen playback — video now auto-plays correctly when entering and exiting fullscreen. Root cause: a stale `isReady` flag on the shared `YoutubePlayerController` caused the seek-to-resume command to fire before the new WebView's IFrame API was ready; fixed by resetting `isReady` before each WebView swap.
- **Perf**: Narrowed `BlocBuilder.buildWhen` on the page view so it rebuilds only when the items list changes — previously, every UI tap, swipe gesture, or text-panel drag triggered a full page-view rebuild.
- **Perf**: YouTube play/pause controls now update via a scoped `AnimatedBuilder` instead of full-widget `setState` on every controller tick.
- **Deps**: `flutter_bloc` → ^9.1.1, `freezed_annotation` → ^3.1.0, `extended_image` → ^10.0.1, `json_annotation` → ^4.11.0.

## 1.0.1

- Documentation: Updated README with demo video and screenshots for better project visibility.
- Fix: Use absolute URLs for documentation assets to ensure cross-platform compatibility.

## 1.0.0

### Features
- Full-screen image viewing with pinch-to-zoom and double-tap zoom
- Video playback with seekbar controls (powered by MediaKit)
- Audio playback with album art display
- Animated thumbnail strip with haptic feedback
- Swipe-to-dismiss with dynamic background fade
- Draggable text panel for title/description overlays
- Adaptive layout for phones and tablets
- Connectivity-aware media playback with user feedback
- Customizable progress/placeholder widgets
- Action menu builder for custom toolbar actions
- Hero animation support for smooth transitions
- Configurable zoom, haptics, and swipe-to-dismiss
