import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/auth_school/presentation/school_rate_limited_screen.dart';

/// SL-20b's real-time countdown: starting value, per-second decrement,
/// zero-padding, the single `onExpired` fire, the enabled/disabled button
/// states, the `onRetry` fallback wiring, and dispose safety.
Widget _app(Widget child) => ProviderScope(child: MaterialApp(home: child));

void main() {
  testWidgets('renders the title, subtitle and the ask-teacher line', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SchoolRateLimitedScreen(
          lockedFor: const Duration(minutes: 5),
          onExpired: () {},
        ),
      ),
    );
    expect(find.text("Let's take a short break"), findsOneWidget);
    expect(find.text('Too many tries on this computer.'), findsOneWidget);
    expect(
      find.text('Not sure of the code? Ask your teacher.'),
      findsOneWidget,
    );
    expect(find.text('Hear again'), findsOneWidget);
  });

  testWidgets('the Hear again pill is a no-op, does not throw', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SchoolRateLimitedScreen(
          lockedFor: const Duration(minutes: 5),
          onExpired: () {},
        ),
      ),
    );
    await tester.tap(find.text('Hear again'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'starts at the given lockedFor value, not decremented before the first tick',
    (tester) async {
      await tester.pumpWidget(
        _app(
          SchoolRateLimitedScreen(
            lockedFor: const Duration(minutes: 5, seconds: -1), // 4:59
            onExpired: () {},
          ),
        ),
      );
      expect(find.text('4:59'), findsOneWidget);
    },
  );

  testWidgets('decrements by one second per tick, zero-padded seconds', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SchoolRateLimitedScreen(
          lockedFor: const Duration(minutes: 4, seconds: 0), // 4:00
          onExpired: () {},
        ),
      ),
    );
    expect(find.text('4:00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('3:59'), findsOneWidget);
  });

  testWidgets('the button label reflects the live countdown while locked', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SchoolRateLimitedScreen(
          lockedFor: const Duration(seconds: 5),
          onExpired: () {},
        ),
      ),
    );
    expect(find.text('Try again in 0:05'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Try again in 0:04'), findsOneWidget);
  });

  testWidgets(
    'reaching zero: the ticker stops, never goes negative, onExpired fires exactly once',
    (tester) async {
      var expiredCalls = 0;
      await tester.pumpWidget(
        _app(
          SchoolRateLimitedScreen(
            lockedFor: const Duration(seconds: 2),
            onExpired: () => expiredCalls++,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(expiredCalls, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:00'), findsOneWidget);
      expect(expiredCalls, 1);

      // Pump well past zero: no further decrements, no repeat calls.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:00'), findsOneWidget);
      expect(expiredCalls, 1);
    },
  );

  testWidgets(
    'the button becomes enabled with "You can try again now" once expired',
    (tester) async {
      await tester.pumpWidget(
        _app(
          SchoolRateLimitedScreen(
            lockedFor: const Duration(seconds: 1),
            onExpired: () {},
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('You can try again now'), findsOneWidget);
    },
  );

  testWidgets(
    'tapping the expired button calls onRetry when provided',
    (tester) async {
      var retries = 0;
      var expiredCalls = 0;
      await tester.pumpWidget(
        _app(
          SchoolRateLimitedScreen(
            lockedFor: const Duration(seconds: 1),
            onExpired: () => expiredCalls++,
            onRetry: () => retries++,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(expiredCalls, 1);

      await tester.tap(find.text('You can try again now'));
      await tester.pump();
      expect(retries, 1);
      expect(expiredCalls, 1, reason: 'onRetry, not onExpired again, fires on tap');
    },
  );

  testWidgets(
    'without onRetry, tapping the expired button calls onExpired a second time',
    (tester) async {
      var expiredCalls = 0;
      await tester.pumpWidget(
        _app(
          SchoolRateLimitedScreen(
            lockedFor: const Duration(seconds: 1),
            onExpired: () => expiredCalls++,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(expiredCalls, 1, reason: 'the automatic call at zero');

      await tester.tap(find.text('You can try again now'));
      await tester.pump();
      expect(
        expiredCalls,
        2,
        reason: 'onPressed falls back to onExpired when onRetry is omitted',
      );
    },
  );

  testWidgets(
    'unmounting mid-countdown cancels the timer; no exception after dispose',
    (tester) async {
      await tester.pumpWidget(
        _app(
          SchoolRateLimitedScreen(
            lockedFor: const Duration(seconds: 10),
            onExpired: () {},
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));

      await tester.pumpWidget(_app(const SizedBox()));
      // If the internal Timer were still firing, a setState-after-dispose
      // error would surface here.
      await tester.pump(const Duration(seconds: 10));
      expect(tester.takeException(), isNull);
    },
  );
}