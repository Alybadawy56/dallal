import 'package:dallal/core/router.dart';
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

  testWidgets('bid on a listing, seller accepts, pays, chat masks phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: DallalApp()));
    appRouter.go('/'); // the router is global; the previous test moved it
    await tester.pumpAndSettle();

    // Match banner for the seeded generator request.
    expect(find.textContaining('عرض يطابق طلبك'), findsWidgets);

    // Buyer bids on the generator listing.
    await tester.tap(find.text('السوق'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مولد ديزل للإيجار 20 كيلو واط'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سُم على السعر'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '400');
    await tester.tap(find.text('إرسال'));
    await tester.pumpAndSettle();
    expect(find.textContaining('بانتظار رد البائع'), findsOneWidget);

    // Switch to seller and accept.
    appRouter.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('مشتري'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مولد ديزل للإيجار 20 كيلو واط'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('قبول'));
    await tester.pumpAndSettle();

    // Deal page: seller pays the unlock fee, then sees the buyer's phone.
    expect(find.textContaining('افتح التواصل'), findsWidgets);
    await tester.tap(find.textContaining('وافتح التواصل'));
    await tester.pumpAndSettle();
    expect(find.textContaining('جوال المشتري'), findsOneWidget);

    // Chat masks a phone number.
    await tester.tap(find.text('المحادثة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'كلمني 0551234567');
    // Submit from the keyboard: the payment snackbar may cover the button.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.textContaining('0551234567'), findsNothing);
    expect(find.text('أُخفيت بيانات تواصل'), findsOneWidget);
  });
}
