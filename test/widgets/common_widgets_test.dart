import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messlife/core/app_colors.dart';
import 'package:messlife/core/language_controller.dart';
import 'package:messlife/widgets/common_widgets.dart';

import '../helpers/test_app.dart';

void main() {
  group('emailRegex', () {
    test('accepts valid emails', () {
      expect(emailRegex.hasMatch('user@example.com'), isTrue);
      expect(emailRegex.hasMatch('a.b@mail.co.bd'), isTrue);
    });
    test('rejects invalid emails', () {
      expect(emailRegex.hasMatch(''), isFalse);
      expect(emailRegex.hasMatch('plain'), isFalse);
      expect(emailRegex.hasMatch('no-domain@'), isFalse);
      expect(emailRegex.hasMatch('@no-user.com'), isFalse);
      expect(emailRegex.hasMatch('no@dot'), isFalse);
      expect(emailRegex.hasMatch('has space@x.com'), isFalse);
    });
  });

  group('PrimaryButton', () {
    testWidgets('shows label and calls onPressed when tapped', (tester) async {
      var taps = 0;
      await tester.pumpWidget(buildTestApp(Scaffold(
        body: PrimaryButton(label: 'Go', onPressed: () => taps++),
      )));
      expect(find.text('Go'), findsOneWidget);
      await tester.tap(find.text('Go'));
      expect(taps, 1);
    });

    testWidgets('shows spinner and ignores taps while loading', (tester) async {
      var taps = 0;
      await tester.pumpWidget(buildTestApp(Scaffold(
        body: PrimaryButton(
          label: 'Go',
          loading: true,
          onPressed: () => taps++,
        ),
      )));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Go'), findsNothing);
      await tester.tap(find.byType(PrimaryButton));
      expect(taps, 0);
    });

    testWidgets('does nothing when onPressed is null', (tester) async {
      await tester.pumpWidget(buildTestApp(const Scaffold(
        body: PrimaryButton(label: 'Go', onPressed: null),
      )));
      await tester.tap(find.text('Go'));
      expect(find.text('Go'), findsOneWidget);
    });
  });

  group('LanguageToggle', () {
    testWidgets('switches the controller between Bangla and English',
            (tester) async {
          final c = LanguageController();
          await tester.pumpWidget(
            buildTestApp(const Scaffold(body: LanguageToggle()), controller: c),
          );
          expect(c.isBangla, isFalse);

          await tester.tap(find.text('বাং'));
          await tester.pump();
          expect(c.isBangla, isTrue);

          await tester.tap(find.text('EN'));
          await tester.pump();
          expect(c.isBangla, isFalse);
        });
  });

  group('Step indicators', () {
    testWidgets('StepDots builds one dot per step', (tester) async {
      await tester.pumpWidget(buildTestApp(
        const Scaffold(body: StepDots(total: 4, current: 1)),
      ));
      expect(
        find.descendant(
          of: find.byType(StepDots),
          matching: find.byType(AnimatedContainer),
        ),
        findsNWidgets(4),
      );
    });

    testWidgets('StepBar builds one segment per step', (tester) async {
      await tester.pumpWidget(buildTestApp(
        const Scaffold(body: StepBar(total: 3, current: 0)),
      ));
      expect(
        find.descendant(
          of: find.byType(StepBar),
          matching: find.byType(Expanded),
        ),
        findsNWidgets(3),
      );
    });
  });

  group('MessLifeLogo', () {
    testWidgets('shows the BD badge', (tester) async {
      await tester.pumpWidget(
        buildTestApp(const Scaffold(body: MessLifeLogo())),
      );
      expect(find.text('BD'), findsOneWidget);
    });
  });

  group('showAppSnack', () {
    Future<void> openSnack(WidgetTester tester, {required bool error}) async {
      await tester.pumpWidget(buildTestApp(Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showAppSnack(context, 'Hello', error: error),
            child: const Text('show'),
          ),
        ),
      )));
      await tester.tap(find.text('show'));
      await tester.pump();
    }

    testWidgets('shows message with error color by default', (tester) async {
      await openSnack(tester, error: true);
      expect(find.text('Hello'), findsOneWidget);
      final bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(bar.backgroundColor, AppColors.error);
    });

    testWidgets('uses primary color for non-error messages', (tester) async {
      await openSnack(tester, error: false);
      final bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(bar.backgroundColor, AppColors.primary);
    });
  });

  group('AppTextField', () {
    testWidgets('validator error is shown on a Form', (tester) async {
      final key = GlobalKey<FormState>();
      final ctrl = TextEditingController();
      await tester.pumpWidget(buildTestApp(Scaffold(
        body: Form(
          key: key,
          child: AppTextField(
            label: 'Email',
            hint: 'your@email.com',
            controller: ctrl,
            validator: (v) => (v == null || v.isEmpty) ? 'Required!' : null,
          ),
        ),
      )));
      expect(key.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Required!'), findsOneWidget);
    });

    testWidgets('typing updates the controller', (tester) async {
      final ctrl = TextEditingController();
      await tester.pumpWidget(buildTestApp(Scaffold(
        body: AppTextField(label: 'Email', hint: 'h', controller: ctrl),
      )));
      await tester.enterText(find.byType(TextField), 'hi@x.com');
      expect(ctrl.text, 'hi@x.com');
    });
  });
}