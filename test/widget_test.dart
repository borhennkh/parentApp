import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:project_parent1/main.dart';

void main() {
  testWidgets('Login screen loads correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const ParentGuideApp());

    expect(find.text('Parent Guide'), findsOneWidget);
    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
  });

  testWidgets('Navigate to register screen', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ParentGuideApp());
    await tester.pumpAndSettle();

    // Tap "Create an account"
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    // Verify register screen
    expect(find.text('Parent Registration'), findsOneWidget);
  });
}
