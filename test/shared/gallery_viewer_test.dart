import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/gallery/gallery_models.dart';
import 'package:tapapp/shared/widgets/gallery_viewer.dart';
import 'package:tapapp/shared/widgets/app_icon.dart';

/// R-6: a full-screen viewer, "1/9", previous and next, "Swipe to see more".
/// A student who has not shared sees "Want to share your work too?".
GalleryItem _item(String id, {bool video = false}) => GalleryItem(
  submissionId: id,
  initials: id.toUpperCase(),
  isVideo: video,
  url: 'https://r2.example/$id.webp',
);

Future<void> _pump(
  WidgetTester tester, {
  required List<GalleryItem> items,
  int index = 0,
  bool canShare = false,
  int shareBonus = 0,
  VoidCallback? onShare,
  void Function(String url)? onOpenVideo,
}) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => GalleryViewer(
                    items: items,
                    initialIndex: index,
                    canShare: canShare,
                    shareBonus: shareBonus,
                    onShare: onShare ?? () {},
                    onOpenVideo: onOpenVideo ?? (_) {},
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  final three = [_item('a'), _item('b'), _item('c')];

  testWidgets('shows "1/3" and the swipe hint', (tester) async {
    await _pump(tester, items: three);
    expect(find.text('1 of 3'), findsOneWidget);
    expect(find.text('Swipe to see more'), findsOneWidget);
  });

  testWidgets('starts at the tapped work', (tester) async {
    await _pump(tester, items: three, index: 2);
    expect(find.text('3 of 3'), findsOneWidget);
  });

  testWidgets('the next and previous arrows move through the works', (
    tester,
  ) async {
    await _pump(tester, items: three);
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsOneWidget);
  });

  testWidgets('swiping moves to the next work', (tester) async {
    await _pump(tester, items: three);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('2 of 3'), findsOneWidget);
  });

  testWidgets('the previous arrow is off at the first work', (tester) async {
    await _pump(tester, items: three);
    final button = tester.widget<IconButton>(
      find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'Previous'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('the next arrow is off at the last work', (tester) async {
    await _pump(tester, items: three, index: 2);
    final button = tester.widget<IconButton>(
      find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'Next'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('the close button leaves the viewer', (tester) async {
    await _pump(tester, items: three);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a student who has not shared is invited to', (tester) async {
    var shared = 0;
    await _pump(tester, items: three, canShare: true, onShare: () => shared++);
    expect(find.text('Want to share your work too?'), findsOneWidget);
    await tester.tap(find.text('Share your work'));
    expect(shared, 1);
  });

  testWidgets('a student who has shared sees no invitation', (tester) async {
    await _pump(tester, items: three);
    expect(find.text('Want to share your work too?'), findsNothing);
  });

  testWidgets('a video offers to open it', (tester) async {
    String? opened;
    await _pump(
      tester,
      items: [_item('v', video: true)],
      onOpenVideo: (url) => opened = url,
    );
    await tester.tap(find.text('Open video'));
    expect(opened, 'https://r2.example/v.webp');
  });

  testWidgets('the viewer picture also falls back to a browser image', (
    tester,
  ) async {
    await _pump(tester, items: three);
    final image = tester.widget<Image>(find.byType(Image).first);
    expect(
      (image.image as NetworkImage).webHtmlElementStrategy,
      WebHtmlElementStrategy.fallback,
    );
  });

  // Figma "Gallery Viewer/mobile" (M-GA-03, M-GA-03b). Product bug #36: the
  // picture sits in a grey box with padding, the share button text was too big,
  // and a single work showed "Swipe to see more".
  group('the Figma viewer', () {
    testWidgets('the picture is in a grey rounded box, 16 from the sides', (
      tester,
    ) async {
      await _pump(tester, items: three);
      final box = find.byKey(const ValueKey('viewer-image-box'));
      final rect = tester.getRect(box);
      expect([rect.left, rect.right], [16, 404]); // the test view is 420 wide
      final d = tester.widget<Container>(box).decoration! as BoxDecoration;
      expect(d.color, const Color(0xFFEEEEF1));
      expect(d.borderRadius, BorderRadius.circular(16));
    });

    testWidgets('"1/3" is Label 14 grey; the close button is 48', (
      tester,
    ) async {
      await _pump(tester, items: three);
      final s = tester.widget<Text>(find.text('1 of 3')).style!;
      expect([s.fontSize, s.fontWeight], [14, FontWeight.w500]);
      expect(s.color, const Color(0xFF6E6E7A));
      final close = find.byKey(const ValueKey('viewer-close'));
      expect(tester.getSize(close), const Size(48, 48));
      expect(
        tester
            .widgetList<AppIcon>(
              find.descendant(of: close, matching: find.byType(AppIcon)),
            )
            .single
            .asset,
        AppIcons.close,
      );
    });

    testWidgets('the viewer shows the short name beside the avatar', (
      tester,
    ) async {
      await _pump(
        tester,
        items: const [
          GalleryItem(
            submissionId: 'a',
            initials: 'PS',
            name: 'Priya S.',
            isVideo: false,
            url: 'https://r2.example/a.webp',
          ),
        ],
      );
      expect(find.text('Priya S.'), findsOneWidget);
    });

    testWidgets('the student is a 40 avatar with accent initials', (
      tester,
    ) async {
      await _pump(tester, items: three);
      final avatar = find.byKey(const ValueKey('viewer-avatar'));
      expect(tester.getSize(avatar), const Size(40, 40));
      final d = tester.widget<Container>(avatar).decoration! as BoxDecoration;
      expect(d.color, const Color(0xFFE8E8FB));
      final t = tester
          .widget<Text>(find.descendant(of: avatar, matching: find.text('A')))
          .style!;
      expect([t.fontSize, t.fontWeight], [14, FontWeight.w400]);
      expect(t.color, const Color(0xFF3E3EA8));
    });

    testWidgets(
      'the share prompt: Heading, Body and a 56 high 18 / 600 button',
      (tester) async {
        await _pump(tester, items: three, canShare: true);
        final title = tester
            .widget<Text>(find.text('Want to share your work too?'))
            .style!;
        expect([title.fontSize, title.fontWeight], [18, FontWeight.w600]);
        final body = tester
            .widget<Text>(
              find.text('Share your work to show it to TAP students.'),
            )
            .style!;
        expect([body.fontSize, body.fontWeight], [14, FontWeight.w400]);
        expect(body.color, const Color(0xFF6E6E7A));
        final button = find.byType(ElevatedButton);
        expect(tester.getSize(button).height, 56);
        final label = tester.widget<Text>(find.text('Share your work')).style!;
        expect([label.fontSize, label.fontWeight], [18, FontWeight.w600]);
      },
    );

    testWidgets('one work: no swipe row and no arrows', (tester) async {
      await _pump(tester, items: [_item('a')]);
      expect(find.text('1 of 1'), findsOneWidget);
      expect(find.text('Swipe to see more'), findsNothing);
      expect(find.byTooltip('Next'), findsNothing);
      expect(find.byTooltip('Previous'), findsNothing);
    });

    testWidgets('several works: 48 round arrows and the hint in Body 14', (
      tester,
    ) async {
      await _pump(tester, items: three);
      for (final tip in ['Previous', 'Next']) {
        final button = find.byWidgetPredicate(
          (w) => w is IconButton && w.tooltip == tip,
        );
        expect(tester.getSize(button), const Size(48, 48), reason: tip);
      }
      final prev = tester.widget<IconButton>(
        find.byWidgetPredicate(
          (w) => w is IconButton && w.tooltip == 'Previous',
        ),
      );
      expect((prev.icon as AppIcon).asset, AppIcons.arrowLeft);
      final hint = tester.widget<Text>(find.text('Swipe to see more')).style!;
      expect([hint.fontSize, hint.fontWeight], [14, FontWeight.w400]);
      expect(hint.color, const Color(0xFF6E6E7A));
    });
  });

  testWidgets(
    'the share prompt sentence has the points and no timer (M-GA-03b)',
    (tester) async {
      await _pump(tester, items: three, canShare: true, shareBonus: 25);
      expect(find.text('Share it to earn +25 points.'), findsOneWidget);
      expect(find.textContaining('timer'), findsNothing);
    },
  );
}
