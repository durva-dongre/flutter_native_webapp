import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/auth/auth_provider.dart';
import 'package:tapapp/domain/auth/redeemed_student.dart';
import 'package:tapapp/domain/me/my_projects.dart';
import 'package:tapapp/domain/program_content/program_content_provider.dart';
import 'package:tapapp/domain/progress/progress_models.dart';
import 'package:tapapp/domain/submission/feedback_state.dart';
import 'package:tapapp/features/me/presentation/project_sheet.dart';
import 'package:tapapp/features/settings/presentation/edit_profile_screen.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/shared/widgets/profile_switcher.dart';
import 'package:tapapp/shared/widgets/settings_sheet.dart';

/// Figma desktop Me pop-ups (1440): ME-01 overlays 2189:12301 / 12451 / 12601 /
/// 12751 / 12993, ME-03 edit profile 2189:12118, ME-04 settings 2189:12024,
/// ME-05 switch profile 2189:11922.
Widget _app(Widget home, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: home),
      ),
    );

void _size(WidgetTester t, [double h = 1600]) {
  t.view.physicalSize = Size(1440, h);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
}

void _font(WidgetTester t, Finder f, double size, double line, FontWeight w) {
  final style = t.widget<Text>(f.first).style!;
  expect(style.fontSize, size);
  expect(style.height! * style.fontSize!, closeTo(line, 0.01));
  expect(style.fontWeight, w);
}

MyProject _p(FeedbackStage stage, {String? feedback}) => MyProject(
  unitName: 'Art from Waste',
  assignmentId: 'A1',
  stage: stage,
  feedback: feedback,
  createdAt: DateTime(2026, 9, 12, 16, 30),
);

void main() {
  group('project dialog (ME-01)', () {
    Future<void> pump(WidgetTester t, MyProject p) async {
      _size(t);
      await t.pumpWidget(
        _app(
          Center(
            child: ProjectSheet(
              wide: true,
              project: p,
              rules: const PointRules(),
              onClose: () {},
              onSendAgain: () {},
            ),
          ),
        ),
      );
    }

    testWidgets('feedback given: 720 card, picture 360, close 44', (t) async {
      await pump(t, _p(FeedbackStage.valid, feedback: 'What worked: all good'));
      expect(
        t.getSize(find.byKey(const ValueKey('project-dialog'))).width,
        720,
      );
      expect(
        t.getSize(find.byKey(const ValueKey('project-photo'))).height,
        360,
      );
      expect(
        t.getSize(find.byKey(const ValueKey('project-dialog-close'))),
        const Size(44, 44),
      );
      // Title and chip are on one line.
      final title = t.getCenter(find.text('Art from Waste')).dy;
      final chip = t.getCenter(find.byKey(const ValueKey('project-chip'))).dy;
      expect((title - chip).abs(), lessThan(6));
      _font(t, find.text('Art from Waste'), 28, 36, FontWeight.w700);
      _font(t, find.text('What TAP Buddy thinks'), 22, 32, FontWeight.w600);
      _font(t, find.text('What worked: all good'), 18, 27, FontWeight.w400);
      expect(find.byKey(const ValueKey('caution-box')), findsNothing);
    });

    testWidgets('pending: the points line is on the date line', (t) async {
      await pump(t, _p(FeedbackStage.waiting));
      expect(find.text('Points after TAP Buddy’s reply'), findsOneWidget);
      final a = t.getCenter(find.textContaining('Shared')).dy;
      final b = t.getCenter(find.text('Points after TAP Buddy’s reply')).dy;
      expect((a - b).abs(), lessThan(2));
    });

    testWidgets('wrong format: caution box and an 80 high Send again', (
      t,
    ) async {
      await pump(t, _p(FeedbackStage.notValid, feedback: 'Send a photo'));
      expect(find.byKey(const ValueKey('caution-box')), findsOneWidget);
      expect(
        t.getSize(find.widgetWithText(ElevatedButton, 'Send again')).height,
        80,
      );
    });
  });

  group('settings drawer (ME-04)', () {
    testWidgets('480 wide from the right, 80 high segments', (t) async {
      _size(t, 900);
      await t.pumpWidget(
        _app(
          Builder(
            builder: (c) => TextButton(
              onPressed: () => showSettingsSheet(c, name: 'Aarav'),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      final drawer = find.byKey(const ValueKey('settings-drawer'));
      expect(t.getSize(drawer).width, 480);
      expect(t.getTopRight(drawer).dx, 1440);
      expect(t.getSize(drawer).height, 900);
      expect(
        t.getSize(find.byKey(const ValueKey('settings-close'))),
        const Size(44, 44),
      );
      expect(
        t.getSize(find.widgetWithText(Container, 'English').first).height,
        80,
      );
      _font(t, find.text('Settings'), 28, 36, FontWeight.w700);
      _font(t, find.text('App language'), 22, 32, FontWeight.w600);
      _font(t, find.text('English'), 18, 24, FontWeight.w500);
    });
  });

  group('switch profile (ME-05)', () {
    testWidgets('680 card, padding 48, Continue 80 high', (t) async {
      _size(t, 900);
      await t.pumpWidget(
        _app(
          Builder(
            builder: (c) => TextButton(
              onPressed: () => showSwitchProfileSheet(
                c,
                activeLearnerId: 'S1',
                onProfileSelected: (_) async {},
              ),
              child: const Text('open'),
            ),
          ),
          overrides: [
            linkRosterProvider.overrideWith(
              (ref) async => [
                const RedeemedStudent(
                  studentId: 'S1',
                  name: 'Aarav Kumar',
                  grade: '4',
                ),
                const RedeemedStudent(
                  studentId: 'S2',
                  name: 'Ajay Kumar',
                  grade: '8',
                ),
              ],
            ),
            courseVerticalByIdProvider.overrideWith((ref) async => {}),
          ],
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      final dialog = find.byType(Dialog);
      expect(
        t
            .getSize(
              find
                  .descendant(of: dialog, matching: find.byType(Material))
                  .first,
            )
            .width,
        680,
      );
      expect(
        t.getSize(find.widgetWithText(ElevatedButton, 'Continue')).height,
        80,
      );
      expect(
        t.getSize(find.byKey(const ValueKey('profile-avatar')).first),
        const Size(48, 48),
      );
      expect(
        t.getSize(find.byKey(const ValueKey('sheet-close'))),
        const Size(44, 44),
      );
      _font(t, find.text('Switch Profile'), 22, 32, FontWeight.w600);
      _font(t, find.text('Aarav Kumar'), 18, 27, FontWeight.w400);
      // 24 between the two rows.
      final rows = find.byKey(const ValueKey('profile-row'));
      expect(t.getTopLeft(rows.at(1)).dy - t.getBottomLeft(rows.at(0)).dy, 24);
    });
  });

  group('edit profile card (ME-03)', () {
    testWidgets('350 card, padding 24, 56 high button, fonts', (t) async {
      _size(t, 1800);
      await t.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 350,
              child: EditProfileForm(
                wide: true,
                firstName: TextEditingController(text: 'Aarav'),
                lastName: TextEditingController(text: 'Kumar'),
                language: 'Hindi',
                phone: '9876543221',
                onBack: () {},
                onSave: (_, _) async {},
              ),
            ),
          ),
        ),
      );
      expect(
        t.getSize(find.byKey(const ValueKey('me-profile-card'))).width,
        350,
      );
      expect(
        t
            .getSize(find.widgetWithText(ElevatedButton, 'Save and continue'))
            .height,
        56,
      );
      _font(t, find.text('Edit profile'), 18, 24, FontWeight.w500);
      _font(t, find.text('First name'), 18, 24, FontWeight.w500);
      _font(t, find.text('Update your details'), 14, 20, FontWeight.w400);
      expect(find.text('98XXXXXX21'), findsOneWidget);
    });

    testWidgets('in Hindi the language field has no English word', (t) async {
      _size(t, 1800);
      await t.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('hi'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: EditProfileForm(
                  wide: true,
                  firstName: TextEditingController(text: 'Aarav'),
                  lastName: TextEditingController(text: 'Kumar'),
                  language: 'Hindi',
                  onBack: () {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('हिंदी'), findsOneWidget);
      expect(find.text('Hindi'), findsNothing);
    });
  });
}
