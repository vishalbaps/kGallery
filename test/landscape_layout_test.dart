import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:k_gallery/k_gallery.dart';

const String _image =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR42mPQO1MIAAKXAWyCXhvQAAAAAElFTkSuQmCC';

const Size _phonePortrait = Size(402, 874);
const Size _phoneLandscape = Size(874, 402);
const Size _tabletLandscape = Size(1194, 834);

/// Side safe area of an iPhone with a Dynamic Island in landscape.
const double _island = 62;

void main() {
  void setScreen(WidgetTester tester, Size size, {double side = 0}) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = FakeViewPadding(left: side, right: side, bottom: 20);
    addTearDown(tester.view.reset);
  }

  Future<void> pumpGallery(
    WidgetTester tester, {
    bool showThumbnailsInLandscape = false,
    int initialIndex = 0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KGallery(
          contentList: List.generate(
            30,
            (i) => GalleryItem(url: _image, title: 'Photo $i'),
          ),
          initialIndex: initialIndex,
          showThumbnailsInLandscape: showThumbnailsInLandscape,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  // The strip is the only ListView in the gallery.
  final strip = find.byType(ListView);

  testWidgets('phone landscape shows the caption without thumbnails', (
    tester,
  ) async {
    setScreen(tester, _phoneLandscape, side: _island);
    await pumpGallery(tester);

    expect(strip, findsNothing);
    expect(find.text('Photo 0'), findsOneWidget);
    expect(find.text('1 / 30'), findsOneWidget);
    // The caption panel (70 high) moves down to the bottom safe area.
    expect(tester.getTopLeft(find.text('Photo 0')).dy, 402 - 20 - 70 + 12);
  });

  testWidgets('showThumbnailsInLandscape keeps the strip', (tester) async {
    setScreen(tester, _phoneLandscape);
    await pumpGallery(tester, showThumbnailsInLandscape: true);
    expect(strip, findsOneWidget);
  });

  testWidgets('phone portrait and tablet landscape keep the strip', (
    tester,
  ) async {
    setScreen(tester, _phonePortrait);
    await pumpGallery(tester);
    expect(strip, findsOneWidget);

    tester.view.physicalSize = _tabletLandscape;
    await tester.pump(const Duration(milliseconds: 400));
    expect(strip, findsOneWidget);
  });

  testWidgets('caption and top bar clear the side safe areas', (tester) async {
    setScreen(tester, _phoneLandscape, side: _island);
    await pumpGallery(tester);

    expect(tester.getTopLeft(find.text('Photo 0')).dx, _island + 16);
    expect(
      tester.getTopLeft(find.byType(IconButton)).dx,
      greaterThanOrEqualTo(_island),
    );
  });

  testWidgets('rotating back to portrait re-centres the current thumbnail', (
    tester,
  ) async {
    setScreen(tester, _phoneLandscape);
    await pumpGallery(tester, initialIndex: 20);
    expect(strip, findsNothing);

    tester.view.physicalSize = _phonePortrait;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final controller = tester.widget<ListView>(strip).controller!;
    expect(controller.offset, 20 * (48 + 6));
    expect(tester.takeException(), isNull);
  });
}
