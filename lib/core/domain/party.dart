import 'enums.dart';

/// Borrower domain model (D30, D63).
class Borrower {
  const Borrower({
    required this.id,
    required this.displayId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.phone,
    this.address,
    this.photoFile,
  });

  final String id;
  final String displayId;
  final String name;
  final String? phone; // D63: optional everywhere, blank stored as null
  final String? address;
  final String? photoFile; // relative path only (D30)
  final int createdAt;
  final int updatedAt;

  Borrower copyWith({
    String? id,
    String? displayId,
    String? name,
    String? phone,
    bool clearPhone = false,
    String? address,
    bool clearAddress = false,
    String? photoFile,
    bool clearPhotoFile = false,
    int? createdAt,
    int? updatedAt,
  }) {
    return Borrower(
      id: id ?? this.id,
      displayId: displayId ?? this.displayId,
      name: name ?? this.name,
      phone: clearPhone ? null : (phone ?? this.phone),
      address: clearAddress ? null : (address ?? this.address),
      photoFile: clearPhotoFile ? null : (photoFile ?? this.photoFile),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Lender domain model (D63, D67).
/// Has no `notes` field (removed in D67); institution details live in [institutionDetails].
class Lender {
  const Lender({
    required this.id,
    required this.displayId,
    required this.lenderType,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.phone,
    this.institutionDetails,
  });

  final String id;
  final String displayId;
  final LenderType lenderType;
  final String name;
  final String? phone; // D63: optional everywhere, blank stored as null
  final String? institutionDetails;
  final int createdAt;
  final int updatedAt;

  Lender copyWith({
    String? id,
    String? displayId,
    LenderType? lenderType,
    String? name,
    String? phone,
    bool clearPhone = false,
    String? institutionDetails,
    bool clearInstitutionDetails = false,
    int? createdAt,
    int? updatedAt,
  }) {
    return Lender(
      id: id ?? this.id,
      displayId: displayId ?? this.displayId,
      lenderType: lenderType ?? this.lenderType,
      name: name ?? this.name,
      phone: clearPhone ? null : (phone ?? this.phone),
      institutionDetails: clearInstitutionDetails
          ? null
          : (institutionDetails ?? this.institutionDetails),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// ItemImage domain model (D30).
class ItemImage {
  const ItemImage({
    required this.id,
    required this.itemId,
    required this.file,
    required this.createdAt,
    required this.sortOrder,
  });

  final String id;
  final String itemId;
  final String file; // relative path only
  final int createdAt;
  final int sortOrder;
}
