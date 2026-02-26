import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_live_test/main.dart';

void main() {
  testWidgets('Home page renders basic controls', (WidgetTester tester) async {
    await tester.pumpWidget(
      YouTubeSampleApp(
        home: YouTubeHomePage(
          playerBuilder: (Object? _) => const SizedBox(height: 0),
        ),
      ),
    );

    expect(find.text('YouTube Live / VOD Player'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('유튜브 앱으로 열기'), findsOneWidget);
    expect(find.text('Samples'), findsOneWidget);
  });
}
