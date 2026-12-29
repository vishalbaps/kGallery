import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shimmer/shimmer.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import 'bloc/gallery_bloc.dart';
import 'models/gallery_item.dart';
import 'models/gallery_theme.dart';
import 'utils/gallery_wakelock.dart';
import 'widgets/gallery/gallery_offline_view.dart';
import 'widgets/gallery_image_viewer.dart';
import 'widgets/gallery_thumbnail_strip.dart';

/// A full-screen, Telegram-style media gallery viewer.
///
/// Supports images, videos, and audio with a thumbnail strip,
/// pinch-to-zoom, swipe-to-dismiss, and customizable controls.
///
/// ```dart
/// KGallery(
///   contentList: items,
///   initialIndex: 0,
///   onClose: (index) => Navigator.of(context).pop(index),
/// )
/// ```
class KGallery extends StatefulWidget {
  /// The list of media items to display in the gallery.
  final List<GalleryItem> contentList;

  /// The index of the initially displayed item.
  final int initialIndex;

  /// Custom widget shown while media items are loading.
  /// Defaults to a white [CircularProgressIndicator].
  final Widget? progressWidget;

  /// Custom widget shown while thumbnail images are loading.
  /// Defaults to a shimmer effect.
  final Widget? thumbProgressWidget;

  /// Whether pinch-to-zoom and double-tap zoom are enabled for images.
  /// Defaults to `true`.
  final bool enableZoom;

  /// Whether swiping down dismisses the gallery.
  /// Defaults to `true`.
  final bool enableSwipeToDismiss;

  /// Whether haptic feedback is triggered on thumbnail interactions.
  /// Defaults to `true`.
  final bool enableHapticFeedback;

  /// Custom leading widget for the top bar (e.g., a back button icon).
  /// Defaults to a white [Icons.arrow_back].
  final Widget? leading;

  /// Custom title displayed in the top bar.
  /// Defaults to `"currentIndex / totalCount"` format.
  final String? title;

  /// Builds a custom placeholder shown inside the viewer when a remote item
  /// (image, video, audio, or YouTube) cannot be loaded — e.g. when offline.
  ///
  /// When `null`, kGallery shows its own default placeholder
  /// ([GalleryOfflineView]) with an icon, title, and subtitle that adapts to
  /// the gallery background (dark or light). Provide this to render your own
  /// UI instead. No retry action is shown; the item reloads automatically when
  /// the user slides back to it.
  final GalleryOfflineBuilder? offlineBuilder;

  /// Called when the currently displayed item changes.
  final void Function(int index)? onIndexChanged;

  /// Called when the gallery is closed (back button or swipe-to-dismiss).
  /// Receives the index of the last displayed item.
  ///
  /// If not provided, falls back to [Navigator.maybePop].
  final void Function(int currentIndex)? onClose;

  /// Custom theme for styling the gallery.
  /// Defaults to [GalleryTheme.dark].
  final GalleryTheme? theme;

  /// Builder for custom action widgets in the top bar.
  /// Receives the current context, index, and full items list.
  final Widget Function(
      BuildContext,
      int currentIndex,
      List<GalleryItem> items,
      )? actionMenuBuilder;

  /// Cache manager used for network images (full-screen viewer, thumbnail
  /// strip, and audio artwork).
  ///
  /// Lets the host app share its own [BaseCacheManager] — e.g. a
  /// [CacheManager] with a custom [Config] (cache key, `stalePeriod`,
  /// `maxNrOfCacheObjects`) or authenticated headers. Defaults to
  /// `cached_network_image`'s shared `DefaultCacheManager` when `null`.
  final BaseCacheManager? cacheManager;

  /// Caps the width (in pixels) of the bitmap kept in memory for full-screen
  /// network images, forwarded to `CachedNetworkImage.memCacheWidth`.
  ///
  /// Useful for very large images: decode them down to roughly the display
  /// resolution to reduce memory pressure. Does not affect thumbnails, which
  /// always use a small fixed decode size.
  final int? memCacheWidth;

  /// Whether the device screen stays on (no dimming or auto-lock) while a
  /// video or YouTube item is playing. Defaults to `true`.
  ///
  /// The screen returns to its normal auto-lock timeout as soon as playback
  /// pauses, ends, fails, the item is swiped away, or the gallery closes.
  /// Images and audio never keep the screen on. A screen wakelock the host app
  /// already holds is left untouched. Set to `false` to always use the
  /// device's normal auto-lock, even while a video plays.
  final bool keepScreenOnWhilePlaying;

  /// Whether YouTube items start with captions shown. Defaults to `false`.
  ///
  /// The caption state is enforced through the YouTube player API, so
  /// captions stay off even for videos whose uploader set a default caption
  /// track. When the viewer toggles captions with the CC button (see
  /// [showYoutubeCaptionToggle]), the new state carries over fullscreen and
  /// every other YouTube item until the gallery closes; each new gallery
  /// starts from this value again.
  final bool youtubeCaptionsEnabled;

  /// Preferred caption language for YouTube items when captions are on, as an
  /// ISO 639-1 code such as `en` or `es` (a regional code such as `pt-BR`
  /// also works). Defaults to `en`.
  ///
  /// When a video has no track in this language, YouTube's own choice of
  /// track is shown instead.
  final String youtubeCaptionLanguage;

  /// Whether YouTube items show a CC button, inline and in fullscreen, that
  /// lets the viewer turn captions on or off. Defaults to `false`.
  ///
  /// While `false`, captions always follow [youtubeCaptionsEnabled]. When
  /// shown, the button appears for every YouTube video: the player can't tell
  /// a video without captions apart from one with only auto-generated ones.
  final bool showYoutubeCaptionToggle;

  /// Whether the thumbnail strip is shown on phones in landscape. Defaults to
  /// `false`, which leaves the limited height to the photo and its caption.
  ///
  /// Only the thumbnails are hidden: the top bar, caption, and video/audio
  /// seekbar stay. Portrait and tablets always show the strip.
  final bool showThumbnailsInLandscape;

  /// Creates a [KGallery] widget.
  ///
  /// [contentList] must not be empty.
  /// [initialIndex] must be a valid index within [contentList].
  const KGallery({
    super.key,
    required this.contentList,
    required this.initialIndex,
    this.progressWidget,
    this.thumbProgressWidget,
    this.enableZoom = true,
    this.enableSwipeToDismiss = true,
    this.enableHapticFeedback = true,
    this.leading,
    this.title,
    this.offlineBuilder,
    this.onIndexChanged,
    this.onClose,
    this.theme,
    this.actionMenuBuilder,
    this.cacheManager,
    this.memCacheWidth,
    this.keepScreenOnWhilePlaying = true,
    this.youtubeCaptionsEnabled = false,
    this.youtubeCaptionLanguage = 'en',
    this.showYoutubeCaptionToggle = false,
    this.showThumbnailsInLandscape = false,
  })
      : assert(contentList.length > 0, 'contentList must not be empty'),
        assert(
        initialIndex >= 0 && initialIndex < contentList.length,
        'initialIndex must be within contentList bounds',
        );

  /// Initializes MediaKit for video/audio playback.
  ///
  /// Call this in your `main()` before `runApp()` if your gallery
  /// will display video or audio content:
  /// ```dart
  /// void main() {
  ///   WidgetsFlutterBinding.ensureInitialized();
  ///   KGallery.ensureInitialized();
  ///   runApp(MyApp());
  /// }
  /// ```
  static void ensureInitialized() {
    MediaKit.ensureInitialized();
  }

  /// Opens the gallery on a **non-opaque** route so the screen behind it stays
  /// painted and becomes visible as the background fades during
  /// swipe-to-dismiss.
  ///
  /// This is the recommended way to present [KGallery]: a regular opaque route
  /// (e.g. [MaterialPageRoute]) stops Flutter from painting the screen below,
  /// so the swipe-down fade would reveal only black. Mirrors the
  /// [showDialog]/[showModalBottomSheet] convention.
  ///
  /// Returns a [Future] that completes with the last-displayed index when the
  /// gallery is dismissed (via swipe-down or the close button), or `null` if it
  /// is popped without a result (e.g. raw system back).
  ///
  /// ```dart
  /// final lastIndex = await KGallery.show(
  ///   context,
  ///   contentList: items,
  ///   initialIndex: tappedIndex,
  /// );
  /// ```
  static Future<int?> show(BuildContext context, {
    required List<GalleryItem> contentList,
    required int initialIndex,
    Widget? progressWidget,
    Widget? thumbProgressWidget,
    bool enableZoom = true,
    bool enableSwipeToDismiss = true,
    bool enableHapticFeedback = true,
    Widget? leading,
    String? title,
    GalleryOfflineBuilder? offlineBuilder,
    void Function(int index)? onIndexChanged,
    void Function(int currentIndex)? onClose,
    GalleryTheme? theme,
    Widget Function(
        BuildContext,
        int currentIndex,
        List<GalleryItem> items,
        )? actionMenuBuilder,
    BaseCacheManager? cacheManager,
    int? memCacheWidth,
    bool keepScreenOnWhilePlaying = true,
    bool youtubeCaptionsEnabled = false,
    String youtubeCaptionLanguage = 'en',
    bool showYoutubeCaptionToggle = false,
    bool showThumbnailsInLandscape = false,
    Duration transitionDuration = const Duration(milliseconds: 250),
  }) {
    return Navigator.of(context).push<int>(
      PageRouteBuilder<int>(
        opaque: false,
        // keep the screen behind painted (see-through dismiss)
        barrierColor: Colors.transparent,
        // no scrim over the screen behind
        transitionDuration: transitionDuration,
        reverseTransitionDuration: transitionDuration,
        pageBuilder: (context, animation, secondaryAnimation) =>
            FadeTransition(
              opacity: animation,
              child: KGallery(
                contentList: contentList,
                initialIndex: initialIndex,
                progressWidget: progressWidget,
                thumbProgressWidget: thumbProgressWidget,
                enableZoom: enableZoom,
                enableSwipeToDismiss: enableSwipeToDismiss,
                enableHapticFeedback: enableHapticFeedback,
                leading: leading,
                title: title,
                offlineBuilder: offlineBuilder,
                onIndexChanged: onIndexChanged,
                onClose: onClose,
                theme: theme,
                actionMenuBuilder: actionMenuBuilder,
                cacheManager: cacheManager,
                memCacheWidth: memCacheWidth,
                keepScreenOnWhilePlaying: keepScreenOnWhilePlaying,
                youtubeCaptionsEnabled: youtubeCaptionsEnabled,
                youtubeCaptionLanguage: youtubeCaptionLanguage,
                showYoutubeCaptionToggle: showYoutubeCaptionToggle,
                showThumbnailsInLandscape: showThumbnailsInLandscape,
              ),
            ),
      ),
    );
  }

  @override
  State<KGallery> createState() => _KGalleryState();
}

class _KGalleryState extends State<KGallery> with TickerProviderStateMixin {
  late PageController _pageController;
  late GalleryBloc _galleryBloc;
  final GlobalKey _textContentKey = GlobalKey();
  final ValueNotifier<Player?> activePlayerNotifier = ValueNotifier(null);
  final ValueNotifier<YoutubePlayerController?> activeYoutubeNotifier =
  ValueNotifier(null);

  /// Buttons the active video or YouTube item shows in the seekbar row while
  /// in landscape (fullscreen, captions).
  final ValueNotifier<WidgetBuilder?> _seekbarActionsNotifier =
      ValueNotifier(null);

  /// Caption state for every YouTube item in this gallery session, toggled by
  /// the CC button. Starts from [KGallery.youtubeCaptionsEnabled].
  late final ValueNotifier<bool> _youtubeCaptions =
      ValueNotifier(widget.youtubeCaptionsEnabled);

  late final Widget _effectiveProgressWidget;
  late final Widget _effectiveThumbProgressWidget;
  late final GalleryTheme _effectiveTheme;

  // Animation for smooth text panel height transitions
  AnimationController? _heightAnimController;

  @override
  void initState() {
    super.initState();
    try {
      KGallery.ensureInitialized();
    } catch (e) {
      debugPrint(
          'KGallery: MediaKit initialization failed or already initialized: $e');
    }

    _effectiveProgressWidget = widget.progressWidget ??
        const Center(child: CircularProgressIndicator(color: Colors.white));

    _effectiveTheme = widget.theme ?? GalleryTheme.dark();

    _effectiveThumbProgressWidget = widget.thumbProgressWidget ??
        Shimmer.fromColors(
          baseColor: Colors.grey[800]!,
          highlightColor: Colors.grey[600]!,
          child: Container(color: Colors.white),
        );

    _pageController = PageController(initialPage: widget.initialIndex);
    _galleryBloc = GalleryBloc(
      initialItems: widget.contentList,
      initialIndex: widget.initialIndex,
    );
  }

  @override
  void didUpdateWidget(KGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.youtubeCaptionsEnabled != widget.youtubeCaptionsEnabled) {
      _youtubeCaptions.value = widget.youtubeCaptionsEnabled;
    }
  }

  @override
  void dispose() {
    // Media items release the wakelock as they are disposed; this covers any
    // missed release for every way of closing the gallery (back button,
    // swipe-to-dismiss, programmatic pop).
    GalleryWakelock.releaseAll();
    _heightAnimController?.dispose();
    _pageController.dispose();
    _galleryBloc.close();
    _youtubeCaptions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isTablet = MediaQuery
            .of(context)
            .size
            .shortestSide >= 600;
        final bool showThumbnails = isTablet ||
            widget.showThumbnailsInLandscape ||
            MediaQuery.of(context).orientation == Orientation.portrait;
        final double thumbnailStripHeight =
            showThumbnails ? (isTablet ? 110 : 90) : 0;
        final double topBarHeight = isTablet ? 80 : 56;
        // In landscape the Dynamic Island, notch or camera cutout sits on a
        // side edge, so text and buttons must clear the side safe areas.
        final EdgeInsets safeArea = MediaQuery.of(context).padding;
        final double sideMargin = isTablet ? 32 : 16;
        final EdgeInsets horizontalPadding = EdgeInsets.only(
          left: safeArea.left + sideMargin,
          right: safeArea.right + sideMargin,
        );

        return ValueListenableBuilder<YoutubePlayerController?>(
          valueListenable: activeYoutubeNotifier,
          builder: (context, activeYoutube, _) {
            return PopScope(
              // While a YouTube WebView is live, block the pop so its audio can
              // be silenced BEFORE the route (and the WebView with it) is torn
              // down. On iPadOS the WKWebView keeps its audio session playing
              // after the platform view is disposed, so a bare dispose leaves
              // the video playing in the background; pausing while the WebView
              // is still mounted stops it reliably. iPhone stops on teardown, so
              // this path is effectively a no-op there.
              canPop: activeYoutube == null,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) {
                  widget.onClose?.call(_galleryBloc.state.currentIndex);
                } else {
                  _dismissAfterSilencingYoutube(activeYoutube);
                }
              },
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle.light,
                child: BlocProvider.value(
                  value: _galleryBloc,
                  child: BlocListener<GalleryBloc, GalleryState>(
                    listenWhen: (previous, current) =>
                    previous.currentIndex != current.currentIndex,
                    listener: (context, state) {
                      widget.onIndexChanged?.call(state.currentIndex);
                    },
                    child: Scaffold(
                      backgroundColor: Colors.transparent,
                      body: Stack(
                        fit: StackFit.expand,
                        children: [
                          GalleryImageViewer(
                            pageController: _pageController,
                            progressWidget: _effectiveProgressWidget,
                            enableZoom: widget.enableZoom,
                            enableSwipeToDismiss: widget.enableSwipeToDismiss,
                            activePlayerNotifier: activePlayerNotifier,
                            activeYoutubeNotifier: activeYoutubeNotifier,
                            seekbarActionsNotifier: _seekbarActionsNotifier,
                            onClose: widget.onClose,
                            offlineBuilder: widget.offlineBuilder,
                            theme: _effectiveTheme,
                            cacheManager: widget.cacheManager,
                            memCacheWidth: widget.memCacheWidth,
                            keepScreenOnWhilePlaying:
                                widget.keepScreenOnWhilePlaying,
                            youtubeCaptionsNotifier: _youtubeCaptions,
                            youtubeCaptionLanguage:
                                widget.youtubeCaptionLanguage,
                            showYoutubeCaptionToggle:
                                widget.showYoutubeCaptionToggle,
                          ),

                          _GalleryTopBar(
                            topBarHeight: topBarHeight,
                            horizontalPadding: horizontalPadding,
                            leading: widget.leading,
                            title: widget.title,
                            actionMenuBuilder: widget.actionMenuBuilder,
                            onClose: widget.onClose,
                            theme: _effectiveTheme,
                          ),

                          _GalleryOverlayLayer(
                            constraints: constraints,
                            pageController: _pageController,
                            thumbnailStripHeight: thumbnailStripHeight,
                            topBarHeight: topBarHeight,
                            horizontalPadding: horizontalPadding,
                            textContentKey: _textContentKey,
                            activePlayerNotifier: activePlayerNotifier,
                            activeYoutubeNotifier: activeYoutubeNotifier,
                            theme: _effectiveTheme,
                            animateHeightTo: _animateHeightTo,
                          ),

                          // Adaptive Thumbnail Strip (Persistent on bottom)
                          GalleryThumbnailStrip(
                            showThumbnails: showThumbnails,
                            enableHapticFeedback: widget.enableHapticFeedback,
                            pageController: _pageController,
                            thumbProgressWidget: _effectiveThumbProgressWidget,
                            activePlayerNotifier: activePlayerNotifier,
                            activeYoutubeNotifier: activeYoutubeNotifier,
                            seekbarActionsNotifier: _seekbarActionsNotifier,
                            theme: _effectiveTheme,
                            cacheManager: widget.cacheManager,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Pauses and mutes the active YouTube controller, then pops the route.
  ///
  /// The pop is deferred a beat so the pause/mute JavaScript runs in the
  /// WebView while it is still mounted. Without this, iPadOS keeps the
  /// underlying WKWebView's audio session playing after the route (and the
  /// WebView) is torn down, so the video keeps playing in the background.
  Future<void> _dismissAfterSilencingYoutube(YoutubePlayerController? youtubeController,) async {
    youtubeController?.pause();
    youtubeController?.mute();
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    Navigator.of(context).pop(_galleryBloc.state.currentIndex);
  }

  void _animateHeightTo(double start, double target) {
    _heightAnimController?.dispose();
    _heightAnimController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    final animation = Tween<double>(begin: start, end: target).animate(
      CurvedAnimation(
        parent: _heightAnimController!,
        curve: Curves.easeOutQuad,
      ),
    );

    animation.addListener(() {
      if (mounted) {
        _galleryBloc.add(GalleryTextPanelHeightChanged(animation.value));
      }
    });

    _heightAnimController!.forward();
  }
}

class _GalleryTopBar extends StatelessWidget {
  final double topBarHeight;
  final EdgeInsets horizontalPadding;
  final Widget? leading;
  final String? title;
  final Widget Function(BuildContext, int, List<GalleryItem>)?
  actionMenuBuilder;
  final void Function(int)? onClose;
  final GalleryTheme theme;

  const _GalleryTopBar({
    required this.topBarHeight,
    required this.horizontalPadding,
    this.leading,
    this.title,
    this.actionMenuBuilder,
    this.onClose,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final bool isTablet = MediaQuery
        .of(context)
        .size
        .shortestSide >= 600;

    return BlocBuilder<GalleryBloc, GalleryState>(
      builder: (context, state) {
        final Widget leadingWidget = IconButton(
          icon: leading ?? const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            Navigator.of(context).maybePop(state.currentIndex);
          },
        );

        final Widget titleWidget = Text(
          title ?? '${state.currentIndex + 1} / ${state.items.length}',
          textAlign: TextAlign.center,
          style: theme.counterTextStyle ??
              TextStyle(
                color: Colors.white,
                fontSize: isTablet ? 20 : 16,
                fontWeight: FontWeight.w600,
              ),
        );

        final Widget? customActions = actionMenuBuilder?.call(
          context,
          state.currentIndex,
          state.items,
        );

        return AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          top:
          (state.isUIVisible && !state.isSliding) ? 0 : -topBarHeight - 100,
          left: 0,
          right: 0,
          child: ClipRect(
            child: Container(
              height: topBarHeight + MediaQuery
                    .of(context)
                    .padding
                    .top,
              padding: horizontalPadding.copyWith(
                top: MediaQuery
                      .of(context)
                      .padding
                      .top,
              ),
              decoration: BoxDecoration(color: theme.appBarColor),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  leadingWidget,
                  Expanded(child: Center(child: titleWidget)),
                  if (customActions != null)
                    customActions
                  else
                    SizedBox(width: isTablet ? 64 : 48),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GalleryOverlayLayer extends StatelessWidget {
  final BoxConstraints constraints;
  final PageController pageController;
  final double thumbnailStripHeight;
  final double topBarHeight;
  final EdgeInsets horizontalPadding;
  final GlobalKey textContentKey;
  final ValueNotifier<Player?> activePlayerNotifier;
  final ValueNotifier<YoutubePlayerController?> activeYoutubeNotifier;
  final GalleryTheme theme;
  final void Function(double, double) animateHeightTo;

  const _GalleryOverlayLayer({
    required this.constraints,
    required this.pageController,
    required this.thumbnailStripHeight,
    required this.topBarHeight,
    required this.horizontalPadding,
    required this.textContentKey,
    required this.activePlayerNotifier,
    required this.activeYoutubeNotifier,
    required this.theme,
    required this.animateHeightTo,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<GalleryBloc, GalleryState>(
      builder: (context, state) {
        final currentItem =
        state.items.isNotEmpty ? state.items[state.currentIndex] : null;
        if (currentItem == null) return const SizedBox.shrink();

        final bool hasSeekbar = currentItem.type == GalleryItemType.video ||
            currentItem.type == GalleryItemType.audio ||
            currentItem.type == GalleryItemType.youtube;
        final bool hasText =
            currentItem.title != null || currentItem.description != null;

        if (!hasText) return const SizedBox.shrink();

        const double seekbarHeight = 40.0;

        return ValueListenableBuilder<Player?>(
          valueListenable: activePlayerNotifier,
          builder: (context, player, _) {
            return ValueListenableBuilder<YoutubePlayerController?>(
              valueListenable: activeYoutubeNotifier,
              builder: (context, ytController, _) {
                final bool showSeekbar =
                    hasSeekbar && (player != null || ytController != null);
                return _buildTextOverlay(
                  context,
                  state,
                  currentItem,
                  showSeekbar,
                  seekbarHeight,
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildTextOverlay(BuildContext context,
      GalleryState state,
      GalleryItem currentItem,
      bool showSeekbar,
      double seekbarHeight,) {
    final double textBottomOffset = (state.isUIVisible && !state.isSliding)
        ? MediaQuery
        .of(context)
        .padding
        .bottom +
        thumbnailStripHeight +
        (showSeekbar ? seekbarHeight : 0.0)
        : -500;

    return Stack(
      children: [
        AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          bottom: textBottomOffset,
          left: 0,
          right: 0,
          child: _GalleryTextPanel(
            item: currentItem,
            textPanelHeight: state.textPanelHeight,
            horizontalPadding: horizontalPadding,
            constraints: constraints,
            topBarHeight: topBarHeight,
            thumbnailStripHeight: thumbnailStripHeight,
            textContentKey: textContentKey,
            theme: theme,
            animateHeightTo: animateHeightTo,
          ),
        ),
      ],
    );
  }
}

class _GalleryTextPanel extends StatelessWidget {
  final GalleryItem item;
  final double textPanelHeight;
  final EdgeInsets horizontalPadding;
  final BoxConstraints constraints;
  final double topBarHeight;
  final double thumbnailStripHeight;
  final GlobalKey textContentKey;
  final GalleryTheme theme;
  final void Function(double, double) animateHeightTo;

  const _GalleryTextPanel({
    required this.item,
    required this.textPanelHeight,
    required this.horizontalPadding,
    required this.constraints,
    required this.topBarHeight,
    required this.thumbnailStripHeight,
    required this.textContentKey,
    required this.theme,
    required this.animateHeightTo,
  });

  @override
  Widget build(BuildContext context) {
    final bool isTablet = MediaQuery
        .of(context)
        .size
        .shortestSide >= 600;

    return GestureDetector(
      onVerticalDragUpdate: (details) {
        double newHeight = textPanelHeight - (details.primaryDelta ?? 0);
        final double maxAvailableHeight = constraints.maxHeight -
            MediaQuery
                .of(context)
                .padding
                .top -
            topBarHeight -
            MediaQuery
                .of(context)
                .padding
                .bottom -
            thumbnailStripHeight;

        double contentHeight = maxAvailableHeight;
        final renderBox =
        textContentKey.currentContext?.findRenderObject() as RenderBox?;
        if (renderBox != null) {
          contentHeight = renderBox.size.height + 10;
        }

        final double clampedMax = contentHeight.clamp(
          GalleryState.minTextPanelHeight,
          maxAvailableHeight,
        );
        newHeight = newHeight.clamp(
          GalleryState.minTextPanelHeight,
          clampedMax,
        );
        context.read<GalleryBloc>().add(
          GalleryTextPanelHeightChanged(newHeight),
        );
      },
      onVerticalDragEnd: (details) {
        final double velocity = details.primaryVelocity ?? 0;
        final double maxAvailableHeight = constraints.maxHeight -
            MediaQuery
                .of(context)
                .padding
                .top -
            topBarHeight -
            MediaQuery
                .of(context)
                .padding
                .bottom -
            thumbnailStripHeight;

        double contentHeight = maxAvailableHeight;
        final renderBox =
        textContentKey.currentContext?.findRenderObject() as RenderBox?;
        if (renderBox != null) {
          contentHeight = renderBox.size.height + 10;
        }
        final double clampedMax = contentHeight.clamp(
          GalleryState.minTextPanelHeight,
          maxAvailableHeight,
        );

        double target;
        if (velocity > 300) {
          target = GalleryState.minTextPanelHeight;
        } else if (velocity < -300) {
          target = clampedMax;
        } else if (textPanelHeight < GalleryState.minTextPanelHeight + 40) {
          target = GalleryState.minTextPanelHeight;
        } else {
          return;
        }
        animateHeightTo(textPanelHeight, target);
      },
      child: Stack(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 50),
            height: textPanelHeight,
            width: double.infinity,
            padding: horizontalPadding,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: theme.textPanelGradientColors,
                stops: const [0.3, 1.0],
              ),
            ),
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: KeyedSubtree(
                key: textContentKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.title != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12.0),
                        child: Text(
                          item.title!,
                          style: theme.titleTextStyle ??
                              TextStyle(
                                color: Colors.white,
                                fontSize: isTablet ? 20 : 16,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    if (item.description != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          item.description!,
                          style: theme.descriptionTextStyle ??
                              TextStyle(
                                color: Colors.white,
                                fontSize: isTablet ? 16 : 14,
                              ),
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),

        ],
      ),
    );
  }
}
