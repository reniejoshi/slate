import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planner/main.dart';

void main() {
  const mainContent = ValueKey('mainContent');
  const sidebar = ValueKey('sidebar');

  testWidgets('sidebar animates and main content stays centered', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    final Finder placeholder = find.descendant(
      of: find.byKey(mainContent),
      matching: find.text('Inbox'),
    );

    // Sidebar is open by default (268px) plus a 1px divider.
    expect(tester.getSize(find.byKey(sidebar)).width, 268);
    expect(placeholder, findsOneWidget);
    expect(
      tester.getCenter(find.byKey(mainContent)).dx,
      closeTo((268 + 800) / 2, 0.5),
    );
    expect(
      tester.getCenter(placeholder).dx,
      tester.getCenter(find.byKey(mainContent)).dx,
    );

    // Closing animates the width down rather than snapping.
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    final double midClose = tester.getSize(find.byKey(sidebar)).width;
    expect(midClose, greaterThan(0));
    expect(midClose, lessThan(268));

    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(sidebar)).width, 0);
    expect(
      tester.getCenter(find.byKey(mainContent)).dx,
      closeTo((0 + 800) / 2, 0.5),
    );

    // Re-opening animates back to the full width.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    final double midOpen = tester.getSize(find.byKey(sidebar)).width;
    expect(midOpen, greaterThan(0));
    expect(midOpen, lessThan(268));

    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(sidebar)).width, 268);
    expect(
      tester.getCenter(find.byKey(mainContent)).dx,
      closeTo((268 + 800) / 2, 0.5),
    );
  });

  testWidgets('tapping a sidebar item does not close the sidebar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.widgetWithText(ListTile, 'Project #2'));
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byKey(sidebar)).width, 268);
    expect(
      find.descendant(
        of: find.byKey(mainContent),
        matching: find.text('Project #2'),
      ),
      findsOneWidget,
    );
  });
}
