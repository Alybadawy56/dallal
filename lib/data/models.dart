import 'package:flutter/material.dart';

/// The six launch sectors (see DESIGN.md section 3).
enum Sector {
  cars('السيارات المستعملة', Icons.directions_car, 10),
  realEstate('العقار والإيجار', Icons.home_work, 15),
  investment('فرص الاستثمار', Icons.trending_up, 15),
  b2b('طلبات الشركات', Icons.inventory_2, 10),
  buyForMe('اشترِ لي', Icons.shopping_bag, 5),
  equipment('تأجير المعدات', Icons.construction, 5);

  const Sector(this.nameAr, this.icon, this.offerFeeSar);
  final String nameAr;
  final IconData icon;
  final int offerFeeSar;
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
  });

  final String id;
  final String name;
  final String city;
  final Set<Verification> verifications;
  final int completedDeals;
  final int acceptedDeals;
  final double avgResponseHours;

  Seller copyWith({int? completedDeals, int? acceptedDeals}) => Seller(
        id: id,
        name: name,
        city: city,
        verifications: verifications,
        completedDeals: completedDeals ?? this.completedDeals,
        acceptedDeals: acceptedDeals ?? this.acceptedDeals,
        avgResponseHours: avgResponseHours,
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
  }) =>
      BuyRequest(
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
