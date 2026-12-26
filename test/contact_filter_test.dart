import 'package:dallal/core/contact_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectPhone(String input) {
    final r = filterContacts(input);
    expect(r.kinds, contains(ContactKind.phone), reason: input);
    expect(r.text, isNot(contains(RegExp(r'\d{4}'))), reason: r.text);
  }

  void expectClean(String input) {
    final r = filterContacts(input);
    expect(r.flagged, isFalse, reason: '$input -> ${r.kinds}');
    expect(r.text, input);
  }

  group('phones', () {
    test('plain', () => expectPhone('كلمني على 0551234567'));
    test('international', () => expectPhone('+966 55 123 4567'));
    test('spaced', () => expectPhone('05 51 23 45 67'));
    test('dashed', () => expectPhone('055-123-4567'));
    test('glued to text', () => expectPhone('رقمي:0551234567'));
    test('Arabic-Indic digits', () => expectPhone('٠٥٥١٢٣٤٥٦٧'));
    test('spoken Arabic', () {
      final r = filterContacts(
        'صفر خمسة خمسة واحد اثنين ثلاثة اربعة خمسة ستة سبعة تمام',
      );
      expect(r.kinds, {ContactKind.phone});
      expect(r.text, '$mask تمام');
    });
    test('spoken with و', () => expectPhone('صفر خمسة وخمسة 1234567'));
    test('landline', () => expectPhone('0175221234'));
  });

  group('not phones', () {
    test('price', () => expectClean('السعر 66000 ريال قابل للتفاوض'));
    test('year and mileage', () => expectClean('موديل 2019 ممشى 120000 كم'));
    test('big price with commas', () => expectClean('السعر 1,500,000 ريال'));
    test('normal words', () => expectClean('السيارة ممتازة وخمس ركاب'));
  });

  group('links and handles', () {
    test('url', () {
      final r = filterContacts('شوف https://example.com/car');
      expect(r.kinds, {ContactKind.link});
      expect(r.text, 'شوف $mask');
    });
    test(
      'wa.me',
      () => expect(filterContacts('wa.me/966551234567').flagged, isTrue),
    );
    test('email', () {
      final r = filterContacts('راسلني ali@gmail.com');
      expect(r.kinds, contains(ContactKind.email));
      expect(r.text, isNot(contains('gmail')));
    });
    test('snap handle', () {
      final r = filterContacts('ضيفني سناب: ali_najran');
      expect(r.kinds, {ContactKind.handle});
      expect(r.text, isNot(contains('ali_najran')));
    });
    test('@handle', () {
      expect(filterContacts('حسابي @dallal_seller').kinds, {
        ContactKind.handle,
      });
    });
  });
}
