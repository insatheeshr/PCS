import 'package:flutter/material.dart';

class User {
  User({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.mustChangePassword,
    required this.language,
    required this.serviceIds,
    this.mobile,
    this.email,
    this.isActive = true,
  });

  final int id;
  final bool isActive;
  final String? mobile;
  final String? email;
  final String username;
  final String fullName;
  final String role;
  final bool mustChangePassword;
  final String language;
  final List<int> serviceIds;

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id'] as int,
        username: j['username'] as String,
        fullName: (j['full_name'] ?? '') as String,
        role: j['role'] as String,
        mustChangePassword: (j['must_change_password'] ?? false) as bool,
        language: (j['language'] ?? 'en') as String,
        serviceIds: ((j['service_ids'] ?? []) as List).map((e) => e as int).toList(),
        mobile: j['mobile'] as String?,
        email: j['email'] as String?,
        isActive: (j['is_active'] ?? true) as bool,
      );
}

class Service {
  Service({
    required this.id,
    required this.name,
    required this.colorHex,
    required this.isActive,
    required this.cardFields,
    required this.extraFields,
    this.billingType = 'postpaid',
    this.renewalUrl,
  });

  final int id;
  final String name;
  final String colorHex;
  final bool isActive;
  final List<String> cardFields;
  final List<String> extraFields;
  final String billingType; // 'prepaid' | 'postpaid'
  final String? renewalUrl;

  bool get isPrepaid => billingType == 'prepaid';

  Color get color => colorFromHex(colorHex);

  factory Service.fromJson(Map<String, dynamic> j) => Service(
        id: j['id'] as int,
        name: j['name'] as String,
        colorHex: (j['color'] ?? '#185FA5') as String,
        isActive: (j['is_active'] ?? true) as bool,
        cardFields: ((j['card_fields'] ?? []) as List).map((e) => e.toString()).toList(),
        extraFields: ((j['extra_fields'] ?? []) as List).map((e) => e.toString()).toList(),
        billingType: (j['billing_type'] ?? 'postpaid') as String,
        renewalUrl: j['renewal_url'] as String?,
      );
}

Color colorFromHex(String hex) {
  try {
    final h = hex.replaceFirst('#', '');
    return Color(int.parse('FF$h', radix: 16));
  } catch (_) {
    return const Color(0xFF185FA5);
  }
}

class Customer {
  Customer({
    required this.id,
    required this.serviceId,
    required this.name,
    required this.ispUserId,
    required this.hasPassword,
    required this.installationStatus,
    required this.locationMissing,
    this.installDate,
    this.nickname,
    this.password,
    this.plan,
    this.planType,
    this.ponId,
    this.mobile,
    this.email,
    this.address,
    this.mac,
    this.deviceOwnedBy,
    this.status,
    this.latitude,
    this.longitude,
    this.warnings = const [],
    this.custom = const {},
    this.activationDate,
    this.expiryDate,
    this.daysLeft,
    this.expirySyncedAt,
    this.renewalNote,
    this.renewalNoteAt,
    this.renewalNoteBy,
  });

  final String? activationDate; // YYYY-MM-DD
  final String? expiryDate; // YYYY-MM-DD
  final int? daysLeft; // negative when expired
  final String? expirySyncedAt;
  final String? renewalNote;
  final String? renewalNoteAt;
  final String? renewalNoteBy;

  final int id;
  final int serviceId;
  final String name;
  final String? nickname;
  final String ispUserId;
  final bool hasPassword;
  final String? password;
  final String? installDate;
  final int? plan;
  final String? planType;
  final String? ponId;
  final String? mobile;
  final String? email;
  final String? address;
  final String? mac;
  final String? deviceOwnedBy;
  final String? status;
  final bool installationStatus;
  final double? latitude;
  final double? longitude;
  final bool locationMissing;
  final List<String> warnings;
  final Map<String, dynamic> custom;

  bool get hasLocation => latitude != null && longitude != null;

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        id: j['id'] as int,
        serviceId: j['service_id'] as int,
        name: (j['name'] ?? '') as String,
        nickname: j['nickname'] as String?,
        ispUserId: (j['isp_user_id'] ?? '') as String,
        hasPassword: (j['has_password'] ?? false) as bool,
        password: j['password'] as String?,
        installDate: j['install_date'] as String?,
        plan: (j['plan'] as num?)?.toInt(),
        planType: j['plan_type'] as String?,
        ponId: j['pon_id'] as String?,
        mobile: j['mobile'] as String?,
        email: j['email'] as String?,
        address: j['address'] as String?,
        mac: j['mac'] as String?,
        deviceOwnedBy: j['device_owned_by'] as String?,
        status: j['status'] as String?,
        installationStatus: (j['installation_status'] ?? false) as bool,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        locationMissing: (j['location_missing'] ?? false) as bool,
        warnings: ((j['import_warnings'] ?? []) as List)
            .map((w) => (w is Map ? (w['message'] ?? w['code'] ?? '') : w).toString())
            .where((s) => s.isNotEmpty)
            .toList(),
        custom: Map<String, dynamic>.from((j['custom_fields'] ?? {}) as Map),
        activationDate: j['activation_date'] as String?,
        expiryDate: j['expiry_date'] as String?,
        daysLeft: (j['days_left'] as num?)?.toInt(),
        expirySyncedAt: j['expiry_synced_at'] as String?,
        renewalNote: j['renewal_note'] as String?,
        renewalNoteAt: j['renewal_note_at'] as String?,
        renewalNoteBy: j['renewal_note_by'] as String?,
      );
}

class CustomerPage {
  CustomerPage(this.items, this.total);
  final List<Customer> items;
  final int total;
}

/// What the phone's GPS reported. Staff never type these values.
class LocationReading {
  LocationReading({
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.isMock,
    required this.capturedAt,
  });

  final double latitude;
  final double longitude;
  final double accuracyM;
  final bool isMock;
  final DateTime capturedAt;

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        'accuracy_m': accuracyM,
        'is_mock': isMock,
        'captured_at': capturedAt.toUtc().toIso8601String(),
      };
}
