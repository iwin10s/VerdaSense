import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/upload_flow.dart';
import 'package:verdasense/screens/upload/views/upload_main_screen.dart';
import 'package:verdasense/screens/upload/widgets/upload_close_button.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

import '../../support/fake_wound_repository.dart';

/// A host "tab" that opens the flow, like Home's quick action.
Future<void> _pumpHost(WidgetTester tester, FakeWoundRepository repo) async {
  await tester.pumpWidget(
    RepositoryProvider<WoundRepository>.value(
      value: repo,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                const Text('Home tab'),
                TextButton(onPressed: () => openUploadFlow(context), child: const Text('start')),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('start'));
  await tester.pumpAndSettle();
}

Finder _close() => find.bySemanticsLabel(UploadCloseButton.semanticLabel);

void main() {
  late FakeWoundRepository repo;
  setUp(() => repo = FakeWoundRepository());
  tearDown(() => repo.close());

  testWidgets('opens Step 1 with "New wound check", back and X', (tester) async {
    await _pumpHost(tester, repo);
    expect(find.byType(UploadMainScreen), findsOneWidget);
    expect(find.widgetWithText(AppTopBar, 'New wound check'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    expect(_close(), findsOneWidget);
  });

  testWidgets('X before a photo closes straight away and returns to the tab', (tester) async {
    await _pumpHost(tester, repo);
    await tester.tap(_close());
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
    expect(find.byType(UploadMainScreen), findsNothing);
    expect(find.text('Home tab'), findsOneWidget);
  });

  testWidgets('back on Step 1 also returns to the tab', (tester) async {
    await _pumpHost(tester, repo);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Home tab'), findsOneWidget);
    expect(find.byType(UploadMainScreen), findsNothing);
  });

  group('after a photo is chosen', () {
    Future<void> choosePhoto(WidgetTester tester) async {
      final bloc = BlocProvider.of<UploadBloc>(tester.element(find.byType(UploadMainScreen)));
      bloc.add(UploadImageCaptured(File('test/fixtures/none.jpg')));
      await tester.pump();
    }

    testWidgets('X asks first; "Keep editing" stays in the flow', (tester) async {
      await _pumpHost(tester, repo);
      await choosePhoto(tester);
      await tester.tap(_close());
      await tester.pumpAndSettle();

      final dialog = tester.widget<AppDialog>(find.byType(AppDialog));
      expect(dialog.tone, AppDialogTone.destructive);
      expect(dialog.title, 'Discard this wound check?');
      expect(
        tester.widget<AppButton>(find.widgetWithText(AppButton, 'Discard')).variant,
        AppButtonVariant.destructive,
      );

      await tester.tap(find.widgetWithText(AppButton, 'Keep editing'));
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsNothing);
      expect(find.byType(UploadMainScreen), findsOneWidget);
    });

    testWidgets('"Discard" closes the whole flow', (tester) async {
      await _pumpHost(tester, repo);
      await choosePhoto(tester);
      await tester.tap(_close());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'Discard'));
      await tester.pumpAndSettle();
      expect(find.byType(UploadMainScreen), findsNothing);
      expect(find.text('Home tab'), findsOneWidget);
    });

    testWidgets('X from a later step closes every step', (tester) async {
      await _pumpHost(tester, repo);
      await choosePhoto(tester);
      // A later step pushed on top, as Reference / BoundingBox are.
      final uploadBloc = BlocProvider.of<UploadBloc>(tester.element(find.byType(UploadMainScreen)));
      Navigator.of(tester.element(find.byType(UploadMainScreen))).push(
        MaterialPageRoute<void>(
          builder: (_) => BlocProvider.value(
            value: uploadBloc,
            child: const Scaffold(
              appBar: MyAppBar(title: 'Mark Wound Regions', actions: [UploadCloseButton()]),
              body: Text('step 3'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('step 3'), findsOneWidget);

      await tester.tap(_close());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'Discard'));
      await tester.pumpAndSettle();
      expect(find.text('step 3'), findsNothing);
      expect(find.byType(UploadMainScreen), findsNothing);
      expect(find.text('Home tab'), findsOneWidget);
    });
  });

  test('the X keeps MyAppBar at 57px (measurement geometry, §7)', () {
    const bar = MyAppBar(title: 'Mark Wound Regions', actions: [UploadCloseButton()]);
    expect(bar.preferredSize.height, kToolbarHeight + 1);
  });
}
