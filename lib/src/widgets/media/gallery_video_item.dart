import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:media_kit/media_kit.dart' hide PlayerState;
import 'package:media_kit_video/media_kit_video.dart';

import '../../bloc/gallery_bloc.dart';
import '../../models/gallery_item.dart';
import '../../models/gallery_theme.dart';
import '../../utils/connectivity_service.dart';
import '../../utils/gallery_wakelock.dart';
import '../gallery/gallery_offline_view.dart';
import 'gallery_media_internals.dart';

/// Internal widget rendering a single media_kit video item inside the
/// gallery page view. Owns the [Player]/[VideoController] lifecycle and
/// drives playback based on the active gallery index.
class GalleryVideoItem extends StatefulWidget {
  final GalleryItem item;
  final int index;
  final ValueNotifier<Player?> activePlayerNotifier;

  /// Where this item publishes its landscape seekbar buttons while active.
  final ValueNotifier<WidgetBuilder?> seekbarActionsNotifier;
  final GalleryBloc galleryBloc;
  final GalleryOfflineBuilder? offlineBuilder;
  final GalleryTheme? theme;

  /// Whether to keep the screen on while this video is playing.
  final bool keepScreenOnWhilePlaying;

  const GalleryVideoItem({
    super.key,
    required this.item,
    required this.index,
    required this.activePlayerNotifier,
    required this.seekbarActionsNotifier,
    required this.galleryBloc,
    this.offlineBuilder,
    this.theme,
    this.keepScreenOnWhilePlaying = true,
  });

  @override
  State<GalleryVideoItem> createState() => _GalleryVideoItemState();
}

class _GalleryVideoItemState extends State<GalleryVideoItem> with GalleryUIHideMixin<GalleryVideoItem> {
  Player? _player;
  VideoController? _videoController;
  final GlobalKey<VideoState> _videoKey = GlobalKey<VideoState>();
  StreamSubscription? _playingSubscription;
  StreamSubscription? _completedSubscription;

  bool get _currentlyPlaying => _player?.state.playing == true;

  @override
  void initState() {
    super.initState();
    // Defer to post-frame: activation sets the notifier, which would
    // notify ValueListenableBuilder mid-build if invoked synchronously.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.galleryBloc.state.currentIndex == widget.index) {
        _activate();
      }
    });
  }

  void _activate() {
    if (_player != null) return;
    final p = Player();
    _player = p;
    final controller = VideoController(p);
    _videoController = controller;
    controller.rect.addListener(_syncWakelock);

    _playingSubscription = p.stream.playing.listen((isPlaying) {
      if (!mounted) return;
      _syncWakelock();
      final state = widget.galleryBloc.state;
      if (isPlaying && state.isUIVisible && state.currentIndex == widget.index) {
        startHideUITimer(widget.galleryBloc, widget.index);
      } else {
        cancelHideUITimer();
      }
    });

    _completedSubscription = p.stream.completed.listen((completed) {
      if (!mounted || !completed) return;
      p.seek(Duration.zero);
      p.pause();
      GalleryWakelock.release(this);
      cancelHideUITimer();
      final state = widget.galleryBloc.state;
      if (!state.isUIVisible && state.currentIndex == widget.index) {
        widget.galleryBloc.add(GalleryToggleUI(isVisible: true));
      }
    });

    widget.activePlayerNotifier.value = p;
    widget.seekbarActionsNotifier.value = _buildSeekbarActions;

    p.open(Media(widget.item.url), play: false);
    _playWithConnectivityCheck();

    if (mounted) setState(() {});
  }

  void _deactivate({bool fromDispose = false}) {
    cancelHideUITimer();
    GalleryWakelock.release(this);
    final p = _player;
    if (p == null) return;

    _playingSubscription?.cancel();
    _playingSubscription = null;
    _completedSubscription?.cancel();
    _completedSubscription = null;
    _videoController?.rect.removeListener(_syncWakelock);
    _player = null;
    _videoController = null;
    p.dispose();

    final notifier = widget.activePlayerNotifier;
    final actions = widget.seekbarActionsNotifier;
    if (fromDispose) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (notifier.value == p) notifier.value = null;
        if (actions.value == _buildSeekbarActions) actions.value = null;
      });
    } else {
      if (notifier.value == p) notifier.value = null;
      if (actions.value == _buildSeekbarActions) actions.value = null;
      if (mounted) setState(() {});
    }
  }

  Future<void> _playWithConnectivityCheck() async {
    final p = _player;
    if (p == null) return;

    if (!widget.item.url.startsWith('http')) {
      _setOffline(false);
      p.play();
      return;
    }

    final online = await ConnectivityService.instance.isConnected();
    if (!mounted || _player != p) return;
    // Publish the offline state to the bloc instead of local setState. No retry
    // button: sliding back to this item re-runs _activate → this check.
    _setOffline(!online);
    if (!online) return;
    if (widget.galleryBloc.state.currentIndex == widget.index) {
      p.play();
    }
  }

  /// Keeps the screen on while the video is playing and has painted its first
  /// frame. media_kit reports `playing` as soon as `play()` is called, before
  /// anything loads, so the first-frame check keeps a stream that never loads
  /// (behind the loader) from holding the screen on.
  ///
  /// The inline [Video] stays mounted under media_kit's fullscreen route, so
  /// this keeps driving the wakelock while in fullscreen.
  void _syncWakelock() {
    final p = _player;
    final keepOn = widget.keepScreenOnWhilePlaying &&
        p != null &&
        p.state.playing &&
        _videoController?.rect.value != null;
    if (keepOn) {
      GalleryWakelock.acquire(this);
    } else {
      GalleryWakelock.release(this);
    }
  }

  void _setOffline(bool offline) {
    widget.galleryBloc
        .add(GallerySetItemOffline(index: widget.index, offline: offline));
  }

  void _togglePlayPause() {
    final p = _player;
    if (p == null) return;
    if (p.state.playing) {
      p.pause();
    } else {
      _playWithConnectivityCheck();
    }
  }

  Future<void> _enterFullscreen() async {
    cancelHideUITimer();
    await _videoKey.currentState?.enterFullscreen();
    if (mounted && _currentlyPlaying) {
      startHideUITimer(widget.galleryBloc, widget.index);
    }
  }

  @override
  void didUpdateWidget(GalleryVideoItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.keepScreenOnWhilePlaying != widget.keepScreenOnWhilePlaying) {
      _syncWakelock();
    }
  }

  @override
  void dispose() {
    _deactivate(fromDispose: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<GalleryBloc, GalleryState>(
          bloc: widget.galleryBloc,
          listenWhen: (prev, curr) => prev.currentIndex != curr.currentIndex,
          listener: (context, state) {
            if (state.currentIndex == widget.index) {
              _activate();
            } else {
              _deactivate();
            }
          },
        ),
        BlocListener<GalleryBloc, GalleryState>(
          bloc: widget.galleryBloc,
          listenWhen: (prev, curr) => prev.isUIVisible != curr.isUIVisible,
          listener: (context, state) {
            if (state.currentIndex != widget.index) return;
            if (state.isUIVisible && _currentlyPlaying) {
              startHideUITimer(widget.galleryBloc, widget.index);
            } else {
              cancelHideUITimer();
            }
          },
        ),
      ],
      child: BlocSelector<GalleryBloc, GalleryState, bool>(
        bloc: widget.galleryBloc,
        selector: (state) => state.offlineItems.contains(widget.index),
        builder: (context, isOffline) {
          return Stack(
            fit: StackFit.expand,
            children: [
              // Isolate decoded video frames from overlay redraws (UI toggling,
              // slide gestures) so they don't repaint together.
              RepaintBoundary(child: _buildVideo()),
              GalleryMediaTapOverlay(galleryBloc: widget.galleryBloc),
              if (isOffline)
                Positioned.fill(child: _buildOfflineView())
              else
                ...[
                  // Until the controller exists / the first frame is painted, the
                  // Video texture is black — cover it with the loader so a swipe
                  // between videos shows progress instead of a black screen.
                  // `rect` flips null → non-null exactly when the first frame
                  // renders, so we read it directly instead of mirroring in state.
                  if (_videoController == null)
                    const GalleryMediaLoader()
                  else
                    ValueListenableBuilder<Rect?>(
                      valueListenable: _videoController!.rect,
                      builder: (context, rect, _) {
                        if (rect == null) return const GalleryMediaLoader();
                        final p = _player;
                        if (p == null) return const SizedBox.shrink();
                        return Center(
                          child: StreamBuilder<bool>(
                            initialData: p.state.playing,
                            stream: p.stream.playing,
                            builder: (context, snapshot) {
                              return GalleryCenterControls(
                                isPlaying: snapshot.data ?? false,
                                isReady: true,
                                bufferingStream: p.stream.buffering,
                                initialBuffering: p.state.buffering,
                                galleryBloc: widget.galleryBloc,
                                onTap: _togglePlayPause,
                              );
                            },
                          ),
                        );
                      },
                    ),
                  if (_player != null)
                    Positioned.fill(
                      child: GalleryMediaKitFullscreenButton(
                        player: _player!,
                        galleryBloc: widget.galleryBloc,
                        onTap: _enterFullscreen,
                      ),
                    ),
                ],
            ],
          );
        },
      ),
    );
  }

  /// Fullscreen button for the seekbar row, used in landscape.
  Widget _buildSeekbarActions(BuildContext context) {
    final p = _player;
    if (p == null) return const SizedBox.shrink();
    return GalleryMediaKitFullscreenButton(
      key: ObjectKey(p),
      player: p,
      galleryBloc: widget.galleryBloc,
      onTap: _enterFullscreen,
      inSeekbar: true,
    );
  }

  Widget _buildOfflineView() {
    return ColoredBox(
      color: widget.theme?.backgroundColor ?? Colors.black,
      child: GalleryLoadErrorView(
        item: widget.item,
        theme: widget.theme,
        offlineBuilder: widget.offlineBuilder,
        knownOffline: true,
      ),
    );
  }

  Widget _buildVideo() {
    final controller = _videoController;
    if (controller == null) {
      return const SizedBox.expand(child: ColoredBox(color: Colors.black));
    }
    return Center(
      child: Video(
        key: _videoKey,
        controller: controller,
        controls: _fullscreenControlsBuilder,
        fit: BoxFit.contain,
        // kGallery owns the wakelock (see GalleryWakelock): media_kit's own
        // counter would turn it off under a playing YouTube item.
        wakelock: false,
      ),
    );
  }

  Widget _fullscreenControlsBuilder(VideoState state) {
    bool inFullscreen;
    try {
      inFullscreen = state.isFullscreen();
    } catch (_) {
      inFullscreen = false;
    }
    if (!inFullscreen) return const SizedBox.shrink();

    final activeColor = widget.theme?.seekbarActiveColor ?? Colors.white;
    final inactiveColor = widget.theme?.seekbarInactiveColor ?? Colors.white30;
    final themeData = MaterialVideoControlsThemeData(
      seekBarPositionColor: activeColor,
      seekBarThumbColor: activeColor,
      seekBarColor: inactiveColor,
      seekBarBufferColor: inactiveColor,
      bottomButtonBarMargin: const EdgeInsets.only(
        left: 16.0,
        right: 8.0,
        bottom: 16,
      ),
      seekBarMargin: const EdgeInsets.only(
        left: 16.0,
        right: 16.0,
        bottom: 16.0,
      ),
    );
    return MaterialVideoControlsTheme(
      normal: themeData,
      fullscreen: themeData,
      child: MaterialVideoControls(state),
    );
  }
}
