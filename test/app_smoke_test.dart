import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toolboxlog/data/register_repository.dart';
import 'package:toolboxlog/data/register_store.dart';
import 'package:toolboxlog/domain/incident_rules.dart';
import 'package:toolboxlog/domain/register.dart';
import 'package:toolboxlog/main.dart';

/// A store backed by an in-memory copy of the device storage, so the save path
/// is the real one.
Future<RegisterStore> freshStore() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  return RegisterStore(RegisterRepository(prefs));
}

/// Seeds one of every kind of entry, with one incident deliberately overdue, so
/// every screen and every list branch actually renders something.
Future<void> seedEverything(RegisterStore store) async {
  final longAgo = DateTime(2026, 1, 1, 8, 0);
  final rule = store.register.params.ruleFor(
    Jurisdiction.india,
    IncidentCategory.dangerousOccurrence,
  );
  await store.setProjectName('Tower B');
  await store.add(workerEvent(workerId: 'w1', name: 'Ramu', trade: 'Mason'));
  await store.add(workerEvent(workerId: 'w2', name: 'Nena', trade: 'Helper'));
  await store.add(
    toolboxTalkEvent(
      heldOn: longAgo,
      topic: 'Working at height',
      conductedBy: 'Officer K',
      attendeeIds: ['w1', 'w2'],
      evidenceNote: 'thumbprint sheet filed',
    ),
  );
  await store.add(
    ppeIssueEvent(
      workerId: 'w1',
      item: 'Hard hat',
      quantity: 3,
      issuedOn: longAgo,
    ),
  );
  await store.add(
    inductionEvent(
      workerId: 'w2',
      inductedOn: longAgo,
      conductedBy: 'Officer K',
    ),
  );
  await store.add(
    nearMissEvent(
      occurredAt: longAgo,
      description: 'Plank nearly fell',
      location: 'Bay 2',
    ),
  );
  await store.add(
    incidentEvent(
      occurredAt: longAgo, // well past the 12h deadline => OVERDUE
      category: IncidentCategory.dangerousOccurrence,
      description: 'Crane swung near a live line',
      jurisdiction: Jurisdiction.india,
      ruleSnapshot: rule,
    ),
  );
}

Future<void> openEveryTab(WidgetTester tester) async {
  for (final icon in [
    Icons.people_outline,
    Icons.warning_amber_outlined,
    Icons.description_outlined,
    Icons.settings_outlined,
    Icons.dashboard_outlined, // back to the start
  ]) {
    await tester.tap(find.byIcon(icon));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets(
    'every screen opens with no overflow, phone size and large text',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final store = await freshStore();
      await seedEverything(store);
      await tester.pumpWidget(ToolboxLogApp(store: store));
      await tester.pumpAndSettle();

      expect(find.text('Tower B'), findsOneWidget);
      await openEveryTab(tester);

      // Again at a large accessibility text size; an overflow throws and fails.
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(ToolboxLogApp(store: store));
      await tester.pumpAndSettle();
      await openEveryTab(tester);
    },
  );

  testWidgets('the overdue incident is shown loudly, not hidden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await freshStore();
    await seedEverything(store);
    await tester.pumpWidget(ToolboxLogApp(store: store));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.warning_amber_outlined));
    await tester.pumpAndSettle();
    expect(find.text('OVERDUE'), findsWidgets);
    expect(find.text('Record a report'), findsOneWidget);
  });

  testWidgets('adding a worker through the UI reaches the register', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = await freshStore();
    await tester.pumpWidget(ToolboxLogApp(store: store));
    await tester.pumpAndSettle();

    // Empty register must not read as a safe site.
    expect(find.textContaining('not evidence of a safe site'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.people_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a worker'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Ramu');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Add worker'));
    await tester.pumpAndSettle();

    expect(store.register.replay(DateTime.now()).workers.single.name, 'Ramu');
    expect(find.text('Ramu'), findsOneWidget);
  });

  test(
    'the register survives a restart (save then reload the same storage)',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final store = RegisterStore(RegisterRepository(prefs));
      await store.add(workerEvent(workerId: 'w1', name: 'Ramu'));
      await store.add(
        incidentEvent(
          occurredAt: DateTime(2026, 6, 1, 8, 0),
          category: IncidentCategory.death,
          description: 'Fall',
          jurisdiction: Jurisdiction.india,
          ruleSnapshot: store.register.params.ruleFor(
            Jurisdiction.india,
            IncidentCategory.death,
          ),
        ),
      );

      // A brand-new store over the same storage sees the saved register, intact.
      final reopened = RegisterStore(RegisterRepository(prefs));
      expect(reopened.register.entries, hasLength(2));
      expect(reopened.register.verify().intact, isTrue);
      expect(
        reopened.register.replay(DateTime.now()).incidents.single.category,
        IncidentCategory.death,
      );
    },
  );
}
