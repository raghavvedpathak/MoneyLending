import '../engine/ledger_engine.dart';
import 'date_only.dart';
import 'party.dart';
import 'photo_store.dart';
import 'record_type.dart';

/// Input photo descriptor passed to repository write methods (§4).
///
/// Repositories receive saved references (from [PhotoStore.save] or [PhotoStore.copy]),
/// existing kept images, or a copy instruction — never raw image bytes.
class ItemPhotoInput {
  final String? existingId;
  final String relativePath;
  final bool isNewlyCreated;
  final bool copyFromSource;
  final int? createdAt;

  const ItemPhotoInput._({
    this.existingId,
    required this.relativePath,
    required this.isNewlyCreated,
    required this.copyFromSource,
    this.createdAt,
  });

  /// A photo just written to [PhotoStore] before the repository call.
  /// Will be cleaned up automatically if the DB transaction fails.
  factory ItemPhotoInput.saved(SavedPhoto photo, {String? id}) {
    return ItemPhotoInput._(
      existingId: id,
      relativePath: photo.relativePath,
      isNewlyCreated: true,
      copyFromSource: false,
    );
  }

  /// An existing [ItemImage] kept across a record update.
  factory ItemPhotoInput.existing(ItemImage image) {
    return ItemPhotoInput._(
      existingId: image.id,
      relativePath: image.file,
      isNewlyCreated: false,
      copyFromSource: false,
      createdAt: image.createdAt,
    );
  }

  /// Instructs the repository to copy [sourceRelativePath] to new files via [PhotoStore.copy]
  /// before inserting the copied item (Step 6 auto-copied collateral item).
  factory ItemPhotoInput.copyFrom(String sourceRelativePath) {
    return ItemPhotoInput._(
      relativePath: sourceRelativePath,
      isNewlyCreated: true,
      copyFromSource: true,
    );
  }
}

/// Collateral item draft passed into [RecordRepository.insertRecordWithSequence]
/// and [RecordRepository.updateRecord].
class ItemDraft {
  final String? id;
  final String name;
  final String itemCategory;
  final String? description;
  final int weightMg;
  final int purityBp;
  final Money rate;
  final Money itemValue;
  final int lendPercentageBp;
  final Money lendableAmount;
  final String? sourceItemId;
  final List<ItemPhotoInput> photos;

  const ItemDraft({
    this.id,
    required this.name,
    required this.itemCategory,
    this.description,
    required this.weightMg,
    required this.purityBp,
    required this.rate,
    required this.itemValue,
    required this.lendPercentageBp,
    required this.lendableAmount,
    this.sourceItemId,
    this.photos = const [],
  });
}

/// Ledger record draft passed into [RecordRepository.insertRecordWithSequence]
/// and [RecordRepository.updateRecord].
class RecordDraft {
  final RecordType type;
  final String? borrowerId;
  final String? lenderId;
  final DateOnly startDate;
  final Money principalAmount;
  final int interestRate; // hundredths of a percent (bp)
  final DateOnly? endDate;
  final String? linkedRecordId;

  const RecordDraft({
    required this.type,
    this.borrowerId,
    this.lenderId,
    required this.startDate,
    required this.principalAmount,
    required this.interestRate,
    this.endDate,
    this.linkedRecordId,
  });
}
