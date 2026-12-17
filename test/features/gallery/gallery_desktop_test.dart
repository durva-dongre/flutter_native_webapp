import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/gallery/gallery_models.dart';
import 'package:tapapp/features/gallery/presentation/gallery_view.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/shared/widgets/gallery_viewer.dart';

/// Figma desktop Gallery (1440): GA-01 2189:13223, GA-02 2189:13182, the
/// overlay GA-03 2189:13136.
GalleryItem _item(int i) => GalleryItem(
  submissionId: 's$i',
  initials: 'P$i',
  name: 'Priya $i.',
  isVideo: false,
  url: 'https://r2.example/$i.webp',
);

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

Future<void> _size(WidgetTester t) async {
  t.view.physicalSize = const Size(1440, 2200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
}

GalleryView _view({required bool shared, int n = 9}) => GalleryView(
  activityTitle: 'Get Ready For ScratchJr',
  ownWorkUrl: null,
  shared: shared,
  ownName: 'Aarav Kumar',
  grade: '4',
  items: [for (var i = 0; i < n; i++) _item(i)],
  loading: false,
  failed: false,
  hasMore: true,
  loadingMore: false,
  moreFailed: false,
  shareBonus: 25,
  activityPoints: 25,
  onShare: () {},
  onLoadMore: () {},
  onRetry: () {},
  onOpen: (_) {},
);

void _font(
  WidgetTester t,
  Finder f,
  double size,
  double line,
  FontWeight weight,
) {
  final style = t.widget<Text>(f).style!;
  expect(style.fontSize, size);
  expect(style.height! * style.fontSize!, closeTo(line, 0.01));
  expect(style.fontWeight, weight);
}

void main() {
  testWidgets('the cards are 3 across, 332 high, 24 apart (GA-01)', (t) async {
    await _size(t);
    await t.pumpWidget(_app(_view(shared: true)));
    await t.pump();
    final a = find.byKey(const ValueKey('work-card-s0'));
    final b = find.byKey(const ValueKey('work-card-s1'));
    expect(t.getSize(a).height, 332);
    expect(t.getTopLeft(b).dx - t.getTopRight(a).dx, 24);
    // Three in a row: the fourth is on the next row, 24 below.
    final d = find.byKey(const ValueKey('work-card-s3'));
    expect(t.getTopLeft(d).dx, t.getTopLeft(a).dx);
    expect(t.getTopLeft(d).dy - t.getBottomLeft(a).dy, 24);
  });

  testWidgets('a card: a 254 picture and a 40 avatar (GA-01)', (t) async {
    await _size(t);
    await t.pumpWidget(_app(_view(shared: true)));
    await t.pump();
    final card = find.byKey(const ValueKey('work-card-s0'));
    expect(
      t
          .getSize(
            find.descendant(
              of: card,
              matching: find.byKey(const ValueKey('wide-card-image')),
            ),
          )
          .height,
      254,
    );
    expect(
      t.getSize(
        find.descendant(
          of: card,
          matching: find.byKey(const ValueKey('wide-card-avatar')),
        ),
      ),
      const Size(40, 40),
    );
  });

  testWidgets('shared: "You\'ve shared" in the header, the own card (GA-01)', (
    t,
  ) async {
    await _size(t);
    await t.pumpWidget(_app(_view(shared: true)));
    await t.pump();
    expect(find.byKey(const ValueKey('shared-chip')), findsOneWidget);
    expect(t.getSize(find.byKey(const ValueKey('shared-chip'))).height, 40);
    expect(find.byKey(const ValueKey('own-work-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('own-work-empty')), findsNothing);
  });

  testWidgets(
    'not shared: a share prompt, and the header has the button (GA-02)',
    (t) async {
      await _size(t);
      await t.pumpWidget(_app(_view(shared: false)));
      await t.pump();
      expect(find.byKey(const ValueKey('own-work-empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('shared-chip')), findsNothing);
      // The header button and the prompt button, both 80 high.
      final buttons = find.widgetWithText(ElevatedButton, 'Share your work');
      expect(buttons, findsOneWidget);
      expect(t.getSize(buttons).height, 80);
    },
  );

  testWidgets('the overlay: an 864 card, a 460 picture, 48 arrows (GA-03)', (
    t,
  ) async {
    await _size(t);
    await t.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => openGalleryViewer(
              context,
              items: [for (var i = 0; i < 9; i++) _item(i)],
              initialIndex: 0,
              canShare: true,
              onShare: () {},
              onOpenVideo: (_) {},
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(t.getSize(find.byKey(const ValueKey('viewer-card'))).width, 864);
    expect(
      t.getSize(find.byKey(const ValueKey('viewer-image-box'))).height,
      460,
    );
    expect(
      t.getSize(find.byKey(const ValueKey('viewer-avatar'))),
      const Size(48, 48),
    );
    expect(
      t.getSize(find.byKey(const ValueKey('viewer-close'))),
      const Size(44, 44),
    );
    expect(find.text('Want to try making this yourself?'), findsOneWidget);
    // Next moves to the second work.
    expect(find.text('Priya 0.'), findsOneWidget);
    await t.tap(find.byTooltip('Next'));
    await t.pump();
    expect(find.text('Priya 1.'), findsOneWidget);
  });

  testWidgets('desktop fonts: header, titles, cards (GA-01)', (t) async {
    await _size(t);
    await t.pumpWidget(_app(_view(shared: true)));
    await t.pump();
    // Eyebrow 14/20 medium, activity name 28/36 bold.
    _font(t, find.text("THIS WEEK'S ACTIVITY"), 14, 20, FontWeight.w500);
    _font(t, find.text('Get Ready For ScratchJr'), 28, 36, FontWeight.w700);
    // Section titles 22/32 semibold, the line under one 14/20.
    _font(t, find.text('From TAP students like you'), 22, 32, FontWeight.w600);
    _font(
      t,
      find.text('Class 4 · Shared from schools across TAP'),
      14,
      20,
      FontWeight.w400,
    );
    // A card: the name 18/24 medium, the initials 14/20.
    _font(t, find.text('Priya 0.'), 18, 24, FontWeight.w500);
    _font(t, find.text('P0'), 14, 20, FontWeight.w400);
  });

  testWidgets('desktop fonts: share prompt (GA-02)', (t) async {
    await _size(t);
    await t.pumpWidget(_app(_view(shared: false)));
    await t.pump();
    _font(t, find.text("Your work isn't here yet"), 18, 24, FontWeight.w500);
    _font(
      t,
      find.text('Share it to earn +25 points and show it to TAP students.'),
      14,
      20,
      FontWeight.w400,
    );
  });

  testWidgets('desktop fonts: the overlay (GA-03)', (t) async {
    await _size(t);
    await t.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => openGalleryViewer(
              context,
              items: [for (var i = 0; i < 9; i++) _item(i)],
              initialIndex: 0,
              canShare: true,
              onShare: () {},
              onOpenVideo: (_) {},
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    _font(t, find.text('1 of 9'), 14, 20, FontWeight.w400);
    _font(t, find.text('Priya 0.'), 22, 32, FontWeight.w600);
    _font(
      t,
      find.text('Want to try making this yourself?'),
      18,
      24,
      FontWeight.w500,
    );
  });
}
