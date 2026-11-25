import 'package:dallal/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('accept offer, complete deal, then review', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: DallalApp()));
    await tester.pumpAndSettle();
    expect(find.text('دَلّال'), findsOneWidget);

    // My requests tab -> seeded request r1.
    await tester.tap(find.text('طلباتي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('كامري 2019 نظيفة'));
    await tester.pumpAndSettle();
    expect(find.text('العروض (2)'), findsOneWidget);

    await tester.tap(find.text('اختر هذا العرض').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد إتمام الصفقة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('قيّم البائع'));
    await tester.pumpAndSettle();

    // Five stars on every axis: the 5th empty star always belongs to the
    // first row that is still unrated.
    for (var row = 0; row < 4; row++) {
      await tester.tap(find.byIcon(Icons.star_border).at(4));
      await tester.pump();
    }
    await tester.tap(find.text('إرسال التقييم'));
    await tester.pumpAndSettle();
    expect(find.text('✅ شكراً، تم إرسال تقييمك'), findsOneWidget);
  });
}
