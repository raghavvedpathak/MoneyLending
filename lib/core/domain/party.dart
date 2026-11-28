import 'enums.dart';

/// Borrower domain model.
class Borrower {
  final String id;
  final String displayId;
  final String name;
  final String phone;
  final String? address;
  final String? photoFile; // relative path only (D30)
  final int createdAt;
  final int updatedAt;

  const Borrower({
    required this.id,
    required this.displayId,
    required this.name,
    required this.phone,
    this.address,
    this.photoFile,
    required this.createdAt,
    required this.updatedAt,
  });

  Borrower copyWith({
    String? id,
    String? displayId,
    String? name,
    String? phone,
    String? address,
    String? photoFile,
    bool clearPhotoFile = false,
    int? createdAt,
    int? updatedAt,
  }) {
    return Borrower(
      id: id ?? this.id,
      displayId: displayId ?? this.displayId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      photoFile: clearPhotoFile ? null : (photoFile ?? this.photoFile),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Lender domain model.
class Lender {
  final String id;
  final String displayId;
  final LenderType lenderType;
  final String name;
  final String phone;
  final String? institutionDetails;
  final String? notes;
  final int createdAt;
  final int updatedAt;

  const Lender({
    required this.id,
    required this.displayId,
    required this.lenderType,
    required this.name,
    required this.phone,
    this.institutionDetails,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  Lender copyWith({
    String? id,
    String? displayId,
    LenderType? lenderType,
    String? name,
    String? phone,
    String? institutionDetails,
    String? notes,
    int? createdAt,
    int? updatedAt,
  }) {
    return Lender(
      id: id ?? this.id,
      displayId: displayId ?? this.displayId,
      lenderType: lenderType ?? this.lenderType,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      institutionDetails: institutionDetails ?? this.institutionDetails,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// ItemImage domain model.
class ItemImage {
  final String id;
  final String itemId;
  final String file; // relative path only
  final int createdAt;
  final int sortOrder;

  const ItemImage({
    required this.id,
    required this.itemId,
    required this.file,
    required this.createdAt,
    required this.sortOrder,
  });
}
