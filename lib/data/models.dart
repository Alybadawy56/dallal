import 'package:flutter/material.dart';

/// The six launch sectors (see DESIGN.md section 3).
enum Sector {
  cars('السيارات المستعملة', Icons.directions_car, 10),
  realEstate('العقار والإيجار', Icons.home_work, 15),
  investment('فرص الاستثمار', Icons.trending_up, 15),
  b2b('طلبات الشركات', Icons.inventory_2, 10),
  buyForMe('اشترِ لي', Icons.shopping_bag, 5),
  equipment('تأجير المعدات', Icons.construction, 5, listingsEnabled: true),
  agriculture('المحاصيل الزراعية', Icons.agriculture, 5, listingsEnabled: true);

  const Sector(
    this.nameAr,
    this.icon,
    this.offerFeeSar, {
    this.listingsEnabled = false,
  });
  final String nameAr;
  final IconData icon;

  /// Fee the seller pays to unlock the buyer's contact (DESIGN.md 10.1).
  final int offerFeeSar;

  /// The «اعرض» section launches with equipment and agriculture only.
  final bool listingsEnabled;

  /// Verification a seller needs before listing or offering in this sector.
  Set<Verification> get requiredVerifications => switch (this) {
    Sector.realEstate => {Verification.identity, Verification.falLicense},
    Sector.cars || Sector.investment => {Verification.identity},
    _ => const {},
  };
}

enum Verification {
  identity('الهوية / نفاذ'),
  commercialRegister('السجل التجاري'),
  falLicense('رخصة فال'),
  maroof('معروف');

  const Verification(this.labelAr);
  final String labelAr;
}

enum RequestStatus { open, matched, completed }

class Seller {
  const Seller({
    required this.id,
    required this.name,
    required this.city,
    required this.verifications,
    required this.completedDeals,
    required this.acceptedDeals,
    required this.avgResponseHours,
    required this.phone,
    this.subscribed = false,
  });

  final String id;
  final String name;
  final String city;
  final Set<Verification> verifications;
  final int completedDeals;
  final int acceptedDeals;
  final double avgResponseHours;

  /// Never shown in the UI directly; revealed only through the store's
  /// contact gate (on the server: get_contact()).
  final String phone;

  /// Active monthly plan: contact unlocks are included.
  final bool subscribed;

  bool canWorkIn(Sector sector) =>
      verifications.containsAll(sector.requiredVerifications);

  Seller copyWith({int? completedDeals, int? acceptedDeals}) => Seller(
    id: id,
    name: name,
    city: city,
    verifications: verifications,
    completedDeals: completedDeals ?? this.completedDeals,
    acceptedDeals: acceptedDeals ?? this.acceptedDeals,
    avgResponseHours: avgResponseHours,
    phone: phone,
    subscribed: subscribed,
  );
}

/// A review is only created for a completed deal (one per deal).
class Review {
  const Review({
    required this.id,
    required this.dealRequestId,
    required this.sellerId,
    required this.reviewerName,
    required this.quality,
    required this.accuracy,
    required this.punctuality,
    required this.conduct,
    required this.comment,
    required this.createdAt,
    this.sellerReply,
  });

  final String id;
  final String dealRequestId;
  final String sellerId;
  final String reviewerName;
  final int quality; // جودة المنتج/الخدمة
  final int accuracy; // مطابقة الوصف
  final int punctuality; // الالتزام بالموعد
  final int conduct; // التعامل
  final String comment;
  final DateTime createdAt;
  final String? sellerReply;

  double get average => (quality + accuracy + punctuality + conduct) / 4;
}

class BuyRequest {
  const BuyRequest({
    required this.id,
    required this.sector,
    required this.title,
    required this.specs,
    required this.budgetMin,
    required this.budgetMax,
    required this.city,
    required this.createdAt,
    this.status = RequestStatus.open,
    this.isGroup = false,
    this.groupCount = 1,
    this.acceptedOfferId,
    this.reviewed = false,
    this.mine = false,
  });

  final String id;
  final Sector sector;
  final String title;
  final String specs;
  final int budgetMin;
  final int budgetMax;
  final String city;
  final DateTime createdAt;
  final RequestStatus status;
  final bool isGroup;
  final int groupCount;
  final String? acceptedOfferId;
  final bool reviewed;
  final bool mine;

  BuyRequest copyWith({
    RequestStatus? status,
    String? acceptedOfferId,
    bool? reviewed,
  }) => BuyRequest(
    id: id,
    sector: sector,
    title: title,
    specs: specs,
    budgetMin: budgetMin,
    budgetMax: budgetMax,
    city: city,
    createdAt: createdAt,
    status: status ?? this.status,
    isGroup: isGroup,
    groupCount: groupCount,
    acceptedOfferId: acceptedOfferId ?? this.acceptedOfferId,
    reviewed: reviewed ?? this.reviewed,
    mine: mine,
  );
}

/// A starting point for the create-request form ("أبي زيّه").
class RequestDraft {
  const RequestDraft({
    required this.sector,
    this.title = '',
    this.specs = '',
    this.budgetMax,
  });
  final Sector sector;
  final String title;
  final String specs;
  final int? budgetMax;
}

enum ListingStatus { active, expired, sold }

/// A seller's ready item in the «اعرض» section (DESIGN.md section 9).
class Listing {
  const Listing({
    required this.id,
    required this.sellerId,
    required this.sector,
    required this.title,
    required this.specs,
    required this.price,
    required this.negotiable,
    required this.city,
    required this.createdAt,
    required this.expiresAt,
    this.sold = false,
  });

  static const lifetime = Duration(days: 30);

  final String id;
  final String sellerId;
  final Sector sector;
  final String title;
  final String specs;
  final int price;
  final bool negotiable;
  final String city;
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool sold;

  ListingStatus statusAt(DateTime now) => sold
      ? ListingStatus.sold
      : now.isAfter(expiresAt)
      ? ListingStatus.expired
      : ListingStatus.active;

  Listing copyWith({DateTime? expiresAt, bool? sold, int? price}) => Listing(
    id: id,
    sellerId: sellerId,
    sector: sector,
    title: title,
    specs: specs,
    price: price ?? this.price,
    negotiable: negotiable,
    city: city,
    createdAt: createdAt,
    expiresAt: expiresAt ?? this.expiresAt,
    sold: sold ?? this.sold,
  );
}

enum BidStatus { pending, accepted, rejected, countered }

/// السَّوْم: a buyer's price on a listing; the seller may counter.
class Bid {
  const Bid({
    required this.id,
    required this.listingId,
    required this.amount,
    required this.round,
    required this.status,
    this.counterAmount,
  });

  static const maxRounds = 3;

  final String id;
  final String listingId;
  final int amount;
  final int round;
  final BidStatus status;
  final int? counterAmount;

  Bid copyWith({BidStatus? status, int? counterAmount}) => Bid(
    id: id,
    listingId: listingId,
    amount: amount,
    round: round,
    status: status ?? this.status,
    counterAmount: counterAmount ?? this.counterAmount,
  );
}

/// A listing that matches one of the buyer's open requests.
class MatchNotice {
  const MatchNotice(this.requestId, this.listingId, this.score);
  final String requestId;
  final String listingId;
  final int score;
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.requestId,
    required this.fromBuyer,
    required this.text,
    required this.flagged,
    required this.createdAt,
  });
  final String id;
  final String requestId;
  final bool fromBuyer;

  /// Stored text, already filtered: contact details are masked.
  final String text;
  final bool flagged;
  final DateTime createdAt;
}

class Offer {
  const Offer({
    required this.id,
    required this.requestId,
    required this.sellerId,
    required this.price,
    required this.notes,
    required this.createdAt,
  });

  final String id;
  final String requestId;
  final String sellerId;
  final int price;
  final String notes;
  final DateTime createdAt;
}
