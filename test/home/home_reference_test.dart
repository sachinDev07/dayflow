import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:dayflow/app/app.dart';
import 'package:dayflow/core/utils/local_date.dart';
import 'package:dayflow/features/home/presentation/daily_progress.dart';
import 'package:dayflow/features/home/presentation/home_date_selector.dart';
import 'package:dayflow/core/widgets/dayflow_task_empty_state.dart';
import 'package:dayflow/features/settings/domain/category_entity.dart';
import 'package:dayflow/features/tasks/application/task_providers.dart';
import 'package:dayflow/features/tasks/domain/task_entity.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const exportPreviews = bool.fromEnvironment('DAYFLOW_EXPORT_PREVIEWS');

class _PreviewBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

void main() {
  if (exportPreviews) {
    _PreviewBinding();
  } else {
    TestWidgetsFlutterBinding.ensureInitialized();
  }
  final date = LocalDate(2026, 11, 25);
  final tasks = <TaskEntity>[
    TaskEntity(
      id: 'proposal',
      title: 'Finish project proposal',
      scheduledDate: date,
      isCompleted: false,
      priority: TaskPriority.high,
      createdAt: 1,
      updatedAt: 1,
    ),
    TaskEntity(
      id: 'standup',
      title: 'Team standup meeting',
      scheduledDate: date,
      isCompleted: false,
      categoryId: 'work',
      createdAt: 2,
      updatedAt: 2,
    ),
    TaskEntity(
      id: 'groceries',
      title: 'Buy groceries',
      scheduledDate: date,
      isCompleted: false,
      categoryId: 'personal',
      createdAt: 3,
      updatedAt: 3,
    ),
    TaskEntity(
      id: 'email',
      title: 'Check emails',
      scheduledDate: date,
      isCompleted: true,
      completedAt: DateTime(2026, 11, 25, 9).millisecondsSinceEpoch,
      createdAt: 4,
      updatedAt: DateTime(2026, 11, 25, 9).millisecondsSinceEpoch,
    ),
    TaskEntity(
      id: 'docs',
      title: 'Update documentation',
      scheduledDate: date,
      isCompleted: true,
      completedAt: DateTime(2026, 11, 25, 10, 15).millisecondsSinceEpoch,
      createdAt: 5,
      updatedAt: DateTime(2026, 11, 25, 10, 15).millisecondsSinceEpoch,
    ),
  ];

  setUpAll(() async {
    final font = FontLoader('PlusJakartaSans')
      ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Variable.ttf'));
    await font.load();
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in manifest.cast<Map<String, dynamic>>()) {
      if (family['family'] == 'PlusJakartaSans') continue;
      final loader = FontLoader(family['family'] as String);
      for (final font
          in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
    if (exportPreviews) {
      final emojiFile = File('C:/Windows/Fonts/seguiemj.ttf');
      if (await emojiFile.exists()) {
        final emoji = FontLoader('Segoe UI Emoji')
          ..addFont(emojiFile.readAsBytes().then(ByteData.sublistView));
        await emoji.load();
      }
    }
  });

  Future<void> render(
    WidgetTester tester, {
    required String name,
    bool populated = false,
    bool dark = false,
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 20);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 20);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final container = ProviderContainer(
      overrides: [
        currentTimeProvider.overrideWithValue(DateTime(2026, 11, 25, 9)),
        tasksOnDateProvider.overrideWith(
          (ref, date) => Stream.value(populated ? tasks : []),
        ),
        activeCategoriesProvider.overrideWith(
          (ref) => Stream.value([
            const CategoryEntity(
              id: 'work',
              name: 'Work',
              color: 0x7FB7FF,
              createdAt: 1,
              updatedAt: 1,
            ),
            const CategoryEntity(
              id: 'personal',
              name: 'Personal',
              color: 0x55CF88,
              createdAt: 1,
              updatedAt: 1,
            ),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: UncontrolledProviderScope(
          container: container,
          child: DayflowApp(themeMode: dark ? ThemeMode.dark : ThemeMode.light),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/images/dayflow_app_icon.png'),
        tester.element(find.byType(NavigationBar)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    if (exportPreviews) {
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final rendered = await boundary.toImage(pixelRatio: 2);
        final bytes = await rendered.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory('build/ui-review');
        await directory.create(recursive: true);
        await File('${directory.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        rendered.dispose();
      });
    }
  }

  testWidgets(
    'Normal phone displays the entire week and compact progress before task rows',
    (tester) async {
      await render(tester, name: 'home-populated', populated: true);
      for (var i = -2; i <= 4; i++) {
        final cell = find.byKey(ValueKey('day-${date.addDays(i)}'));
        final rect = tester.getRect(cell);
        expect(rect.left, greaterThanOrEqualTo(19));
        expect(rect.right, lessThanOrEqualTo(371));
        expect(rect.top, lessThan(240));
      }
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('Sun'), findsOneWidget);
      expect(
        tester.getRect(find.byType(DailyProgress)).height,
        lessThanOrEqualTo(115),
      );
      expect(
        tester.getTopLeft(find.text('Finish project proposal')).dy,
        lessThan(480),
      );
      expect(find.text('Completed (2)'), findsOneWidget);
      expect(find.text('Check emails'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);
      expect(find.text('2 of 5 tasks completed'), findsOneWidget);
    },
  );

  testWidgets(
    'Empty screen uses illustration and one primary add action without overlapping FAB',
    (tester) async {
      await render(tester, name: 'home-empty');
      expect(find.byType(DayflowTaskEmptyState), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byKey(const ValueKey('quick-add')), findsOneWidget);
      expect(
        tester.getBottomRight(find.byKey(const ValueKey('quick-add'))).dy,
        lessThan(740),
      );
      expect(find.text('0%'), findsOneWidget);
    },
  );

  testWidgets(
    'Dark populated screen keeps readable task badges and completion state',
    (tester) async {
      await render(tester, name: 'home-dark', populated: true, dark: true);
      expect(find.text('High'), findsOneWidget);
      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Personal'), findsOneWidget);
      expect(find.text('Check emails'), findsOneWidget);
    },
  );

  testWidgets('Seven dates wrap at 200% text without clipping or overflow', (
    tester,
  ) async {
    await render(
      tester,
      name: 'home-large-text',
      populated: true,
      size: const Size(320, 568),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(HomeDateSelector), findsOneWidget);
    final monday = tester.getRect(
      find.byKey(ValueKey('day-${date.addDays(-2)}')),
    );
    final sunday = tester.getRect(
      find.byKey(ValueKey('day-${date.addDays(4)}')),
    );
    expect(sunday.top, greaterThan(monday.top));
    expect(sunday.right, lessThanOrEqualTo(301));
  });

  testWidgets(
    'Week swipe changes dates and Today returns to the current week',
    (tester) async {
      await render(tester, name: 'home-week-navigation');
      await tester.fling(
        find.byKey(ValueKey('day-$date')),
        const Offset(-250, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('day-${date.addDays(7)}')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('return-today')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('day-$date')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
