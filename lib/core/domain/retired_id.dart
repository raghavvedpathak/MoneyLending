enum IdKind {
  borrower('borrower'),
  lender('lender'),
  transaction('transaction'),
  payment('payment'),
  advance('advance');

  final String value;
  const IdKind(this.value);

  static IdKind fromValue(String val) {
    for (final kind in IdKind.values) {
      if (kind.value == val) return kind;
    }
    throw ArgumentError('Unknown IdKind: $val');
  }
}

class RetiredId {
  final String id;
  final IdKind kind;
  final DateTime retiredAt;

  const RetiredId({
    required this.id,
    required this.kind,
    required this.retiredAt,
  });

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'kind': kind.value,
      'retired_at': retiredAt.toIso8601String(),
    };
  }

  factory RetiredId.fromMap(Map<String, dynamic> map) {
    return RetiredId(
      id: map['id'] as String,
      kind: IdKind.fromValue(map['kind'] as String),
      retiredAt: DateTime.parse(map['retired_at'] as String),
    );
  }
}
