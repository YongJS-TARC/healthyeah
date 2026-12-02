import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:healthyeah/main.dart'; // Assumes your project name in pubspec.yaml is 'healthyeah'

void main() {
  testWidgets('Welcome Screen smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame using the correct class name.
    await tester.pumpWidget(const HealthYeahApp());

    // Verify that the Welcome Screen loads by checking for specific buttons.
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Create New Account'), findsOneWidget);

    // Verify that the old counter app elements are NOT there
    expect(find.text('0'), findsNothing);
    expect(find.byIcon(Icons.add), findsNothing);
  });
}