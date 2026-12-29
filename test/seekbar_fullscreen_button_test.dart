import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_gallery/k_gallery.dart';
import 'package:k_gallery/src/bloc/gallery_bloc.dart';
import 'package:k_gallery/src/widgets/gallery_thumbnail_strip.dart';
import 'package:k_gallery/src/widgets/media/gallery_media_internals.dart';
import 'package:media_kit/media_kit.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

void main() {
  testWidgets(
      'fullscreen button is in the seekbar row in landscape and over the '
      'video in portrait', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(874, 402);
    tester.view.padding = const FakeViewPadding(left: 62, right: 62);
    addTearDown(tester.view.reset);

    final bloc = GalleryBloc(
      initialItems: const [
        GalleryItem(url: 'aqz-KE-bpKQ', type: GalleryItemType.youtube),
      ],
      initialIndex: 0,
    );
    addTearDown(bloc.close);
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: bloc,
          child: Material(
            child: Stack(
              fit: StackFit.expand,
              children: [
                GalleryYoutubeFullscreenButton(
                  galleryBloc: bloc,
                  onTap: () => taps++,
                ),
                GalleryThumbnailStrip(
                  showThumbnails: false,
                  enableHapticFeedback: false,
                  pageController: PageController(),
                  activePlayerNotifier: ValueNotifier<Player?>(null),
                  activeYoutubeNotifier: ValueNotifier(
                    YoutubePlayerController(initialVideoId: 'aqz-KE-bpKQ'),
                  ),
                  seekbarActionsNotifier: ValueNotifier(
                    (_) => GallerySeekbarFullscreenButton(onTap: () => taps++),
                  ),
                  theme: GalleryTheme.dark(),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final icon = find.byIcon(Icons.fullscreen);
    final inSeekbar = find.byType(GallerySeekbarFullscreenButton);

    // Landscape: one button, after the duration, inside the safe area.
    expect(icon, findsOneWidget);
    expect(inSeekbar, findsOneWidget);
    final duration = tester.getRect(find.text('00:00').last);
    final button = tester.getRect(icon);
    expect(button.left, greaterThan(duration.right));
    expect(button.center.dy, moreOrLessEquals(duration.center.dy, epsilon: 1));
    expect(button.right, lessThanOrEqualTo(874 - 62));
    await tester.tap(icon);
    expect(taps, 1);

    // Portrait: one button, back over the video frame.
    tester.view.physicalSize = const Size(402, 874);
    tester.view.padding = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(icon, findsOneWidget);
    expect(inSeekbar, findsNothing);
    await tester.tap(icon);
    expect(taps, 2);
    expect(tester.takeException(), isNull);
  });
}
