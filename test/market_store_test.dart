import 'package:dallal/core/trust.dart';
import 'package:dallal/data/market_store.dart';
import 'package:dallal/data/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ProviderContainer c;
  MarketStore store() => c.read(marketProvider.notifier);
  MarketState state() => c.read(marketProvider);

  setUp(() => c = ProviderContainer());
  tearDown(() => c.dispose());

  group('contact gate', () {
    test('closed until the buyer accepts an offer', () {
      expect(state().contactOpen('r1'), isFalse);
      expect(state().sellerPhoneFor('r1'), isNull);
    });

    test('unsubscribed seller must pay after acceptance', () {
      store().acceptOffer('r1', 'o2'); // s3, no plan
      expect(state().contactOpen('r1'), isFalse);
      expect(state().buyerPhoneFor('r1', 's3'), isNull);

      expect(store().unlockContact('r1', 's3'), isTrue);
      expect(state().contactOpen('r1'), isTrue);
      expect(state().buyerPhoneFor('r1', 's3'), isNotNull);
      expect(state().sellerPhoneFor('r1'), '0551110003');
      expect(state().paymentsSar, Sector.cars.offerFeeSar);

      store().unlockContact('r1', 's3'); // paying twice is not charged
      expect(state().paymentsSar, Sector.cars.offerFeeSar);
    });

    test('subscribed seller opens without paying', () {
      store().acceptOffer('r1', 'o1'); // s1 has a plan
      expect(state().contactOpen('r1'), isTrue);
      expect(state().paymentsSar, 0);
    });

    test('a seller who was not chosen cannot unlock or see the buyer', () {
      store().acceptOffer('r1', 'o1');
      expect(store().unlockContact('r1', 's3'), isFalse);
      expect(state().buyerPhoneFor('r1', 's3'), isNull);
    });
  });

  group('offers', () {
    test('seller offers once on an open request in a permitted sector', () {
      final id = store().sendOffer(
        requestId: 'r3',
        sellerId: 's3',
        price: 45000,
        notes: 'كلمني 0551234567',
      );
      expect(id, isNotNull);
      expect(
        state().offers.firstWhere((o) => o.id == id).notes,
        isNot(contains('0551234567')),
      );
      expect(
        store().sendOffer(
          requestId: 'r3',
          sellerId: 's3',
          price: 44000,
          notes: '',
        ),
        isNull,
        reason: 'second offer',
      );
    });

    test('real estate needs a Fal license', () {
      expect(
        store().sendOffer(
          requestId: 'r2',
          sellerId: 's3',
          price: 20000,
          notes: '',
        ),
        isNull,
      );
      expect(
        store().sendOffer(
          requestId: 'r2',
          sellerId: 's1',
          price: 20000,
          notes: '',
        ),
        isNull,
        reason: 's1 has no fal license either',
      );
    });

    test('no offers after the buyer chose one', () {
      store().acceptOffer('r1', 'o1');
      expect(
        store().sendOffer(
          requestId: 'r1',
          sellerId: 's4',
          price: 60000,
          notes: '',
        ),
        isNull,
      );
    });
  });

  group('chat', () {
    test('no chat before an offer is accepted', () {
      expect(store().sendMessage('r1', fromBuyer: true, text: 'مرحبا'), isNull);
    });

    test('masks phones and escalates sanctions', () {
      store().acceptOffer('r1', 'o2');
      final r = store().sendMessage(
        'r1',
        fromBuyer: false,
        text: 'كلمني 0551234567',
      );
      expect(r!.flagged, isTrue);
      expect(state().chatFor('r1').single.text, isNot(contains('0551234567')));
      expect(store().sanctionOf('s3'), Sanction.warning);

      for (var i = 0; i < 4; i++) {
        store().sendMessage('r1', fromBuyer: false, text: 'واتس 0551234567');
      }
      expect(store().sanctionOf('s3'), Sanction.suspended);
      expect(
        store().sendMessage('r1', fromBuyer: false, text: 'مرحبا'),
        isNull,
      );
      expect(
        store().sendMessage('r1', fromBuyer: true, text: 'مرحبا'),
        isNotNull,
      );
    });
  });

  group('listings', () {
    test('seeded generator listing matches the generator request', () {
      expect(
        state().notices.any((n) => n.requestId == 'r4' && n.listingId == 'l1'),
        isTrue,
      );
    });

    test('closed sectors and missing verification are refused', () {
      expect(
        store().addListing(
          sellerId: 's3',
          sector: Sector.cars,
          title: 'x',
          specs: 'y',
          price: 1,
          negotiable: false,
          city: 'نجران',
        ),
        isNull,
      );
    });

    test('contact details in a listing are masked', () {
      final id = store().addListing(
        sellerId: 's3',
        sector: Sector.equipment,
        title: 'خلاطة اسمنت',
        specs: 'للتواصل 0551234567',
        price: 200,
        negotiable: true,
        city: 'نجران',
      )!;
      expect(state().listing(id).specs, isNot(contains('0551234567')));
    });

    test('new request gets matched against active listings', () {
      store().addRequest(
        sector: Sector.agriculture,
        title: 'رمان نجراني',
        specs: 'كرتون رمان طائفي حجز الموسم',
        budgetMin: 30,
        budgetMax: 50,
        city: 'نجران',
        isGroup: false,
      );
      expect(state().notices.any((n) => n.listingId == 'l2'), isTrue);
    });
  });

  group('bids', () {
    test('max three rounds, one pending at a time', () {
      final b1 = store().placeBid('l1', 300)!;
      expect(store().placeBid('l1', 320), isNull, reason: 'pending');
      store().rejectBid(b1);
      final b2 = store().placeBid('l1', 350)!;
      store().counterBid(b2, 420);
      store().placeBid('l1', 380);
      expect(store().placeBid('l1', 400), isNull, reason: '3 rounds used');
    });

    test('non-negotiable listing refuses bids', () {
      expect(store().placeBid('l3', 500), isNull);
    });

    test('agreeing a counter creates a matched deal at that price', () {
      final b = store().placeBid('l1', 350)!;
      store().counterBid(b, 420);
      final reqId = store().agreeBid(b)!;
      final req = state().request(reqId);
      expect(req.status, RequestStatus.matched);
      expect(state().acceptedOffer(reqId)!.price, 420);
      expect(state().listing('l1').sold, isTrue);
      expect(store().placeBid('l1', 400), isNull);
    });
  });
}
