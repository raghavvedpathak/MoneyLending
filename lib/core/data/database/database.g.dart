// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $BorrowersTable extends Borrowers
    with TableInfo<$BorrowersTable, Borrower> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BorrowersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayIdMeta = const VerificationMeta(
    'displayId',
  );
  @override
  late final GeneratedColumn<String> displayId = GeneratedColumn<String>(
    'display_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
    'phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addressMeta = const VerificationMeta(
    'address',
  );
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
    'address',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _photoFileMeta = const VerificationMeta(
    'photoFile',
  );
  @override
  late final GeneratedColumn<String> photoFile = GeneratedColumn<String>(
    'photo_file',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    displayId,
    name,
    phone,
    address,
    photoFile,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'borrowers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Borrower> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('display_id')) {
      context.handle(
        _displayIdMeta,
        displayId.isAcceptableOrUnknown(data['display_id']!, _displayIdMeta),
      );
    } else if (isInserting) {
      context.missing(_displayIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
        _phoneMeta,
        phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta),
      );
    }
    if (data.containsKey('address')) {
      context.handle(
        _addressMeta,
        address.isAcceptableOrUnknown(data['address']!, _addressMeta),
      );
    }
    if (data.containsKey('photo_file')) {
      context.handle(
        _photoFileMeta,
        photoFile.isAcceptableOrUnknown(data['photo_file']!, _photoFileMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Borrower map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Borrower(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      displayId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      phone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone'],
      ),
      address: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address'],
      )!,
      photoFile: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}photo_file'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $BorrowersTable createAlias(String alias) {
    return $BorrowersTable(attachedDatabase, alias);
  }
}

class Borrower extends DataClass implements Insertable<Borrower> {
  final String id;
  final String displayId;
  final String name;
  final String? phone;
  final String address;
  final String? photoFile;
  final int createdAt;
  final int updatedAt;
  const Borrower({
    required this.id,
    required this.displayId,
    required this.name,
    this.phone,
    required this.address,
    this.photoFile,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['display_id'] = Variable<String>(displayId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    map['address'] = Variable<String>(address);
    if (!nullToAbsent || photoFile != null) {
      map['photo_file'] = Variable<String>(photoFile);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  BorrowersCompanion toCompanion(bool nullToAbsent) {
    return BorrowersCompanion(
      id: Value(id),
      displayId: Value(displayId),
      name: Value(name),
      phone: phone == null && nullToAbsent
          ? const Value.absent()
          : Value(phone),
      address: Value(address),
      photoFile: photoFile == null && nullToAbsent
          ? const Value.absent()
          : Value(photoFile),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Borrower.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Borrower(
      id: serializer.fromJson<String>(json['id']),
      displayId: serializer.fromJson<String>(json['displayId']),
      name: serializer.fromJson<String>(json['name']),
      phone: serializer.fromJson<String?>(json['phone']),
      address: serializer.fromJson<String>(json['address']),
      photoFile: serializer.fromJson<String?>(json['photoFile']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'displayId': serializer.toJson<String>(displayId),
      'name': serializer.toJson<String>(name),
      'phone': serializer.toJson<String?>(phone),
      'address': serializer.toJson<String>(address),
      'photoFile': serializer.toJson<String?>(photoFile),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Borrower copyWith({
    String? id,
    String? displayId,
    String? name,
    Value<String?> phone = const Value.absent(),
    String? address,
    Value<String?> photoFile = const Value.absent(),
    int? createdAt,
    int? updatedAt,
  }) => Borrower(
    id: id ?? this.id,
    displayId: displayId ?? this.displayId,
    name: name ?? this.name,
    phone: phone.present ? phone.value : this.phone,
    address: address ?? this.address,
    photoFile: photoFile.present ? photoFile.value : this.photoFile,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Borrower copyWithCompanion(BorrowersCompanion data) {
    return Borrower(
      id: data.id.present ? data.id.value : this.id,
      displayId: data.displayId.present ? data.displayId.value : this.displayId,
      name: data.name.present ? data.name.value : this.name,
      phone: data.phone.present ? data.phone.value : this.phone,
      address: data.address.present ? data.address.value : this.address,
      photoFile: data.photoFile.present ? data.photoFile.value : this.photoFile,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Borrower(')
          ..write('id: $id, ')
          ..write('displayId: $displayId, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('address: $address, ')
          ..write('photoFile: $photoFile, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    displayId,
    name,
    phone,
    address,
    photoFile,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Borrower &&
          other.id == this.id &&
          other.displayId == this.displayId &&
          other.name == this.name &&
          other.phone == this.phone &&
          other.address == this.address &&
          other.photoFile == this.photoFile &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class BorrowersCompanion extends UpdateCompanion<Borrower> {
  final Value<String> id;
  final Value<String> displayId;
  final Value<String> name;
  final Value<String?> phone;
  final Value<String> address;
  final Value<String?> photoFile;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const BorrowersCompanion({
    this.id = const Value.absent(),
    this.displayId = const Value.absent(),
    this.name = const Value.absent(),
    this.phone = const Value.absent(),
    this.address = const Value.absent(),
    this.photoFile = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BorrowersCompanion.insert({
    required String id,
    required String displayId,
    required String name,
    this.phone = const Value.absent(),
    this.address = const Value.absent(),
    this.photoFile = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       displayId = Value(displayId),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Borrower> custom({
    Expression<String>? id,
    Expression<String>? displayId,
    Expression<String>? name,
    Expression<String>? phone,
    Expression<String>? address,
    Expression<String>? photoFile,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (displayId != null) 'display_id': displayId,
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (address != null) 'address': address,
      if (photoFile != null) 'photo_file': photoFile,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BorrowersCompanion copyWith({
    Value<String>? id,
    Value<String>? displayId,
    Value<String>? name,
    Value<String?>? phone,
    Value<String>? address,
    Value<String?>? photoFile,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return BorrowersCompanion(
      id: id ?? this.id,
      displayId: displayId ?? this.displayId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      photoFile: photoFile ?? this.photoFile,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (displayId.present) {
      map['display_id'] = Variable<String>(displayId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (photoFile.present) {
      map['photo_file'] = Variable<String>(photoFile.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BorrowersCompanion(')
          ..write('id: $id, ')
          ..write('displayId: $displayId, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('address: $address, ')
          ..write('photoFile: $photoFile, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LendersTable extends Lenders with TableInfo<$LendersTable, Lender> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LendersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayIdMeta = const VerificationMeta(
    'displayId',
  );
  @override
  late final GeneratedColumn<String> displayId = GeneratedColumn<String>(
    'display_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  @override
  late final GeneratedColumnWithTypeConverter<LenderType, String> lenderType =
      GeneratedColumn<String>(
        'lender_type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<LenderType>($LendersTable.$converterlenderType);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
    'phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _institutionDetailsMeta =
      const VerificationMeta('institutionDetails');
  @override
  late final GeneratedColumn<String> institutionDetails =
      GeneratedColumn<String>(
        'institution_details',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    displayId,
    lenderType,
    name,
    phone,
    institutionDetails,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lenders';
  @override
  VerificationContext validateIntegrity(
    Insertable<Lender> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('display_id')) {
      context.handle(
        _displayIdMeta,
        displayId.isAcceptableOrUnknown(data['display_id']!, _displayIdMeta),
      );
    } else if (isInserting) {
      context.missing(_displayIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
        _phoneMeta,
        phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta),
      );
    }
    if (data.containsKey('institution_details')) {
      context.handle(
        _institutionDetailsMeta,
        institutionDetails.isAcceptableOrUnknown(
          data['institution_details']!,
          _institutionDetailsMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Lender map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Lender(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      displayId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_id'],
      )!,
      lenderType: $LendersTable.$converterlenderType.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}lender_type'],
        )!,
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      phone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone'],
      ),
      institutionDetails: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}institution_details'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LendersTable createAlias(String alias) {
    return $LendersTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<LenderType, String, String> $converterlenderType =
      const EnumNameConverter<LenderType>(LenderType.values);
}

class Lender extends DataClass implements Insertable<Lender> {
  final String id;
  final String displayId;
  final LenderType lenderType;
  final String name;
  final String? phone;
  final String? institutionDetails;
  final int createdAt;
  final int updatedAt;
  const Lender({
    required this.id,
    required this.displayId,
    required this.lenderType,
    required this.name,
    this.phone,
    this.institutionDetails,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['display_id'] = Variable<String>(displayId);
    {
      map['lender_type'] = Variable<String>(
        $LendersTable.$converterlenderType.toSql(lenderType),
      );
    }
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    if (!nullToAbsent || institutionDetails != null) {
      map['institution_details'] = Variable<String>(institutionDetails);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  LendersCompanion toCompanion(bool nullToAbsent) {
    return LendersCompanion(
      id: Value(id),
      displayId: Value(displayId),
      lenderType: Value(lenderType),
      name: Value(name),
      phone: phone == null && nullToAbsent
          ? const Value.absent()
          : Value(phone),
      institutionDetails: institutionDetails == null && nullToAbsent
          ? const Value.absent()
          : Value(institutionDetails),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Lender.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Lender(
      id: serializer.fromJson<String>(json['id']),
      displayId: serializer.fromJson<String>(json['displayId']),
      lenderType: $LendersTable.$converterlenderType.fromJson(
        serializer.fromJson<String>(json['lenderType']),
      ),
      name: serializer.fromJson<String>(json['name']),
      phone: serializer.fromJson<String?>(json['phone']),
      institutionDetails: serializer.fromJson<String?>(
        json['institutionDetails'],
      ),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'displayId': serializer.toJson<String>(displayId),
      'lenderType': serializer.toJson<String>(
        $LendersTable.$converterlenderType.toJson(lenderType),
      ),
      'name': serializer.toJson<String>(name),
      'phone': serializer.toJson<String?>(phone),
      'institutionDetails': serializer.toJson<String?>(institutionDetails),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Lender copyWith({
    String? id,
    String? displayId,
    LenderType? lenderType,
    String? name,
    Value<String?> phone = const Value.absent(),
    Value<String?> institutionDetails = const Value.absent(),
    int? createdAt,
    int? updatedAt,
  }) => Lender(
    id: id ?? this.id,
    displayId: displayId ?? this.displayId,
    lenderType: lenderType ?? this.lenderType,
    name: name ?? this.name,
    phone: phone.present ? phone.value : this.phone,
    institutionDetails: institutionDetails.present
        ? institutionDetails.value
        : this.institutionDetails,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Lender copyWithCompanion(LendersCompanion data) {
    return Lender(
      id: data.id.present ? data.id.value : this.id,
      displayId: data.displayId.present ? data.displayId.value : this.displayId,
      lenderType: data.lenderType.present
          ? data.lenderType.value
          : this.lenderType,
      name: data.name.present ? data.name.value : this.name,
      phone: data.phone.present ? data.phone.value : this.phone,
      institutionDetails: data.institutionDetails.present
          ? data.institutionDetails.value
          : this.institutionDetails,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Lender(')
          ..write('id: $id, ')
          ..write('displayId: $displayId, ')
          ..write('lenderType: $lenderType, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('institutionDetails: $institutionDetails, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    displayId,
    lenderType,
    name,
    phone,
    institutionDetails,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Lender &&
          other.id == this.id &&
          other.displayId == this.displayId &&
          other.lenderType == this.lenderType &&
          other.name == this.name &&
          other.phone == this.phone &&
          other.institutionDetails == this.institutionDetails &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LendersCompanion extends UpdateCompanion<Lender> {
  final Value<String> id;
  final Value<String> displayId;
  final Value<LenderType> lenderType;
  final Value<String> name;
  final Value<String?> phone;
  final Value<String?> institutionDetails;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const LendersCompanion({
    this.id = const Value.absent(),
    this.displayId = const Value.absent(),
    this.lenderType = const Value.absent(),
    this.name = const Value.absent(),
    this.phone = const Value.absent(),
    this.institutionDetails = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LendersCompanion.insert({
    required String id,
    required String displayId,
    required LenderType lenderType,
    required String name,
    this.phone = const Value.absent(),
    this.institutionDetails = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       displayId = Value(displayId),
       lenderType = Value(lenderType),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Lender> custom({
    Expression<String>? id,
    Expression<String>? displayId,
    Expression<String>? lenderType,
    Expression<String>? name,
    Expression<String>? phone,
    Expression<String>? institutionDetails,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (displayId != null) 'display_id': displayId,
      if (lenderType != null) 'lender_type': lenderType,
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (institutionDetails != null) 'institution_details': institutionDetails,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LendersCompanion copyWith({
    Value<String>? id,
    Value<String>? displayId,
    Value<LenderType>? lenderType,
    Value<String>? name,
    Value<String?>? phone,
    Value<String?>? institutionDetails,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return LendersCompanion(
      id: id ?? this.id,
      displayId: displayId ?? this.displayId,
      lenderType: lenderType ?? this.lenderType,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      institutionDetails: institutionDetails ?? this.institutionDetails,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (displayId.present) {
      map['display_id'] = Variable<String>(displayId.value);
    }
    if (lenderType.present) {
      map['lender_type'] = Variable<String>(
        $LendersTable.$converterlenderType.toSql(lenderType.value),
      );
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (institutionDetails.present) {
      map['institution_details'] = Variable<String>(institutionDetails.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LendersCompanion(')
          ..write('id: $id, ')
          ..write('displayId: $displayId, ')
          ..write('lenderType: $lenderType, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('institutionDetails: $institutionDetails, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordsTable extends Records with TableInfo<$RecordsTable, Record> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _transactionIdMeta = const VerificationMeta(
    'transactionId',
  );
  @override
  late final GeneratedColumn<String> transactionId = GeneratedColumn<String>(
    'transaction_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _txnSeqMeta = const VerificationMeta('txnSeq');
  @override
  late final GeneratedColumn<int> txnSeq = GeneratedColumn<int>(
    'txn_seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  late final GeneratedColumnWithTypeConverter<RecordType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<RecordType>($RecordsTable.$convertertype);
  static const VerificationMeta _borrowerIdMeta = const VerificationMeta(
    'borrowerId',
  );
  @override
  late final GeneratedColumn<String> borrowerId = GeneratedColumn<String>(
    'borrower_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES borrowers (id) ON DELETE RESTRICT',
    ),
  );
  static const VerificationMeta _lenderIdMeta = const VerificationMeta(
    'lenderId',
  );
  @override
  late final GeneratedColumn<String> lenderId = GeneratedColumn<String>(
    'lender_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES lenders (id) ON DELETE RESTRICT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateOnly, String> startDate =
      GeneratedColumn<String>(
        'start_date',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DateOnly>($RecordsTable.$converterstartDate);
  @override
  late final GeneratedColumnWithTypeConverter<Money, int> principalAmount =
      GeneratedColumn<int>(
        'principal_amount',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<Money>($RecordsTable.$converterprincipalAmount);
  static const VerificationMeta _interestRateMeta = const VerificationMeta(
    'interestRate',
  );
  @override
  late final GeneratedColumn<int> interestRate = GeneratedColumn<int>(
    'interest_rate',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateOnly?, String> endDate =
      GeneratedColumn<String>(
        'end_date',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<DateOnly?>($RecordsTable.$converterendDaten);
  @override
  late final GeneratedColumnWithTypeConverter<RecordStatus, String> status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<RecordStatus>($RecordsTable.$converterstatus);
  @override
  late final GeneratedColumnWithTypeConverter<DateOnly?, String> settledDate =
      GeneratedColumn<String>(
        'settled_date',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<DateOnly?>($RecordsTable.$convertersettledDaten);
  @override
  late final GeneratedColumnWithTypeConverter<Money?, int> calculatedInterest =
      GeneratedColumn<int>(
        'calculated_interest',
        aliasedName,
        true,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
      ).withConverter<Money?>($RecordsTable.$convertercalculatedInterestn);
  static const VerificationMeta _linkedRecordIdMeta = const VerificationMeta(
    'linkedRecordId',
  );
  @override
  late final GeneratedColumn<String> linkedRecordId = GeneratedColumn<String>(
    'linked_record_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES records (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    transactionId,
    txnSeq,
    type,
    borrowerId,
    lenderId,
    startDate,
    principalAmount,
    interestRate,
    endDate,
    status,
    settledDate,
    calculatedInterest,
    linkedRecordId,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'records';
  @override
  VerificationContext validateIntegrity(
    Insertable<Record> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('transaction_id')) {
      context.handle(
        _transactionIdMeta,
        transactionId.isAcceptableOrUnknown(
          data['transaction_id']!,
          _transactionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_transactionIdMeta);
    }
    if (data.containsKey('txn_seq')) {
      context.handle(
        _txnSeqMeta,
        txnSeq.isAcceptableOrUnknown(data['txn_seq']!, _txnSeqMeta),
      );
    }
    if (data.containsKey('borrower_id')) {
      context.handle(
        _borrowerIdMeta,
        borrowerId.isAcceptableOrUnknown(data['borrower_id']!, _borrowerIdMeta),
      );
    }
    if (data.containsKey('lender_id')) {
      context.handle(
        _lenderIdMeta,
        lenderId.isAcceptableOrUnknown(data['lender_id']!, _lenderIdMeta),
      );
    }
    if (data.containsKey('interest_rate')) {
      context.handle(
        _interestRateMeta,
        interestRate.isAcceptableOrUnknown(
          data['interest_rate']!,
          _interestRateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_interestRateMeta);
    }
    if (data.containsKey('linked_record_id')) {
      context.handle(
        _linkedRecordIdMeta,
        linkedRecordId.isAcceptableOrUnknown(
          data['linked_record_id']!,
          _linkedRecordIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Record map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Record(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      transactionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transaction_id'],
      )!,
      txnSeq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}txn_seq'],
      )!,
      type: $RecordsTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      borrowerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}borrower_id'],
      ),
      lenderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lender_id'],
      ),
      startDate: $RecordsTable.$converterstartDate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}start_date'],
        )!,
      ),
      principalAmount: $RecordsTable.$converterprincipalAmount.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}principal_amount'],
        )!,
      ),
      interestRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}interest_rate'],
      )!,
      endDate: $RecordsTable.$converterendDaten.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}end_date'],
        ),
      ),
      status: $RecordsTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      settledDate: $RecordsTable.$convertersettledDaten.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}settled_date'],
        ),
      ),
      calculatedInterest: $RecordsTable.$convertercalculatedInterestn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}calculated_interest'],
        ),
      ),
      linkedRecordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}linked_record_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $RecordsTable createAlias(String alias) {
    return $RecordsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<RecordType, String, String> $convertertype =
      const EnumNameConverter<RecordType>(RecordType.values);
  static TypeConverter<DateOnly, String> $converterstartDate =
      const DriftDateOnlyConverter();
  static TypeConverter<Money, int> $converterprincipalAmount =
      const MoneyConverter();
  static TypeConverter<DateOnly, String> $converterendDate =
      const DriftDateOnlyConverter();
  static TypeConverter<DateOnly?, String?> $converterendDaten =
      NullAwareTypeConverter.wrap($converterendDate);
  static JsonTypeConverter2<RecordStatus, String, String> $converterstatus =
      const EnumNameConverter<RecordStatus>(RecordStatus.values);
  static TypeConverter<DateOnly, String> $convertersettledDate =
      const DriftDateOnlyConverter();
  static TypeConverter<DateOnly?, String?> $convertersettledDaten =
      NullAwareTypeConverter.wrap($convertersettledDate);
  static TypeConverter<Money, int> $convertercalculatedInterest =
      const MoneyConverter();
  static TypeConverter<Money?, int?> $convertercalculatedInterestn =
      NullAwareTypeConverter.wrap($convertercalculatedInterest);
}

class Record extends DataClass implements Insertable<Record> {
  final String id;
  final String transactionId;
  final int txnSeq;
  final RecordType type;
  final String? borrowerId;
  final String? lenderId;
  final DateOnly startDate;
  final Money principalAmount;
  final int interestRate;
  final DateOnly? endDate;
  final RecordStatus status;
  final DateOnly? settledDate;
  final Money? calculatedInterest;
  final String? linkedRecordId;
  final int createdAt;
  final int updatedAt;
  const Record({
    required this.id,
    required this.transactionId,
    required this.txnSeq,
    required this.type,
    this.borrowerId,
    this.lenderId,
    required this.startDate,
    required this.principalAmount,
    required this.interestRate,
    this.endDate,
    required this.status,
    this.settledDate,
    this.calculatedInterest,
    this.linkedRecordId,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['transaction_id'] = Variable<String>(transactionId);
    map['txn_seq'] = Variable<int>(txnSeq);
    {
      map['type'] = Variable<String>($RecordsTable.$convertertype.toSql(type));
    }
    if (!nullToAbsent || borrowerId != null) {
      map['borrower_id'] = Variable<String>(borrowerId);
    }
    if (!nullToAbsent || lenderId != null) {
      map['lender_id'] = Variable<String>(lenderId);
    }
    {
      map['start_date'] = Variable<String>(
        $RecordsTable.$converterstartDate.toSql(startDate),
      );
    }
    {
      map['principal_amount'] = Variable<int>(
        $RecordsTable.$converterprincipalAmount.toSql(principalAmount),
      );
    }
    map['interest_rate'] = Variable<int>(interestRate);
    if (!nullToAbsent || endDate != null) {
      map['end_date'] = Variable<String>(
        $RecordsTable.$converterendDaten.toSql(endDate),
      );
    }
    {
      map['status'] = Variable<String>(
        $RecordsTable.$converterstatus.toSql(status),
      );
    }
    if (!nullToAbsent || settledDate != null) {
      map['settled_date'] = Variable<String>(
        $RecordsTable.$convertersettledDaten.toSql(settledDate),
      );
    }
    if (!nullToAbsent || calculatedInterest != null) {
      map['calculated_interest'] = Variable<int>(
        $RecordsTable.$convertercalculatedInterestn.toSql(calculatedInterest),
      );
    }
    if (!nullToAbsent || linkedRecordId != null) {
      map['linked_record_id'] = Variable<String>(linkedRecordId);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  RecordsCompanion toCompanion(bool nullToAbsent) {
    return RecordsCompanion(
      id: Value(id),
      transactionId: Value(transactionId),
      txnSeq: Value(txnSeq),
      type: Value(type),
      borrowerId: borrowerId == null && nullToAbsent
          ? const Value.absent()
          : Value(borrowerId),
      lenderId: lenderId == null && nullToAbsent
          ? const Value.absent()
          : Value(lenderId),
      startDate: Value(startDate),
      principalAmount: Value(principalAmount),
      interestRate: Value(interestRate),
      endDate: endDate == null && nullToAbsent
          ? const Value.absent()
          : Value(endDate),
      status: Value(status),
      settledDate: settledDate == null && nullToAbsent
          ? const Value.absent()
          : Value(settledDate),
      calculatedInterest: calculatedInterest == null && nullToAbsent
          ? const Value.absent()
          : Value(calculatedInterest),
      linkedRecordId: linkedRecordId == null && nullToAbsent
          ? const Value.absent()
          : Value(linkedRecordId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Record.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Record(
      id: serializer.fromJson<String>(json['id']),
      transactionId: serializer.fromJson<String>(json['transactionId']),
      txnSeq: serializer.fromJson<int>(json['txnSeq']),
      type: $RecordsTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      borrowerId: serializer.fromJson<String?>(json['borrowerId']),
      lenderId: serializer.fromJson<String?>(json['lenderId']),
      startDate: serializer.fromJson<DateOnly>(json['startDate']),
      principalAmount: serializer.fromJson<Money>(json['principalAmount']),
      interestRate: serializer.fromJson<int>(json['interestRate']),
      endDate: serializer.fromJson<DateOnly?>(json['endDate']),
      status: $RecordsTable.$converterstatus.fromJson(
        serializer.fromJson<String>(json['status']),
      ),
      settledDate: serializer.fromJson<DateOnly?>(json['settledDate']),
      calculatedInterest: serializer.fromJson<Money?>(
        json['calculatedInterest'],
      ),
      linkedRecordId: serializer.fromJson<String?>(json['linkedRecordId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'transactionId': serializer.toJson<String>(transactionId),
      'txnSeq': serializer.toJson<int>(txnSeq),
      'type': serializer.toJson<String>(
        $RecordsTable.$convertertype.toJson(type),
      ),
      'borrowerId': serializer.toJson<String?>(borrowerId),
      'lenderId': serializer.toJson<String?>(lenderId),
      'startDate': serializer.toJson<DateOnly>(startDate),
      'principalAmount': serializer.toJson<Money>(principalAmount),
      'interestRate': serializer.toJson<int>(interestRate),
      'endDate': serializer.toJson<DateOnly?>(endDate),
      'status': serializer.toJson<String>(
        $RecordsTable.$converterstatus.toJson(status),
      ),
      'settledDate': serializer.toJson<DateOnly?>(settledDate),
      'calculatedInterest': serializer.toJson<Money?>(calculatedInterest),
      'linkedRecordId': serializer.toJson<String?>(linkedRecordId),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Record copyWith({
    String? id,
    String? transactionId,
    int? txnSeq,
    RecordType? type,
    Value<String?> borrowerId = const Value.absent(),
    Value<String?> lenderId = const Value.absent(),
    DateOnly? startDate,
    Money? principalAmount,
    int? interestRate,
    Value<DateOnly?> endDate = const Value.absent(),
    RecordStatus? status,
    Value<DateOnly?> settledDate = const Value.absent(),
    Value<Money?> calculatedInterest = const Value.absent(),
    Value<String?> linkedRecordId = const Value.absent(),
    int? createdAt,
    int? updatedAt,
  }) => Record(
    id: id ?? this.id,
    transactionId: transactionId ?? this.transactionId,
    txnSeq: txnSeq ?? this.txnSeq,
    type: type ?? this.type,
    borrowerId: borrowerId.present ? borrowerId.value : this.borrowerId,
    lenderId: lenderId.present ? lenderId.value : this.lenderId,
    startDate: startDate ?? this.startDate,
    principalAmount: principalAmount ?? this.principalAmount,
    interestRate: interestRate ?? this.interestRate,
    endDate: endDate.present ? endDate.value : this.endDate,
    status: status ?? this.status,
    settledDate: settledDate.present ? settledDate.value : this.settledDate,
    calculatedInterest: calculatedInterest.present
        ? calculatedInterest.value
        : this.calculatedInterest,
    linkedRecordId: linkedRecordId.present
        ? linkedRecordId.value
        : this.linkedRecordId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Record copyWithCompanion(RecordsCompanion data) {
    return Record(
      id: data.id.present ? data.id.value : this.id,
      transactionId: data.transactionId.present
          ? data.transactionId.value
          : this.transactionId,
      txnSeq: data.txnSeq.present ? data.txnSeq.value : this.txnSeq,
      type: data.type.present ? data.type.value : this.type,
      borrowerId: data.borrowerId.present
          ? data.borrowerId.value
          : this.borrowerId,
      lenderId: data.lenderId.present ? data.lenderId.value : this.lenderId,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      principalAmount: data.principalAmount.present
          ? data.principalAmount.value
          : this.principalAmount,
      interestRate: data.interestRate.present
          ? data.interestRate.value
          : this.interestRate,
      endDate: data.endDate.present ? data.endDate.value : this.endDate,
      status: data.status.present ? data.status.value : this.status,
      settledDate: data.settledDate.present
          ? data.settledDate.value
          : this.settledDate,
      calculatedInterest: data.calculatedInterest.present
          ? data.calculatedInterest.value
          : this.calculatedInterest,
      linkedRecordId: data.linkedRecordId.present
          ? data.linkedRecordId.value
          : this.linkedRecordId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Record(')
          ..write('id: $id, ')
          ..write('transactionId: $transactionId, ')
          ..write('txnSeq: $txnSeq, ')
          ..write('type: $type, ')
          ..write('borrowerId: $borrowerId, ')
          ..write('lenderId: $lenderId, ')
          ..write('startDate: $startDate, ')
          ..write('principalAmount: $principalAmount, ')
          ..write('interestRate: $interestRate, ')
          ..write('endDate: $endDate, ')
          ..write('status: $status, ')
          ..write('settledDate: $settledDate, ')
          ..write('calculatedInterest: $calculatedInterest, ')
          ..write('linkedRecordId: $linkedRecordId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    transactionId,
    txnSeq,
    type,
    borrowerId,
    lenderId,
    startDate,
    principalAmount,
    interestRate,
    endDate,
    status,
    settledDate,
    calculatedInterest,
    linkedRecordId,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Record &&
          other.id == this.id &&
          other.transactionId == this.transactionId &&
          other.txnSeq == this.txnSeq &&
          other.type == this.type &&
          other.borrowerId == this.borrowerId &&
          other.lenderId == this.lenderId &&
          other.startDate == this.startDate &&
          other.principalAmount == this.principalAmount &&
          other.interestRate == this.interestRate &&
          other.endDate == this.endDate &&
          other.status == this.status &&
          other.settledDate == this.settledDate &&
          other.calculatedInterest == this.calculatedInterest &&
          other.linkedRecordId == this.linkedRecordId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class RecordsCompanion extends UpdateCompanion<Record> {
  final Value<String> id;
  final Value<String> transactionId;
  final Value<int> txnSeq;
  final Value<RecordType> type;
  final Value<String?> borrowerId;
  final Value<String?> lenderId;
  final Value<DateOnly> startDate;
  final Value<Money> principalAmount;
  final Value<int> interestRate;
  final Value<DateOnly?> endDate;
  final Value<RecordStatus> status;
  final Value<DateOnly?> settledDate;
  final Value<Money?> calculatedInterest;
  final Value<String?> linkedRecordId;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const RecordsCompanion({
    this.id = const Value.absent(),
    this.transactionId = const Value.absent(),
    this.txnSeq = const Value.absent(),
    this.type = const Value.absent(),
    this.borrowerId = const Value.absent(),
    this.lenderId = const Value.absent(),
    this.startDate = const Value.absent(),
    this.principalAmount = const Value.absent(),
    this.interestRate = const Value.absent(),
    this.endDate = const Value.absent(),
    this.status = const Value.absent(),
    this.settledDate = const Value.absent(),
    this.calculatedInterest = const Value.absent(),
    this.linkedRecordId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordsCompanion.insert({
    required String id,
    required String transactionId,
    this.txnSeq = const Value.absent(),
    required RecordType type,
    this.borrowerId = const Value.absent(),
    this.lenderId = const Value.absent(),
    required DateOnly startDate,
    required Money principalAmount,
    required int interestRate,
    this.endDate = const Value.absent(),
    required RecordStatus status,
    this.settledDate = const Value.absent(),
    this.calculatedInterest = const Value.absent(),
    this.linkedRecordId = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       transactionId = Value(transactionId),
       type = Value(type),
       startDate = Value(startDate),
       principalAmount = Value(principalAmount),
       interestRate = Value(interestRate),
       status = Value(status),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Record> custom({
    Expression<String>? id,
    Expression<String>? transactionId,
    Expression<int>? txnSeq,
    Expression<String>? type,
    Expression<String>? borrowerId,
    Expression<String>? lenderId,
    Expression<String>? startDate,
    Expression<int>? principalAmount,
    Expression<int>? interestRate,
    Expression<String>? endDate,
    Expression<String>? status,
    Expression<String>? settledDate,
    Expression<int>? calculatedInterest,
    Expression<String>? linkedRecordId,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (transactionId != null) 'transaction_id': transactionId,
      if (txnSeq != null) 'txn_seq': txnSeq,
      if (type != null) 'type': type,
      if (borrowerId != null) 'borrower_id': borrowerId,
      if (lenderId != null) 'lender_id': lenderId,
      if (startDate != null) 'start_date': startDate,
      if (principalAmount != null) 'principal_amount': principalAmount,
      if (interestRate != null) 'interest_rate': interestRate,
      if (endDate != null) 'end_date': endDate,
      if (status != null) 'status': status,
      if (settledDate != null) 'settled_date': settledDate,
      if (calculatedInterest != null) 'calculated_interest': calculatedInterest,
      if (linkedRecordId != null) 'linked_record_id': linkedRecordId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? transactionId,
    Value<int>? txnSeq,
    Value<RecordType>? type,
    Value<String?>? borrowerId,
    Value<String?>? lenderId,
    Value<DateOnly>? startDate,
    Value<Money>? principalAmount,
    Value<int>? interestRate,
    Value<DateOnly?>? endDate,
    Value<RecordStatus>? status,
    Value<DateOnly?>? settledDate,
    Value<Money?>? calculatedInterest,
    Value<String?>? linkedRecordId,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return RecordsCompanion(
      id: id ?? this.id,
      transactionId: transactionId ?? this.transactionId,
      txnSeq: txnSeq ?? this.txnSeq,
      type: type ?? this.type,
      borrowerId: borrowerId ?? this.borrowerId,
      lenderId: lenderId ?? this.lenderId,
      startDate: startDate ?? this.startDate,
      principalAmount: principalAmount ?? this.principalAmount,
      interestRate: interestRate ?? this.interestRate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      settledDate: settledDate ?? this.settledDate,
      calculatedInterest: calculatedInterest ?? this.calculatedInterest,
      linkedRecordId: linkedRecordId ?? this.linkedRecordId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (transactionId.present) {
      map['transaction_id'] = Variable<String>(transactionId.value);
    }
    if (txnSeq.present) {
      map['txn_seq'] = Variable<int>(txnSeq.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $RecordsTable.$convertertype.toSql(type.value),
      );
    }
    if (borrowerId.present) {
      map['borrower_id'] = Variable<String>(borrowerId.value);
    }
    if (lenderId.present) {
      map['lender_id'] = Variable<String>(lenderId.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<String>(
        $RecordsTable.$converterstartDate.toSql(startDate.value),
      );
    }
    if (principalAmount.present) {
      map['principal_amount'] = Variable<int>(
        $RecordsTable.$converterprincipalAmount.toSql(principalAmount.value),
      );
    }
    if (interestRate.present) {
      map['interest_rate'] = Variable<int>(interestRate.value);
    }
    if (endDate.present) {
      map['end_date'] = Variable<String>(
        $RecordsTable.$converterendDaten.toSql(endDate.value),
      );
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $RecordsTable.$converterstatus.toSql(status.value),
      );
    }
    if (settledDate.present) {
      map['settled_date'] = Variable<String>(
        $RecordsTable.$convertersettledDaten.toSql(settledDate.value),
      );
    }
    if (calculatedInterest.present) {
      map['calculated_interest'] = Variable<int>(
        $RecordsTable.$convertercalculatedInterestn.toSql(
          calculatedInterest.value,
        ),
      );
    }
    if (linkedRecordId.present) {
      map['linked_record_id'] = Variable<String>(linkedRecordId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordsCompanion(')
          ..write('id: $id, ')
          ..write('transactionId: $transactionId, ')
          ..write('txnSeq: $txnSeq, ')
          ..write('type: $type, ')
          ..write('borrowerId: $borrowerId, ')
          ..write('lenderId: $lenderId, ')
          ..write('startDate: $startDate, ')
          ..write('principalAmount: $principalAmount, ')
          ..write('interestRate: $interestRate, ')
          ..write('endDate: $endDate, ')
          ..write('status: $status, ')
          ..write('settledDate: $settledDate, ')
          ..write('calculatedInterest: $calculatedInterest, ')
          ..write('linkedRecordId: $linkedRecordId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LedgerItemsTable extends LedgerItems
    with TableInfo<$LedgerItemsTable, LedgerItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LedgerItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordIdMeta = const VerificationMeta(
    'recordId',
  );
  @override
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
    'record_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES records (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemCategoryMeta = const VerificationMeta(
    'itemCategory',
  );
  @override
  late final GeneratedColumn<String> itemCategory = GeneratedColumn<String>(
    'item_category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<int> weight = GeneratedColumn<int>(
    'weight',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _purityMeta = const VerificationMeta('purity');
  @override
  late final GeneratedColumn<int> purity = GeneratedColumn<int>(
    'purity',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<Money, int> rate =
      GeneratedColumn<int>(
        'rate',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<Money>($LedgerItemsTable.$converterrate);
  @override
  late final GeneratedColumnWithTypeConverter<Money, int> itemValue =
      GeneratedColumn<int>(
        'item_value',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<Money>($LedgerItemsTable.$converteritemValue);
  static const VerificationMeta _lendPercentageMeta = const VerificationMeta(
    'lendPercentage',
  );
  @override
  late final GeneratedColumn<int> lendPercentage = GeneratedColumn<int>(
    'lend_percentage',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<Money, int> lendableAmount =
      GeneratedColumn<int>(
        'lendable_amount',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<Money>($LedgerItemsTable.$converterlendableAmount);
  static const VerificationMeta _sourceItemIdMeta = const VerificationMeta(
    'sourceItemId',
  );
  @override
  late final GeneratedColumn<String> sourceItemId = GeneratedColumn<String>(
    'source_item_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES ledger_items (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    recordId,
    name,
    itemCategory,
    description,
    weight,
    purity,
    rate,
    itemValue,
    lendPercentage,
    lendableAmount,
    sourceItemId,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ledger_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<LedgerItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('record_id')) {
      context.handle(
        _recordIdMeta,
        recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta),
      );
    } else if (isInserting) {
      context.missing(_recordIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('item_category')) {
      context.handle(
        _itemCategoryMeta,
        itemCategory.isAcceptableOrUnknown(
          data['item_category']!,
          _itemCategoryMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_itemCategoryMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('weight')) {
      context.handle(
        _weightMeta,
        weight.isAcceptableOrUnknown(data['weight']!, _weightMeta),
      );
    } else if (isInserting) {
      context.missing(_weightMeta);
    }
    if (data.containsKey('purity')) {
      context.handle(
        _purityMeta,
        purity.isAcceptableOrUnknown(data['purity']!, _purityMeta),
      );
    } else if (isInserting) {
      context.missing(_purityMeta);
    }
    if (data.containsKey('lend_percentage')) {
      context.handle(
        _lendPercentageMeta,
        lendPercentage.isAcceptableOrUnknown(
          data['lend_percentage']!,
          _lendPercentageMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lendPercentageMeta);
    }
    if (data.containsKey('source_item_id')) {
      context.handle(
        _sourceItemIdMeta,
        sourceItemId.isAcceptableOrUnknown(
          data['source_item_id']!,
          _sourceItemIdMeta,
        ),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LedgerItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LedgerItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      recordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      itemCategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_category'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      weight: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weight'],
      )!,
      purity: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}purity'],
      )!,
      rate: $LedgerItemsTable.$converterrate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}rate'],
        )!,
      ),
      itemValue: $LedgerItemsTable.$converteritemValue.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}item_value'],
        )!,
      ),
      lendPercentage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lend_percentage'],
      )!,
      lendableAmount: $LedgerItemsTable.$converterlendableAmount.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}lendable_amount'],
        )!,
      ),
      sourceItemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_item_id'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $LedgerItemsTable createAlias(String alias) {
    return $LedgerItemsTable(attachedDatabase, alias);
  }

  static TypeConverter<Money, int> $converterrate = const MoneyConverter();
  static TypeConverter<Money, int> $converteritemValue = const MoneyConverter();
  static TypeConverter<Money, int> $converterlendableAmount =
      const MoneyConverter();
}

class LedgerItem extends DataClass implements Insertable<LedgerItem> {
  final String id;
  final String recordId;
  final String name;
  final String itemCategory;
  final String? description;
  final int weight;
  final int purity;
  final Money rate;
  final Money itemValue;
  final int lendPercentage;
  final Money lendableAmount;
  final String? sourceItemId;
  final int sortOrder;
  const LedgerItem({
    required this.id,
    required this.recordId,
    required this.name,
    required this.itemCategory,
    this.description,
    required this.weight,
    required this.purity,
    required this.rate,
    required this.itemValue,
    required this.lendPercentage,
    required this.lendableAmount,
    this.sourceItemId,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['record_id'] = Variable<String>(recordId);
    map['name'] = Variable<String>(name);
    map['item_category'] = Variable<String>(itemCategory);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['weight'] = Variable<int>(weight);
    map['purity'] = Variable<int>(purity);
    {
      map['rate'] = Variable<int>($LedgerItemsTable.$converterrate.toSql(rate));
    }
    {
      map['item_value'] = Variable<int>(
        $LedgerItemsTable.$converteritemValue.toSql(itemValue),
      );
    }
    map['lend_percentage'] = Variable<int>(lendPercentage);
    {
      map['lendable_amount'] = Variable<int>(
        $LedgerItemsTable.$converterlendableAmount.toSql(lendableAmount),
      );
    }
    if (!nullToAbsent || sourceItemId != null) {
      map['source_item_id'] = Variable<String>(sourceItemId);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  LedgerItemsCompanion toCompanion(bool nullToAbsent) {
    return LedgerItemsCompanion(
      id: Value(id),
      recordId: Value(recordId),
      name: Value(name),
      itemCategory: Value(itemCategory),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      weight: Value(weight),
      purity: Value(purity),
      rate: Value(rate),
      itemValue: Value(itemValue),
      lendPercentage: Value(lendPercentage),
      lendableAmount: Value(lendableAmount),
      sourceItemId: sourceItemId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceItemId),
      sortOrder: Value(sortOrder),
    );
  }

  factory LedgerItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LedgerItem(
      id: serializer.fromJson<String>(json['id']),
      recordId: serializer.fromJson<String>(json['recordId']),
      name: serializer.fromJson<String>(json['name']),
      itemCategory: serializer.fromJson<String>(json['itemCategory']),
      description: serializer.fromJson<String?>(json['description']),
      weight: serializer.fromJson<int>(json['weight']),
      purity: serializer.fromJson<int>(json['purity']),
      rate: serializer.fromJson<Money>(json['rate']),
      itemValue: serializer.fromJson<Money>(json['itemValue']),
      lendPercentage: serializer.fromJson<int>(json['lendPercentage']),
      lendableAmount: serializer.fromJson<Money>(json['lendableAmount']),
      sourceItemId: serializer.fromJson<String?>(json['sourceItemId']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'recordId': serializer.toJson<String>(recordId),
      'name': serializer.toJson<String>(name),
      'itemCategory': serializer.toJson<String>(itemCategory),
      'description': serializer.toJson<String?>(description),
      'weight': serializer.toJson<int>(weight),
      'purity': serializer.toJson<int>(purity),
      'rate': serializer.toJson<Money>(rate),
      'itemValue': serializer.toJson<Money>(itemValue),
      'lendPercentage': serializer.toJson<int>(lendPercentage),
      'lendableAmount': serializer.toJson<Money>(lendableAmount),
      'sourceItemId': serializer.toJson<String?>(sourceItemId),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  LedgerItem copyWith({
    String? id,
    String? recordId,
    String? name,
    String? itemCategory,
    Value<String?> description = const Value.absent(),
    int? weight,
    int? purity,
    Money? rate,
    Money? itemValue,
    int? lendPercentage,
    Money? lendableAmount,
    Value<String?> sourceItemId = const Value.absent(),
    int? sortOrder,
  }) => LedgerItem(
    id: id ?? this.id,
    recordId: recordId ?? this.recordId,
    name: name ?? this.name,
    itemCategory: itemCategory ?? this.itemCategory,
    description: description.present ? description.value : this.description,
    weight: weight ?? this.weight,
    purity: purity ?? this.purity,
    rate: rate ?? this.rate,
    itemValue: itemValue ?? this.itemValue,
    lendPercentage: lendPercentage ?? this.lendPercentage,
    lendableAmount: lendableAmount ?? this.lendableAmount,
    sourceItemId: sourceItemId.present ? sourceItemId.value : this.sourceItemId,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  LedgerItem copyWithCompanion(LedgerItemsCompanion data) {
    return LedgerItem(
      id: data.id.present ? data.id.value : this.id,
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      name: data.name.present ? data.name.value : this.name,
      itemCategory: data.itemCategory.present
          ? data.itemCategory.value
          : this.itemCategory,
      description: data.description.present
          ? data.description.value
          : this.description,
      weight: data.weight.present ? data.weight.value : this.weight,
      purity: data.purity.present ? data.purity.value : this.purity,
      rate: data.rate.present ? data.rate.value : this.rate,
      itemValue: data.itemValue.present ? data.itemValue.value : this.itemValue,
      lendPercentage: data.lendPercentage.present
          ? data.lendPercentage.value
          : this.lendPercentage,
      lendableAmount: data.lendableAmount.present
          ? data.lendableAmount.value
          : this.lendableAmount,
      sourceItemId: data.sourceItemId.present
          ? data.sourceItemId.value
          : this.sourceItemId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LedgerItem(')
          ..write('id: $id, ')
          ..write('recordId: $recordId, ')
          ..write('name: $name, ')
          ..write('itemCategory: $itemCategory, ')
          ..write('description: $description, ')
          ..write('weight: $weight, ')
          ..write('purity: $purity, ')
          ..write('rate: $rate, ')
          ..write('itemValue: $itemValue, ')
          ..write('lendPercentage: $lendPercentage, ')
          ..write('lendableAmount: $lendableAmount, ')
          ..write('sourceItemId: $sourceItemId, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    recordId,
    name,
    itemCategory,
    description,
    weight,
    purity,
    rate,
    itemValue,
    lendPercentage,
    lendableAmount,
    sourceItemId,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LedgerItem &&
          other.id == this.id &&
          other.recordId == this.recordId &&
          other.name == this.name &&
          other.itemCategory == this.itemCategory &&
          other.description == this.description &&
          other.weight == this.weight &&
          other.purity == this.purity &&
          other.rate == this.rate &&
          other.itemValue == this.itemValue &&
          other.lendPercentage == this.lendPercentage &&
          other.lendableAmount == this.lendableAmount &&
          other.sourceItemId == this.sourceItemId &&
          other.sortOrder == this.sortOrder);
}

class LedgerItemsCompanion extends UpdateCompanion<LedgerItem> {
  final Value<String> id;
  final Value<String> recordId;
  final Value<String> name;
  final Value<String> itemCategory;
  final Value<String?> description;
  final Value<int> weight;
  final Value<int> purity;
  final Value<Money> rate;
  final Value<Money> itemValue;
  final Value<int> lendPercentage;
  final Value<Money> lendableAmount;
  final Value<String?> sourceItemId;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const LedgerItemsCompanion({
    this.id = const Value.absent(),
    this.recordId = const Value.absent(),
    this.name = const Value.absent(),
    this.itemCategory = const Value.absent(),
    this.description = const Value.absent(),
    this.weight = const Value.absent(),
    this.purity = const Value.absent(),
    this.rate = const Value.absent(),
    this.itemValue = const Value.absent(),
    this.lendPercentage = const Value.absent(),
    this.lendableAmount = const Value.absent(),
    this.sourceItemId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LedgerItemsCompanion.insert({
    required String id,
    required String recordId,
    required String name,
    required String itemCategory,
    this.description = const Value.absent(),
    required int weight,
    required int purity,
    required Money rate,
    required Money itemValue,
    required int lendPercentage,
    required Money lendableAmount,
    this.sourceItemId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       recordId = Value(recordId),
       name = Value(name),
       itemCategory = Value(itemCategory),
       weight = Value(weight),
       purity = Value(purity),
       rate = Value(rate),
       itemValue = Value(itemValue),
       lendPercentage = Value(lendPercentage),
       lendableAmount = Value(lendableAmount);
  static Insertable<LedgerItem> custom({
    Expression<String>? id,
    Expression<String>? recordId,
    Expression<String>? name,
    Expression<String>? itemCategory,
    Expression<String>? description,
    Expression<int>? weight,
    Expression<int>? purity,
    Expression<int>? rate,
    Expression<int>? itemValue,
    Expression<int>? lendPercentage,
    Expression<int>? lendableAmount,
    Expression<String>? sourceItemId,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (recordId != null) 'record_id': recordId,
      if (name != null) 'name': name,
      if (itemCategory != null) 'item_category': itemCategory,
      if (description != null) 'description': description,
      if (weight != null) 'weight': weight,
      if (purity != null) 'purity': purity,
      if (rate != null) 'rate': rate,
      if (itemValue != null) 'item_value': itemValue,
      if (lendPercentage != null) 'lend_percentage': lendPercentage,
      if (lendableAmount != null) 'lendable_amount': lendableAmount,
      if (sourceItemId != null) 'source_item_id': sourceItemId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LedgerItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? recordId,
    Value<String>? name,
    Value<String>? itemCategory,
    Value<String?>? description,
    Value<int>? weight,
    Value<int>? purity,
    Value<Money>? rate,
    Value<Money>? itemValue,
    Value<int>? lendPercentage,
    Value<Money>? lendableAmount,
    Value<String?>? sourceItemId,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return LedgerItemsCompanion(
      id: id ?? this.id,
      recordId: recordId ?? this.recordId,
      name: name ?? this.name,
      itemCategory: itemCategory ?? this.itemCategory,
      description: description ?? this.description,
      weight: weight ?? this.weight,
      purity: purity ?? this.purity,
      rate: rate ?? this.rate,
      itemValue: itemValue ?? this.itemValue,
      lendPercentage: lendPercentage ?? this.lendPercentage,
      lendableAmount: lendableAmount ?? this.lendableAmount,
      sourceItemId: sourceItemId ?? this.sourceItemId,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (itemCategory.present) {
      map['item_category'] = Variable<String>(itemCategory.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (weight.present) {
      map['weight'] = Variable<int>(weight.value);
    }
    if (purity.present) {
      map['purity'] = Variable<int>(purity.value);
    }
    if (rate.present) {
      map['rate'] = Variable<int>(
        $LedgerItemsTable.$converterrate.toSql(rate.value),
      );
    }
    if (itemValue.present) {
      map['item_value'] = Variable<int>(
        $LedgerItemsTable.$converteritemValue.toSql(itemValue.value),
      );
    }
    if (lendPercentage.present) {
      map['lend_percentage'] = Variable<int>(lendPercentage.value);
    }
    if (lendableAmount.present) {
      map['lendable_amount'] = Variable<int>(
        $LedgerItemsTable.$converterlendableAmount.toSql(lendableAmount.value),
      );
    }
    if (sourceItemId.present) {
      map['source_item_id'] = Variable<String>(sourceItemId.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LedgerItemsCompanion(')
          ..write('id: $id, ')
          ..write('recordId: $recordId, ')
          ..write('name: $name, ')
          ..write('itemCategory: $itemCategory, ')
          ..write('description: $description, ')
          ..write('weight: $weight, ')
          ..write('purity: $purity, ')
          ..write('rate: $rate, ')
          ..write('itemValue: $itemValue, ')
          ..write('lendPercentage: $lendPercentage, ')
          ..write('lendableAmount: $lendableAmount, ')
          ..write('sourceItemId: $sourceItemId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ItemImagesTable extends ItemImages
    with TableInfo<$ItemImagesTable, ItemImage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ItemImagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES ledger_items (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _fileMeta = const VerificationMeta('file');
  @override
  late final GeneratedColumn<String> file = GeneratedColumn<String>(
    'file',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    itemId,
    file,
    createdAt,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'item_images';
  @override
  VerificationContext validateIntegrity(
    Insertable<ItemImage> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('file')) {
      context.handle(
        _fileMeta,
        file.isAcceptableOrUnknown(data['file']!, _fileMeta),
      );
    } else if (isInserting) {
      context.missing(_fileMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ItemImage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ItemImage(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      file: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $ItemImagesTable createAlias(String alias) {
    return $ItemImagesTable(attachedDatabase, alias);
  }
}

class ItemImage extends DataClass implements Insertable<ItemImage> {
  final String id;
  final String itemId;
  final String file;
  final int createdAt;
  final int sortOrder;
  const ItemImage({
    required this.id,
    required this.itemId,
    required this.file,
    required this.createdAt,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['item_id'] = Variable<String>(itemId);
    map['file'] = Variable<String>(file);
    map['created_at'] = Variable<int>(createdAt);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  ItemImagesCompanion toCompanion(bool nullToAbsent) {
    return ItemImagesCompanion(
      id: Value(id),
      itemId: Value(itemId),
      file: Value(file),
      createdAt: Value(createdAt),
      sortOrder: Value(sortOrder),
    );
  }

  factory ItemImage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ItemImage(
      id: serializer.fromJson<String>(json['id']),
      itemId: serializer.fromJson<String>(json['itemId']),
      file: serializer.fromJson<String>(json['file']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'itemId': serializer.toJson<String>(itemId),
      'file': serializer.toJson<String>(file),
      'createdAt': serializer.toJson<int>(createdAt),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  ItemImage copyWith({
    String? id,
    String? itemId,
    String? file,
    int? createdAt,
    int? sortOrder,
  }) => ItemImage(
    id: id ?? this.id,
    itemId: itemId ?? this.itemId,
    file: file ?? this.file,
    createdAt: createdAt ?? this.createdAt,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  ItemImage copyWithCompanion(ItemImagesCompanion data) {
    return ItemImage(
      id: data.id.present ? data.id.value : this.id,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      file: data.file.present ? data.file.value : this.file,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ItemImage(')
          ..write('id: $id, ')
          ..write('itemId: $itemId, ')
          ..write('file: $file, ')
          ..write('createdAt: $createdAt, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, itemId, file, createdAt, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ItemImage &&
          other.id == this.id &&
          other.itemId == this.itemId &&
          other.file == this.file &&
          other.createdAt == this.createdAt &&
          other.sortOrder == this.sortOrder);
}

class ItemImagesCompanion extends UpdateCompanion<ItemImage> {
  final Value<String> id;
  final Value<String> itemId;
  final Value<String> file;
  final Value<int> createdAt;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const ItemImagesCompanion({
    this.id = const Value.absent(),
    this.itemId = const Value.absent(),
    this.file = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ItemImagesCompanion.insert({
    required String id,
    required String itemId,
    required String file,
    required int createdAt,
    required int sortOrder,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       itemId = Value(itemId),
       file = Value(file),
       createdAt = Value(createdAt),
       sortOrder = Value(sortOrder);
  static Insertable<ItemImage> custom({
    Expression<String>? id,
    Expression<String>? itemId,
    Expression<String>? file,
    Expression<int>? createdAt,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (itemId != null) 'item_id': itemId,
      if (file != null) 'file': file,
      if (createdAt != null) 'created_at': createdAt,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ItemImagesCompanion copyWith({
    Value<String>? id,
    Value<String>? itemId,
    Value<String>? file,
    Value<int>? createdAt,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return ItemImagesCompanion(
      id: id ?? this.id,
      itemId: itemId ?? this.itemId,
      file: file ?? this.file,
      createdAt: createdAt ?? this.createdAt,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (file.present) {
      map['file'] = Variable<String>(file.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ItemImagesCompanion(')
          ..write('id: $id, ')
          ..write('itemId: $itemId, ')
          ..write('file: $file, ')
          ..write('createdAt: $createdAt, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PaymentsTable extends Payments with TableInfo<$PaymentsTable, Payment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PaymentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordIdMeta = const VerificationMeta(
    'recordId',
  );
  @override
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
    'record_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES records (id) ON DELETE CASCADE',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<Money, int> amount =
      GeneratedColumn<int>(
        'amount',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<Money>($PaymentsTable.$converteramount);
  @override
  late final GeneratedColumnWithTypeConverter<DateOnly, String> date =
      GeneratedColumn<String>(
        'date',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DateOnly>($PaymentsTable.$converterdate);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<Money, int> interestPaid =
      GeneratedColumn<int>(
        'interest_paid',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<Money>($PaymentsTable.$converterinterestPaid);
  @override
  late final GeneratedColumnWithTypeConverter<Money, int> principalPaid =
      GeneratedColumn<int>(
        'principal_paid',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<Money>($PaymentsTable.$converterprincipalPaid);
  static const VerificationMeta _paymentIdMeta = const VerificationMeta(
    'paymentId',
  );
  @override
  late final GeneratedColumn<String> paymentId = GeneratedColumn<String>(
    'payment_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    recordId,
    amount,
    date,
    notes,
    interestPaid,
    principalPaid,
    paymentId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'payments';
  @override
  VerificationContext validateIntegrity(
    Insertable<Payment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('record_id')) {
      context.handle(
        _recordIdMeta,
        recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta),
      );
    } else if (isInserting) {
      context.missing(_recordIdMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('payment_id')) {
      context.handle(
        _paymentIdMeta,
        paymentId.isAcceptableOrUnknown(data['payment_id']!, _paymentIdMeta),
      );
    } else if (isInserting) {
      context.missing(_paymentIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Payment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Payment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      recordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_id'],
      )!,
      amount: $PaymentsTable.$converteramount.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}amount'],
        )!,
      ),
      date: $PaymentsTable.$converterdate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}date'],
        )!,
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      interestPaid: $PaymentsTable.$converterinterestPaid.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}interest_paid'],
        )!,
      ),
      principalPaid: $PaymentsTable.$converterprincipalPaid.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}principal_paid'],
        )!,
      ),
      paymentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payment_id'],
      )!,
    );
  }

  @override
  $PaymentsTable createAlias(String alias) {
    return $PaymentsTable(attachedDatabase, alias);
  }

  static TypeConverter<Money, int> $converteramount = const MoneyConverter();
  static TypeConverter<DateOnly, String> $converterdate =
      const DriftDateOnlyConverter();
  static TypeConverter<Money, int> $converterinterestPaid =
      const MoneyConverter();
  static TypeConverter<Money, int> $converterprincipalPaid =
      const MoneyConverter();
}

class Payment extends DataClass implements Insertable<Payment> {
  final String id;
  final String recordId;
  final Money amount;
  final DateOnly date;
  final String? notes;
  final Money interestPaid;
  final Money principalPaid;
  final String paymentId;
  const Payment({
    required this.id,
    required this.recordId,
    required this.amount,
    required this.date,
    this.notes,
    required this.interestPaid,
    required this.principalPaid,
    required this.paymentId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['record_id'] = Variable<String>(recordId);
    {
      map['amount'] = Variable<int>(
        $PaymentsTable.$converteramount.toSql(amount),
      );
    }
    {
      map['date'] = Variable<String>($PaymentsTable.$converterdate.toSql(date));
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    {
      map['interest_paid'] = Variable<int>(
        $PaymentsTable.$converterinterestPaid.toSql(interestPaid),
      );
    }
    {
      map['principal_paid'] = Variable<int>(
        $PaymentsTable.$converterprincipalPaid.toSql(principalPaid),
      );
    }
    map['payment_id'] = Variable<String>(paymentId);
    return map;
  }

  PaymentsCompanion toCompanion(bool nullToAbsent) {
    return PaymentsCompanion(
      id: Value(id),
      recordId: Value(recordId),
      amount: Value(amount),
      date: Value(date),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      interestPaid: Value(interestPaid),
      principalPaid: Value(principalPaid),
      paymentId: Value(paymentId),
    );
  }

  factory Payment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Payment(
      id: serializer.fromJson<String>(json['id']),
      recordId: serializer.fromJson<String>(json['recordId']),
      amount: serializer.fromJson<Money>(json['amount']),
      date: serializer.fromJson<DateOnly>(json['date']),
      notes: serializer.fromJson<String?>(json['notes']),
      interestPaid: serializer.fromJson<Money>(json['interestPaid']),
      principalPaid: serializer.fromJson<Money>(json['principalPaid']),
      paymentId: serializer.fromJson<String>(json['paymentId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'recordId': serializer.toJson<String>(recordId),
      'amount': serializer.toJson<Money>(amount),
      'date': serializer.toJson<DateOnly>(date),
      'notes': serializer.toJson<String?>(notes),
      'interestPaid': serializer.toJson<Money>(interestPaid),
      'principalPaid': serializer.toJson<Money>(principalPaid),
      'paymentId': serializer.toJson<String>(paymentId),
    };
  }

  Payment copyWith({
    String? id,
    String? recordId,
    Money? amount,
    DateOnly? date,
    Value<String?> notes = const Value.absent(),
    Money? interestPaid,
    Money? principalPaid,
    String? paymentId,
  }) => Payment(
    id: id ?? this.id,
    recordId: recordId ?? this.recordId,
    amount: amount ?? this.amount,
    date: date ?? this.date,
    notes: notes.present ? notes.value : this.notes,
    interestPaid: interestPaid ?? this.interestPaid,
    principalPaid: principalPaid ?? this.principalPaid,
    paymentId: paymentId ?? this.paymentId,
  );
  Payment copyWithCompanion(PaymentsCompanion data) {
    return Payment(
      id: data.id.present ? data.id.value : this.id,
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      amount: data.amount.present ? data.amount.value : this.amount,
      date: data.date.present ? data.date.value : this.date,
      notes: data.notes.present ? data.notes.value : this.notes,
      interestPaid: data.interestPaid.present
          ? data.interestPaid.value
          : this.interestPaid,
      principalPaid: data.principalPaid.present
          ? data.principalPaid.value
          : this.principalPaid,
      paymentId: data.paymentId.present ? data.paymentId.value : this.paymentId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Payment(')
          ..write('id: $id, ')
          ..write('recordId: $recordId, ')
          ..write('amount: $amount, ')
          ..write('date: $date, ')
          ..write('notes: $notes, ')
          ..write('interestPaid: $interestPaid, ')
          ..write('principalPaid: $principalPaid, ')
          ..write('paymentId: $paymentId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    recordId,
    amount,
    date,
    notes,
    interestPaid,
    principalPaid,
    paymentId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Payment &&
          other.id == this.id &&
          other.recordId == this.recordId &&
          other.amount == this.amount &&
          other.date == this.date &&
          other.notes == this.notes &&
          other.interestPaid == this.interestPaid &&
          other.principalPaid == this.principalPaid &&
          other.paymentId == this.paymentId);
}

class PaymentsCompanion extends UpdateCompanion<Payment> {
  final Value<String> id;
  final Value<String> recordId;
  final Value<Money> amount;
  final Value<DateOnly> date;
  final Value<String?> notes;
  final Value<Money> interestPaid;
  final Value<Money> principalPaid;
  final Value<String> paymentId;
  final Value<int> rowid;
  const PaymentsCompanion({
    this.id = const Value.absent(),
    this.recordId = const Value.absent(),
    this.amount = const Value.absent(),
    this.date = const Value.absent(),
    this.notes = const Value.absent(),
    this.interestPaid = const Value.absent(),
    this.principalPaid = const Value.absent(),
    this.paymentId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PaymentsCompanion.insert({
    required String id,
    required String recordId,
    required Money amount,
    required DateOnly date,
    this.notes = const Value.absent(),
    required Money interestPaid,
    required Money principalPaid,
    required String paymentId,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       recordId = Value(recordId),
       amount = Value(amount),
       date = Value(date),
       interestPaid = Value(interestPaid),
       principalPaid = Value(principalPaid),
       paymentId = Value(paymentId);
  static Insertable<Payment> custom({
    Expression<String>? id,
    Expression<String>? recordId,
    Expression<int>? amount,
    Expression<String>? date,
    Expression<String>? notes,
    Expression<int>? interestPaid,
    Expression<int>? principalPaid,
    Expression<String>? paymentId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (recordId != null) 'record_id': recordId,
      if (amount != null) 'amount': amount,
      if (date != null) 'date': date,
      if (notes != null) 'notes': notes,
      if (interestPaid != null) 'interest_paid': interestPaid,
      if (principalPaid != null) 'principal_paid': principalPaid,
      if (paymentId != null) 'payment_id': paymentId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PaymentsCompanion copyWith({
    Value<String>? id,
    Value<String>? recordId,
    Value<Money>? amount,
    Value<DateOnly>? date,
    Value<String?>? notes,
    Value<Money>? interestPaid,
    Value<Money>? principalPaid,
    Value<String>? paymentId,
    Value<int>? rowid,
  }) {
    return PaymentsCompanion(
      id: id ?? this.id,
      recordId: recordId ?? this.recordId,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      interestPaid: interestPaid ?? this.interestPaid,
      principalPaid: principalPaid ?? this.principalPaid,
      paymentId: paymentId ?? this.paymentId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (amount.present) {
      map['amount'] = Variable<int>(
        $PaymentsTable.$converteramount.toSql(amount.value),
      );
    }
    if (date.present) {
      map['date'] = Variable<String>(
        $PaymentsTable.$converterdate.toSql(date.value),
      );
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (interestPaid.present) {
      map['interest_paid'] = Variable<int>(
        $PaymentsTable.$converterinterestPaid.toSql(interestPaid.value),
      );
    }
    if (principalPaid.present) {
      map['principal_paid'] = Variable<int>(
        $PaymentsTable.$converterprincipalPaid.toSql(principalPaid.value),
      );
    }
    if (paymentId.present) {
      map['payment_id'] = Variable<String>(paymentId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PaymentsCompanion(')
          ..write('id: $id, ')
          ..write('recordId: $recordId, ')
          ..write('amount: $amount, ')
          ..write('date: $date, ')
          ..write('notes: $notes, ')
          ..write('interestPaid: $interestPaid, ')
          ..write('principalPaid: $principalPaid, ')
          ..write('paymentId: $paymentId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AdvancesTable extends Advances with TableInfo<$AdvancesTable, Advance> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AdvancesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordIdMeta = const VerificationMeta(
    'recordId',
  );
  @override
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
    'record_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES records (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _advanceIdMeta = const VerificationMeta(
    'advanceId',
  );
  @override
  late final GeneratedColumn<String> advanceId = GeneratedColumn<String>(
    'advance_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  @override
  late final GeneratedColumnWithTypeConverter<Money, int> amount =
      GeneratedColumn<int>(
        'amount',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<Money>($AdvancesTable.$converteramount);
  @override
  late final GeneratedColumnWithTypeConverter<DateOnly, String> date =
      GeneratedColumn<String>(
        'date',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DateOnly>($AdvancesTable.$converterdate);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    recordId,
    advanceId,
    amount,
    date,
    notes,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'advances';
  @override
  VerificationContext validateIntegrity(
    Insertable<Advance> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('record_id')) {
      context.handle(
        _recordIdMeta,
        recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta),
      );
    } else if (isInserting) {
      context.missing(_recordIdMeta);
    }
    if (data.containsKey('advance_id')) {
      context.handle(
        _advanceIdMeta,
        advanceId.isAcceptableOrUnknown(data['advance_id']!, _advanceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_advanceIdMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Advance map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Advance(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      recordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_id'],
      )!,
      advanceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}advance_id'],
      )!,
      amount: $AdvancesTable.$converteramount.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}amount'],
        )!,
      ),
      date: $AdvancesTable.$converterdate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}date'],
        )!,
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $AdvancesTable createAlias(String alias) {
    return $AdvancesTable(attachedDatabase, alias);
  }

  static TypeConverter<Money, int> $converteramount = const MoneyConverter();
  static TypeConverter<DateOnly, String> $converterdate =
      const DriftDateOnlyConverter();
}

class Advance extends DataClass implements Insertable<Advance> {
  final String id;
  final String recordId;
  final String advanceId;
  final Money amount;
  final DateOnly date;
  final String? notes;
  final int createdAt;
  const Advance({
    required this.id,
    required this.recordId,
    required this.advanceId,
    required this.amount,
    required this.date,
    this.notes,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['record_id'] = Variable<String>(recordId);
    map['advance_id'] = Variable<String>(advanceId);
    {
      map['amount'] = Variable<int>(
        $AdvancesTable.$converteramount.toSql(amount),
      );
    }
    {
      map['date'] = Variable<String>($AdvancesTable.$converterdate.toSql(date));
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  AdvancesCompanion toCompanion(bool nullToAbsent) {
    return AdvancesCompanion(
      id: Value(id),
      recordId: Value(recordId),
      advanceId: Value(advanceId),
      amount: Value(amount),
      date: Value(date),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      createdAt: Value(createdAt),
    );
  }

  factory Advance.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Advance(
      id: serializer.fromJson<String>(json['id']),
      recordId: serializer.fromJson<String>(json['recordId']),
      advanceId: serializer.fromJson<String>(json['advanceId']),
      amount: serializer.fromJson<Money>(json['amount']),
      date: serializer.fromJson<DateOnly>(json['date']),
      notes: serializer.fromJson<String?>(json['notes']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'recordId': serializer.toJson<String>(recordId),
      'advanceId': serializer.toJson<String>(advanceId),
      'amount': serializer.toJson<Money>(amount),
      'date': serializer.toJson<DateOnly>(date),
      'notes': serializer.toJson<String?>(notes),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  Advance copyWith({
    String? id,
    String? recordId,
    String? advanceId,
    Money? amount,
    DateOnly? date,
    Value<String?> notes = const Value.absent(),
    int? createdAt,
  }) => Advance(
    id: id ?? this.id,
    recordId: recordId ?? this.recordId,
    advanceId: advanceId ?? this.advanceId,
    amount: amount ?? this.amount,
    date: date ?? this.date,
    notes: notes.present ? notes.value : this.notes,
    createdAt: createdAt ?? this.createdAt,
  );
  Advance copyWithCompanion(AdvancesCompanion data) {
    return Advance(
      id: data.id.present ? data.id.value : this.id,
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      advanceId: data.advanceId.present ? data.advanceId.value : this.advanceId,
      amount: data.amount.present ? data.amount.value : this.amount,
      date: data.date.present ? data.date.value : this.date,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Advance(')
          ..write('id: $id, ')
          ..write('recordId: $recordId, ')
          ..write('advanceId: $advanceId, ')
          ..write('amount: $amount, ')
          ..write('date: $date, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, recordId, advanceId, amount, date, notes, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Advance &&
          other.id == this.id &&
          other.recordId == this.recordId &&
          other.advanceId == this.advanceId &&
          other.amount == this.amount &&
          other.date == this.date &&
          other.notes == this.notes &&
          other.createdAt == this.createdAt);
}

class AdvancesCompanion extends UpdateCompanion<Advance> {
  final Value<String> id;
  final Value<String> recordId;
  final Value<String> advanceId;
  final Value<Money> amount;
  final Value<DateOnly> date;
  final Value<String?> notes;
  final Value<int> createdAt;
  final Value<int> rowid;
  const AdvancesCompanion({
    this.id = const Value.absent(),
    this.recordId = const Value.absent(),
    this.advanceId = const Value.absent(),
    this.amount = const Value.absent(),
    this.date = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AdvancesCompanion.insert({
    required String id,
    required String recordId,
    required String advanceId,
    required Money amount,
    required DateOnly date,
    this.notes = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       recordId = Value(recordId),
       advanceId = Value(advanceId),
       amount = Value(amount),
       date = Value(date),
       createdAt = Value(createdAt);
  static Insertable<Advance> custom({
    Expression<String>? id,
    Expression<String>? recordId,
    Expression<String>? advanceId,
    Expression<int>? amount,
    Expression<String>? date,
    Expression<String>? notes,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (recordId != null) 'record_id': recordId,
      if (advanceId != null) 'advance_id': advanceId,
      if (amount != null) 'amount': amount,
      if (date != null) 'date': date,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AdvancesCompanion copyWith({
    Value<String>? id,
    Value<String>? recordId,
    Value<String>? advanceId,
    Value<Money>? amount,
    Value<DateOnly>? date,
    Value<String?>? notes,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return AdvancesCompanion(
      id: id ?? this.id,
      recordId: recordId ?? this.recordId,
      advanceId: advanceId ?? this.advanceId,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (advanceId.present) {
      map['advance_id'] = Variable<String>(advanceId.value);
    }
    if (amount.present) {
      map['amount'] = Variable<int>(
        $AdvancesTable.$converteramount.toSql(amount.value),
      );
    }
    if (date.present) {
      map['date'] = Variable<String>(
        $AdvancesTable.$converterdate.toSql(date.value),
      );
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AdvancesCompanion(')
          ..write('id: $id, ')
          ..write('recordId: $recordId, ')
          ..write('advanceId: $advanceId, ')
          ..write('amount: $amount, ')
          ..write('date: $date, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings with TableInfo<$SettingsTable, Setting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
    'phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addressMeta = const VerificationMeta(
    'address',
  );
  @override
  late final GeneratedColumn<String> address = GeneratedColumn<String>(
    'address',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _defaultInterestRateMeta =
      const VerificationMeta('defaultInterestRate');
  @override
  late final GeneratedColumn<int> defaultInterestRate = GeneratedColumn<int>(
    'default_interest_rate',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _defaultItemCategoryMeta =
      const VerificationMeta('defaultItemCategory');
  @override
  late final GeneratedColumn<String> defaultItemCategory =
      GeneratedColumn<String>(
        'default_item_category',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant(defaultBuiltInItemCategory),
      );
  static const VerificationMeta _lastBackupAtMeta = const VerificationMeta(
    'lastBackupAt',
  );
  @override
  late final GeneratedColumn<int> lastBackupAt = GeneratedColumn<int>(
    'last_backup_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dataRevisionMeta = const VerificationMeta(
    'dataRevision',
  );
  @override
  late final GeneratedColumn<int> dataRevision = GeneratedColumn<int>(
    'data_revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _backedUpRevisionMeta = const VerificationMeta(
    'backedUpRevision',
  );
  @override
  late final GeneratedColumn<int> backedUpRevision = GeneratedColumn<int>(
    'backed_up_revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastBackupErrorMeta = const VerificationMeta(
    'lastBackupError',
  );
  @override
  late final GeneratedColumn<String> lastBackupError = GeneratedColumn<String>(
    'last_backup_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _autoBackupEnabledMeta = const VerificationMeta(
    'autoBackupEnabled',
  );
  @override
  late final GeneratedColumn<bool> autoBackupEnabled = GeneratedColumn<bool>(
    'auto_backup_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auto_backup_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _restoreTokenMeta = const VerificationMeta(
    'restoreToken',
  );
  @override
  late final GeneratedColumn<String> restoreToken = GeneratedColumn<String>(
    'restore_token',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastDataBackupFileMeta =
      const VerificationMeta('lastDataBackupFile');
  @override
  late final GeneratedColumn<String> lastDataBackupFile =
      GeneratedColumn<String>(
        'last_data_backup_file',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _deviceTagMeta = const VerificationMeta(
    'deviceTag',
  );
  @override
  late final GeneratedColumn<String> deviceTag = GeneratedColumn<String>(
    'device_tag',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _backupFolderMeta = const VerificationMeta(
    'backupFolder',
  );
  @override
  late final GeneratedColumn<String> backupFolder = GeneratedColumn<String>(
    'backup_folder',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _appLockEnabledMeta = const VerificationMeta(
    'appLockEnabled',
  );
  @override
  late final GeneratedColumn<bool> appLockEnabled = GeneratedColumn<bool>(
    'app_lock_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("app_lock_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lockTimeoutMinutesMeta =
      const VerificationMeta('lockTimeoutMinutes');
  @override
  late final GeneratedColumn<int> lockTimeoutMinutes = GeneratedColumn<int>(
    'lock_timeout_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(5),
  );
  static const VerificationMeta _notificationDetailMeta =
      const VerificationMeta('notificationDetail');
  @override
  late final GeneratedColumn<bool> notificationDetail = GeneratedColumn<bool>(
    'notification_detail',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("notification_detail" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dbSuspectMeta = const VerificationMeta(
    'dbSuspect',
  );
  @override
  late final GeneratedColumn<bool> dbSuspect = GeneratedColumn<bool>(
    'db_suspect',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("db_suspect" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastDataCheckAtMeta = const VerificationMeta(
    'lastDataCheckAt',
  );
  @override
  late final GeneratedColumn<int> lastDataCheckAt = GeneratedColumn<int>(
    'last_data_check_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastDataCheckIssuesMeta =
      const VerificationMeta('lastDataCheckIssues');
  @override
  late final GeneratedColumn<int> lastDataCheckIssues = GeneratedColumn<int>(
    'last_data_check_issues',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _backupEncryptionEnabledMeta =
      const VerificationMeta('backupEncryptionEnabled');
  @override
  late final GeneratedColumn<bool> backupEncryptionEnabled =
      GeneratedColumn<bool>(
        'backup_encryption_enabled',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("backup_encryption_enabled" IN (0, 1))',
        ),
        defaultValue: const Constant(false),
      );
  static const VerificationMeta _backupModeChosenMeta = const VerificationMeta(
    'backupModeChosen',
  );
  @override
  late final GeneratedColumn<bool> backupModeChosen = GeneratedColumn<bool>(
    'backup_mode_chosen',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("backup_mode_chosen" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lockPromptDismissedMeta =
      const VerificationMeta('lockPromptDismissed');
  @override
  late final GeneratedColumn<bool> lockPromptDismissed = GeneratedColumn<bool>(
    'lock_prompt_dismissed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("lock_prompt_dismissed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _auditRetentionMonthsMeta =
      const VerificationMeta('auditRetentionMonths');
  @override
  late final GeneratedColumn<int> auditRetentionMonths = GeneratedColumn<int>(
    'audit_retention_months',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(24),
  );
  static const VerificationMeta _lastAuditPurgeMonthMeta =
      const VerificationMeta('lastAuditPurgeMonth');
  @override
  late final GeneratedColumn<String> lastAuditPurgeMonth =
      GeneratedColumn<String>(
        'last_audit_purge_month',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    phone,
    address,
    defaultInterestRate,
    defaultItemCategory,
    lastBackupAt,
    dataRevision,
    backedUpRevision,
    lastBackupError,
    autoBackupEnabled,
    restoreToken,
    lastDataBackupFile,
    deviceTag,
    backupFolder,
    appLockEnabled,
    lockTimeoutMinutes,
    notificationDetail,
    dbSuspect,
    lastDataCheckAt,
    lastDataCheckIssues,
    backupEncryptionEnabled,
    backupModeChosen,
    lockPromptDismissed,
    auditRetentionMonths,
    lastAuditPurgeMonth,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<Setting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('phone')) {
      context.handle(
        _phoneMeta,
        phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta),
      );
    }
    if (data.containsKey('address')) {
      context.handle(
        _addressMeta,
        address.isAcceptableOrUnknown(data['address']!, _addressMeta),
      );
    }
    if (data.containsKey('default_interest_rate')) {
      context.handle(
        _defaultInterestRateMeta,
        defaultInterestRate.isAcceptableOrUnknown(
          data['default_interest_rate']!,
          _defaultInterestRateMeta,
        ),
      );
    }
    if (data.containsKey('default_item_category')) {
      context.handle(
        _defaultItemCategoryMeta,
        defaultItemCategory.isAcceptableOrUnknown(
          data['default_item_category']!,
          _defaultItemCategoryMeta,
        ),
      );
    }
    if (data.containsKey('last_backup_at')) {
      context.handle(
        _lastBackupAtMeta,
        lastBackupAt.isAcceptableOrUnknown(
          data['last_backup_at']!,
          _lastBackupAtMeta,
        ),
      );
    }
    if (data.containsKey('data_revision')) {
      context.handle(
        _dataRevisionMeta,
        dataRevision.isAcceptableOrUnknown(
          data['data_revision']!,
          _dataRevisionMeta,
        ),
      );
    }
    if (data.containsKey('backed_up_revision')) {
      context.handle(
        _backedUpRevisionMeta,
        backedUpRevision.isAcceptableOrUnknown(
          data['backed_up_revision']!,
          _backedUpRevisionMeta,
        ),
      );
    }
    if (data.containsKey('last_backup_error')) {
      context.handle(
        _lastBackupErrorMeta,
        lastBackupError.isAcceptableOrUnknown(
          data['last_backup_error']!,
          _lastBackupErrorMeta,
        ),
      );
    }
    if (data.containsKey('auto_backup_enabled')) {
      context.handle(
        _autoBackupEnabledMeta,
        autoBackupEnabled.isAcceptableOrUnknown(
          data['auto_backup_enabled']!,
          _autoBackupEnabledMeta,
        ),
      );
    }
    if (data.containsKey('restore_token')) {
      context.handle(
        _restoreTokenMeta,
        restoreToken.isAcceptableOrUnknown(
          data['restore_token']!,
          _restoreTokenMeta,
        ),
      );
    }
    if (data.containsKey('last_data_backup_file')) {
      context.handle(
        _lastDataBackupFileMeta,
        lastDataBackupFile.isAcceptableOrUnknown(
          data['last_data_backup_file']!,
          _lastDataBackupFileMeta,
        ),
      );
    }
    if (data.containsKey('device_tag')) {
      context.handle(
        _deviceTagMeta,
        deviceTag.isAcceptableOrUnknown(data['device_tag']!, _deviceTagMeta),
      );
    }
    if (data.containsKey('backup_folder')) {
      context.handle(
        _backupFolderMeta,
        backupFolder.isAcceptableOrUnknown(
          data['backup_folder']!,
          _backupFolderMeta,
        ),
      );
    }
    if (data.containsKey('app_lock_enabled')) {
      context.handle(
        _appLockEnabledMeta,
        appLockEnabled.isAcceptableOrUnknown(
          data['app_lock_enabled']!,
          _appLockEnabledMeta,
        ),
      );
    }
    if (data.containsKey('lock_timeout_minutes')) {
      context.handle(
        _lockTimeoutMinutesMeta,
        lockTimeoutMinutes.isAcceptableOrUnknown(
          data['lock_timeout_minutes']!,
          _lockTimeoutMinutesMeta,
        ),
      );
    }
    if (data.containsKey('notification_detail')) {
      context.handle(
        _notificationDetailMeta,
        notificationDetail.isAcceptableOrUnknown(
          data['notification_detail']!,
          _notificationDetailMeta,
        ),
      );
    }
    if (data.containsKey('db_suspect')) {
      context.handle(
        _dbSuspectMeta,
        dbSuspect.isAcceptableOrUnknown(data['db_suspect']!, _dbSuspectMeta),
      );
    }
    if (data.containsKey('last_data_check_at')) {
      context.handle(
        _lastDataCheckAtMeta,
        lastDataCheckAt.isAcceptableOrUnknown(
          data['last_data_check_at']!,
          _lastDataCheckAtMeta,
        ),
      );
    }
    if (data.containsKey('last_data_check_issues')) {
      context.handle(
        _lastDataCheckIssuesMeta,
        lastDataCheckIssues.isAcceptableOrUnknown(
          data['last_data_check_issues']!,
          _lastDataCheckIssuesMeta,
        ),
      );
    }
    if (data.containsKey('backup_encryption_enabled')) {
      context.handle(
        _backupEncryptionEnabledMeta,
        backupEncryptionEnabled.isAcceptableOrUnknown(
          data['backup_encryption_enabled']!,
          _backupEncryptionEnabledMeta,
        ),
      );
    }
    if (data.containsKey('backup_mode_chosen')) {
      context.handle(
        _backupModeChosenMeta,
        backupModeChosen.isAcceptableOrUnknown(
          data['backup_mode_chosen']!,
          _backupModeChosenMeta,
        ),
      );
    }
    if (data.containsKey('lock_prompt_dismissed')) {
      context.handle(
        _lockPromptDismissedMeta,
        lockPromptDismissed.isAcceptableOrUnknown(
          data['lock_prompt_dismissed']!,
          _lockPromptDismissedMeta,
        ),
      );
    }
    if (data.containsKey('audit_retention_months')) {
      context.handle(
        _auditRetentionMonthsMeta,
        auditRetentionMonths.isAcceptableOrUnknown(
          data['audit_retention_months']!,
          _auditRetentionMonthsMeta,
        ),
      );
    }
    if (data.containsKey('last_audit_purge_month')) {
      context.handle(
        _lastAuditPurgeMonthMeta,
        lastAuditPurgeMonth.isAcceptableOrUnknown(
          data['last_audit_purge_month']!,
          _lastAuditPurgeMonthMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Setting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Setting(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      phone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone'],
      ),
      address: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}address'],
      )!,
      defaultInterestRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}default_interest_rate'],
      )!,
      defaultItemCategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_item_category'],
      )!,
      lastBackupAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_backup_at'],
      ),
      dataRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}data_revision'],
      )!,
      backedUpRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}backed_up_revision'],
      )!,
      lastBackupError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_backup_error'],
      ),
      autoBackupEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auto_backup_enabled'],
      )!,
      restoreToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}restore_token'],
      ),
      lastDataBackupFile: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_data_backup_file'],
      ),
      deviceTag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_tag'],
      )!,
      backupFolder: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}backup_folder'],
      ),
      appLockEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}app_lock_enabled'],
      )!,
      lockTimeoutMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lock_timeout_minutes'],
      )!,
      notificationDetail: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}notification_detail'],
      )!,
      dbSuspect: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}db_suspect'],
      )!,
      lastDataCheckAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_data_check_at'],
      ),
      lastDataCheckIssues: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_data_check_issues'],
      ),
      backupEncryptionEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}backup_encryption_enabled'],
      )!,
      backupModeChosen: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}backup_mode_chosen'],
      )!,
      lockPromptDismissed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}lock_prompt_dismissed'],
      )!,
      auditRetentionMonths: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}audit_retention_months'],
      )!,
      lastAuditPurgeMonth: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_audit_purge_month'],
      ),
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class Setting extends DataClass implements Insertable<Setting> {
  final int id;
  final String name;
  final String? phone;
  final String address;
  final int defaultInterestRate;
  final String defaultItemCategory;
  final int? lastBackupAt;
  final int dataRevision;
  final int backedUpRevision;
  final String? lastBackupError;
  final bool autoBackupEnabled;
  final String? restoreToken;
  final String? lastDataBackupFile;
  final String deviceTag;
  final String? backupFolder;
  final bool appLockEnabled;
  final int lockTimeoutMinutes;
  final bool notificationDetail;
  final bool dbSuspect;
  final int? lastDataCheckAt;
  final int? lastDataCheckIssues;
  final bool backupEncryptionEnabled;
  final bool backupModeChosen;
  final bool lockPromptDismissed;
  final int auditRetentionMonths;
  final String? lastAuditPurgeMonth;
  const Setting({
    required this.id,
    required this.name,
    this.phone,
    required this.address,
    required this.defaultInterestRate,
    required this.defaultItemCategory,
    this.lastBackupAt,
    required this.dataRevision,
    required this.backedUpRevision,
    this.lastBackupError,
    required this.autoBackupEnabled,
    this.restoreToken,
    this.lastDataBackupFile,
    required this.deviceTag,
    this.backupFolder,
    required this.appLockEnabled,
    required this.lockTimeoutMinutes,
    required this.notificationDetail,
    required this.dbSuspect,
    this.lastDataCheckAt,
    this.lastDataCheckIssues,
    required this.backupEncryptionEnabled,
    required this.backupModeChosen,
    required this.lockPromptDismissed,
    required this.auditRetentionMonths,
    this.lastAuditPurgeMonth,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    map['address'] = Variable<String>(address);
    map['default_interest_rate'] = Variable<int>(defaultInterestRate);
    map['default_item_category'] = Variable<String>(defaultItemCategory);
    if (!nullToAbsent || lastBackupAt != null) {
      map['last_backup_at'] = Variable<int>(lastBackupAt);
    }
    map['data_revision'] = Variable<int>(dataRevision);
    map['backed_up_revision'] = Variable<int>(backedUpRevision);
    if (!nullToAbsent || lastBackupError != null) {
      map['last_backup_error'] = Variable<String>(lastBackupError);
    }
    map['auto_backup_enabled'] = Variable<bool>(autoBackupEnabled);
    if (!nullToAbsent || restoreToken != null) {
      map['restore_token'] = Variable<String>(restoreToken);
    }
    if (!nullToAbsent || lastDataBackupFile != null) {
      map['last_data_backup_file'] = Variable<String>(lastDataBackupFile);
    }
    map['device_tag'] = Variable<String>(deviceTag);
    if (!nullToAbsent || backupFolder != null) {
      map['backup_folder'] = Variable<String>(backupFolder);
    }
    map['app_lock_enabled'] = Variable<bool>(appLockEnabled);
    map['lock_timeout_minutes'] = Variable<int>(lockTimeoutMinutes);
    map['notification_detail'] = Variable<bool>(notificationDetail);
    map['db_suspect'] = Variable<bool>(dbSuspect);
    if (!nullToAbsent || lastDataCheckAt != null) {
      map['last_data_check_at'] = Variable<int>(lastDataCheckAt);
    }
    if (!nullToAbsent || lastDataCheckIssues != null) {
      map['last_data_check_issues'] = Variable<int>(lastDataCheckIssues);
    }
    map['backup_encryption_enabled'] = Variable<bool>(backupEncryptionEnabled);
    map['backup_mode_chosen'] = Variable<bool>(backupModeChosen);
    map['lock_prompt_dismissed'] = Variable<bool>(lockPromptDismissed);
    map['audit_retention_months'] = Variable<int>(auditRetentionMonths);
    if (!nullToAbsent || lastAuditPurgeMonth != null) {
      map['last_audit_purge_month'] = Variable<String>(lastAuditPurgeMonth);
    }
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(
      id: Value(id),
      name: Value(name),
      phone: phone == null && nullToAbsent
          ? const Value.absent()
          : Value(phone),
      address: Value(address),
      defaultInterestRate: Value(defaultInterestRate),
      defaultItemCategory: Value(defaultItemCategory),
      lastBackupAt: lastBackupAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastBackupAt),
      dataRevision: Value(dataRevision),
      backedUpRevision: Value(backedUpRevision),
      lastBackupError: lastBackupError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastBackupError),
      autoBackupEnabled: Value(autoBackupEnabled),
      restoreToken: restoreToken == null && nullToAbsent
          ? const Value.absent()
          : Value(restoreToken),
      lastDataBackupFile: lastDataBackupFile == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDataBackupFile),
      deviceTag: Value(deviceTag),
      backupFolder: backupFolder == null && nullToAbsent
          ? const Value.absent()
          : Value(backupFolder),
      appLockEnabled: Value(appLockEnabled),
      lockTimeoutMinutes: Value(lockTimeoutMinutes),
      notificationDetail: Value(notificationDetail),
      dbSuspect: Value(dbSuspect),
      lastDataCheckAt: lastDataCheckAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDataCheckAt),
      lastDataCheckIssues: lastDataCheckIssues == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDataCheckIssues),
      backupEncryptionEnabled: Value(backupEncryptionEnabled),
      backupModeChosen: Value(backupModeChosen),
      lockPromptDismissed: Value(lockPromptDismissed),
      auditRetentionMonths: Value(auditRetentionMonths),
      lastAuditPurgeMonth: lastAuditPurgeMonth == null && nullToAbsent
          ? const Value.absent()
          : Value(lastAuditPurgeMonth),
    );
  }

  factory Setting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Setting(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      phone: serializer.fromJson<String?>(json['phone']),
      address: serializer.fromJson<String>(json['address']),
      defaultInterestRate: serializer.fromJson<int>(
        json['defaultInterestRate'],
      ),
      defaultItemCategory: serializer.fromJson<String>(
        json['defaultItemCategory'],
      ),
      lastBackupAt: serializer.fromJson<int?>(json['lastBackupAt']),
      dataRevision: serializer.fromJson<int>(json['dataRevision']),
      backedUpRevision: serializer.fromJson<int>(json['backedUpRevision']),
      lastBackupError: serializer.fromJson<String?>(json['lastBackupError']),
      autoBackupEnabled: serializer.fromJson<bool>(json['autoBackupEnabled']),
      restoreToken: serializer.fromJson<String?>(json['restoreToken']),
      lastDataBackupFile: serializer.fromJson<String?>(
        json['lastDataBackupFile'],
      ),
      deviceTag: serializer.fromJson<String>(json['deviceTag']),
      backupFolder: serializer.fromJson<String?>(json['backupFolder']),
      appLockEnabled: serializer.fromJson<bool>(json['appLockEnabled']),
      lockTimeoutMinutes: serializer.fromJson<int>(json['lockTimeoutMinutes']),
      notificationDetail: serializer.fromJson<bool>(json['notificationDetail']),
      dbSuspect: serializer.fromJson<bool>(json['dbSuspect']),
      lastDataCheckAt: serializer.fromJson<int?>(json['lastDataCheckAt']),
      lastDataCheckIssues: serializer.fromJson<int?>(
        json['lastDataCheckIssues'],
      ),
      backupEncryptionEnabled: serializer.fromJson<bool>(
        json['backupEncryptionEnabled'],
      ),
      backupModeChosen: serializer.fromJson<bool>(json['backupModeChosen']),
      lockPromptDismissed: serializer.fromJson<bool>(
        json['lockPromptDismissed'],
      ),
      auditRetentionMonths: serializer.fromJson<int>(
        json['auditRetentionMonths'],
      ),
      lastAuditPurgeMonth: serializer.fromJson<String?>(
        json['lastAuditPurgeMonth'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'phone': serializer.toJson<String?>(phone),
      'address': serializer.toJson<String>(address),
      'defaultInterestRate': serializer.toJson<int>(defaultInterestRate),
      'defaultItemCategory': serializer.toJson<String>(defaultItemCategory),
      'lastBackupAt': serializer.toJson<int?>(lastBackupAt),
      'dataRevision': serializer.toJson<int>(dataRevision),
      'backedUpRevision': serializer.toJson<int>(backedUpRevision),
      'lastBackupError': serializer.toJson<String?>(lastBackupError),
      'autoBackupEnabled': serializer.toJson<bool>(autoBackupEnabled),
      'restoreToken': serializer.toJson<String?>(restoreToken),
      'lastDataBackupFile': serializer.toJson<String?>(lastDataBackupFile),
      'deviceTag': serializer.toJson<String>(deviceTag),
      'backupFolder': serializer.toJson<String?>(backupFolder),
      'appLockEnabled': serializer.toJson<bool>(appLockEnabled),
      'lockTimeoutMinutes': serializer.toJson<int>(lockTimeoutMinutes),
      'notificationDetail': serializer.toJson<bool>(notificationDetail),
      'dbSuspect': serializer.toJson<bool>(dbSuspect),
      'lastDataCheckAt': serializer.toJson<int?>(lastDataCheckAt),
      'lastDataCheckIssues': serializer.toJson<int?>(lastDataCheckIssues),
      'backupEncryptionEnabled': serializer.toJson<bool>(
        backupEncryptionEnabled,
      ),
      'backupModeChosen': serializer.toJson<bool>(backupModeChosen),
      'lockPromptDismissed': serializer.toJson<bool>(lockPromptDismissed),
      'auditRetentionMonths': serializer.toJson<int>(auditRetentionMonths),
      'lastAuditPurgeMonth': serializer.toJson<String?>(lastAuditPurgeMonth),
    };
  }

  Setting copyWith({
    int? id,
    String? name,
    Value<String?> phone = const Value.absent(),
    String? address,
    int? defaultInterestRate,
    String? defaultItemCategory,
    Value<int?> lastBackupAt = const Value.absent(),
    int? dataRevision,
    int? backedUpRevision,
    Value<String?> lastBackupError = const Value.absent(),
    bool? autoBackupEnabled,
    Value<String?> restoreToken = const Value.absent(),
    Value<String?> lastDataBackupFile = const Value.absent(),
    String? deviceTag,
    Value<String?> backupFolder = const Value.absent(),
    bool? appLockEnabled,
    int? lockTimeoutMinutes,
    bool? notificationDetail,
    bool? dbSuspect,
    Value<int?> lastDataCheckAt = const Value.absent(),
    Value<int?> lastDataCheckIssues = const Value.absent(),
    bool? backupEncryptionEnabled,
    bool? backupModeChosen,
    bool? lockPromptDismissed,
    int? auditRetentionMonths,
    Value<String?> lastAuditPurgeMonth = const Value.absent(),
  }) => Setting(
    id: id ?? this.id,
    name: name ?? this.name,
    phone: phone.present ? phone.value : this.phone,
    address: address ?? this.address,
    defaultInterestRate: defaultInterestRate ?? this.defaultInterestRate,
    defaultItemCategory: defaultItemCategory ?? this.defaultItemCategory,
    lastBackupAt: lastBackupAt.present ? lastBackupAt.value : this.lastBackupAt,
    dataRevision: dataRevision ?? this.dataRevision,
    backedUpRevision: backedUpRevision ?? this.backedUpRevision,
    lastBackupError: lastBackupError.present
        ? lastBackupError.value
        : this.lastBackupError,
    autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
    restoreToken: restoreToken.present ? restoreToken.value : this.restoreToken,
    lastDataBackupFile: lastDataBackupFile.present
        ? lastDataBackupFile.value
        : this.lastDataBackupFile,
    deviceTag: deviceTag ?? this.deviceTag,
    backupFolder: backupFolder.present ? backupFolder.value : this.backupFolder,
    appLockEnabled: appLockEnabled ?? this.appLockEnabled,
    lockTimeoutMinutes: lockTimeoutMinutes ?? this.lockTimeoutMinutes,
    notificationDetail: notificationDetail ?? this.notificationDetail,
    dbSuspect: dbSuspect ?? this.dbSuspect,
    lastDataCheckAt: lastDataCheckAt.present
        ? lastDataCheckAt.value
        : this.lastDataCheckAt,
    lastDataCheckIssues: lastDataCheckIssues.present
        ? lastDataCheckIssues.value
        : this.lastDataCheckIssues,
    backupEncryptionEnabled:
        backupEncryptionEnabled ?? this.backupEncryptionEnabled,
    backupModeChosen: backupModeChosen ?? this.backupModeChosen,
    lockPromptDismissed: lockPromptDismissed ?? this.lockPromptDismissed,
    auditRetentionMonths: auditRetentionMonths ?? this.auditRetentionMonths,
    lastAuditPurgeMonth: lastAuditPurgeMonth.present
        ? lastAuditPurgeMonth.value
        : this.lastAuditPurgeMonth,
  );
  Setting copyWithCompanion(SettingsCompanion data) {
    return Setting(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      phone: data.phone.present ? data.phone.value : this.phone,
      address: data.address.present ? data.address.value : this.address,
      defaultInterestRate: data.defaultInterestRate.present
          ? data.defaultInterestRate.value
          : this.defaultInterestRate,
      defaultItemCategory: data.defaultItemCategory.present
          ? data.defaultItemCategory.value
          : this.defaultItemCategory,
      lastBackupAt: data.lastBackupAt.present
          ? data.lastBackupAt.value
          : this.lastBackupAt,
      dataRevision: data.dataRevision.present
          ? data.dataRevision.value
          : this.dataRevision,
      backedUpRevision: data.backedUpRevision.present
          ? data.backedUpRevision.value
          : this.backedUpRevision,
      lastBackupError: data.lastBackupError.present
          ? data.lastBackupError.value
          : this.lastBackupError,
      autoBackupEnabled: data.autoBackupEnabled.present
          ? data.autoBackupEnabled.value
          : this.autoBackupEnabled,
      restoreToken: data.restoreToken.present
          ? data.restoreToken.value
          : this.restoreToken,
      lastDataBackupFile: data.lastDataBackupFile.present
          ? data.lastDataBackupFile.value
          : this.lastDataBackupFile,
      deviceTag: data.deviceTag.present ? data.deviceTag.value : this.deviceTag,
      backupFolder: data.backupFolder.present
          ? data.backupFolder.value
          : this.backupFolder,
      appLockEnabled: data.appLockEnabled.present
          ? data.appLockEnabled.value
          : this.appLockEnabled,
      lockTimeoutMinutes: data.lockTimeoutMinutes.present
          ? data.lockTimeoutMinutes.value
          : this.lockTimeoutMinutes,
      notificationDetail: data.notificationDetail.present
          ? data.notificationDetail.value
          : this.notificationDetail,
      dbSuspect: data.dbSuspect.present ? data.dbSuspect.value : this.dbSuspect,
      lastDataCheckAt: data.lastDataCheckAt.present
          ? data.lastDataCheckAt.value
          : this.lastDataCheckAt,
      lastDataCheckIssues: data.lastDataCheckIssues.present
          ? data.lastDataCheckIssues.value
          : this.lastDataCheckIssues,
      backupEncryptionEnabled: data.backupEncryptionEnabled.present
          ? data.backupEncryptionEnabled.value
          : this.backupEncryptionEnabled,
      backupModeChosen: data.backupModeChosen.present
          ? data.backupModeChosen.value
          : this.backupModeChosen,
      lockPromptDismissed: data.lockPromptDismissed.present
          ? data.lockPromptDismissed.value
          : this.lockPromptDismissed,
      auditRetentionMonths: data.auditRetentionMonths.present
          ? data.auditRetentionMonths.value
          : this.auditRetentionMonths,
      lastAuditPurgeMonth: data.lastAuditPurgeMonth.present
          ? data.lastAuditPurgeMonth.value
          : this.lastAuditPurgeMonth,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Setting(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('address: $address, ')
          ..write('defaultInterestRate: $defaultInterestRate, ')
          ..write('defaultItemCategory: $defaultItemCategory, ')
          ..write('lastBackupAt: $lastBackupAt, ')
          ..write('dataRevision: $dataRevision, ')
          ..write('backedUpRevision: $backedUpRevision, ')
          ..write('lastBackupError: $lastBackupError, ')
          ..write('autoBackupEnabled: $autoBackupEnabled, ')
          ..write('restoreToken: $restoreToken, ')
          ..write('lastDataBackupFile: $lastDataBackupFile, ')
          ..write('deviceTag: $deviceTag, ')
          ..write('backupFolder: $backupFolder, ')
          ..write('appLockEnabled: $appLockEnabled, ')
          ..write('lockTimeoutMinutes: $lockTimeoutMinutes, ')
          ..write('notificationDetail: $notificationDetail, ')
          ..write('dbSuspect: $dbSuspect, ')
          ..write('lastDataCheckAt: $lastDataCheckAt, ')
          ..write('lastDataCheckIssues: $lastDataCheckIssues, ')
          ..write('backupEncryptionEnabled: $backupEncryptionEnabled, ')
          ..write('backupModeChosen: $backupModeChosen, ')
          ..write('lockPromptDismissed: $lockPromptDismissed, ')
          ..write('auditRetentionMonths: $auditRetentionMonths, ')
          ..write('lastAuditPurgeMonth: $lastAuditPurgeMonth')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    name,
    phone,
    address,
    defaultInterestRate,
    defaultItemCategory,
    lastBackupAt,
    dataRevision,
    backedUpRevision,
    lastBackupError,
    autoBackupEnabled,
    restoreToken,
    lastDataBackupFile,
    deviceTag,
    backupFolder,
    appLockEnabled,
    lockTimeoutMinutes,
    notificationDetail,
    dbSuspect,
    lastDataCheckAt,
    lastDataCheckIssues,
    backupEncryptionEnabled,
    backupModeChosen,
    lockPromptDismissed,
    auditRetentionMonths,
    lastAuditPurgeMonth,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Setting &&
          other.id == this.id &&
          other.name == this.name &&
          other.phone == this.phone &&
          other.address == this.address &&
          other.defaultInterestRate == this.defaultInterestRate &&
          other.defaultItemCategory == this.defaultItemCategory &&
          other.lastBackupAt == this.lastBackupAt &&
          other.dataRevision == this.dataRevision &&
          other.backedUpRevision == this.backedUpRevision &&
          other.lastBackupError == this.lastBackupError &&
          other.autoBackupEnabled == this.autoBackupEnabled &&
          other.restoreToken == this.restoreToken &&
          other.lastDataBackupFile == this.lastDataBackupFile &&
          other.deviceTag == this.deviceTag &&
          other.backupFolder == this.backupFolder &&
          other.appLockEnabled == this.appLockEnabled &&
          other.lockTimeoutMinutes == this.lockTimeoutMinutes &&
          other.notificationDetail == this.notificationDetail &&
          other.dbSuspect == this.dbSuspect &&
          other.lastDataCheckAt == this.lastDataCheckAt &&
          other.lastDataCheckIssues == this.lastDataCheckIssues &&
          other.backupEncryptionEnabled == this.backupEncryptionEnabled &&
          other.backupModeChosen == this.backupModeChosen &&
          other.lockPromptDismissed == this.lockPromptDismissed &&
          other.auditRetentionMonths == this.auditRetentionMonths &&
          other.lastAuditPurgeMonth == this.lastAuditPurgeMonth);
}

class SettingsCompanion extends UpdateCompanion<Setting> {
  final Value<int> id;
  final Value<String> name;
  final Value<String?> phone;
  final Value<String> address;
  final Value<int> defaultInterestRate;
  final Value<String> defaultItemCategory;
  final Value<int?> lastBackupAt;
  final Value<int> dataRevision;
  final Value<int> backedUpRevision;
  final Value<String?> lastBackupError;
  final Value<bool> autoBackupEnabled;
  final Value<String?> restoreToken;
  final Value<String?> lastDataBackupFile;
  final Value<String> deviceTag;
  final Value<String?> backupFolder;
  final Value<bool> appLockEnabled;
  final Value<int> lockTimeoutMinutes;
  final Value<bool> notificationDetail;
  final Value<bool> dbSuspect;
  final Value<int?> lastDataCheckAt;
  final Value<int?> lastDataCheckIssues;
  final Value<bool> backupEncryptionEnabled;
  final Value<bool> backupModeChosen;
  final Value<bool> lockPromptDismissed;
  final Value<int> auditRetentionMonths;
  final Value<String?> lastAuditPurgeMonth;
  const SettingsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.phone = const Value.absent(),
    this.address = const Value.absent(),
    this.defaultInterestRate = const Value.absent(),
    this.defaultItemCategory = const Value.absent(),
    this.lastBackupAt = const Value.absent(),
    this.dataRevision = const Value.absent(),
    this.backedUpRevision = const Value.absent(),
    this.lastBackupError = const Value.absent(),
    this.autoBackupEnabled = const Value.absent(),
    this.restoreToken = const Value.absent(),
    this.lastDataBackupFile = const Value.absent(),
    this.deviceTag = const Value.absent(),
    this.backupFolder = const Value.absent(),
    this.appLockEnabled = const Value.absent(),
    this.lockTimeoutMinutes = const Value.absent(),
    this.notificationDetail = const Value.absent(),
    this.dbSuspect = const Value.absent(),
    this.lastDataCheckAt = const Value.absent(),
    this.lastDataCheckIssues = const Value.absent(),
    this.backupEncryptionEnabled = const Value.absent(),
    this.backupModeChosen = const Value.absent(),
    this.lockPromptDismissed = const Value.absent(),
    this.auditRetentionMonths = const Value.absent(),
    this.lastAuditPurgeMonth = const Value.absent(),
  });
  SettingsCompanion.insert({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.phone = const Value.absent(),
    this.address = const Value.absent(),
    this.defaultInterestRate = const Value.absent(),
    this.defaultItemCategory = const Value.absent(),
    this.lastBackupAt = const Value.absent(),
    this.dataRevision = const Value.absent(),
    this.backedUpRevision = const Value.absent(),
    this.lastBackupError = const Value.absent(),
    this.autoBackupEnabled = const Value.absent(),
    this.restoreToken = const Value.absent(),
    this.lastDataBackupFile = const Value.absent(),
    this.deviceTag = const Value.absent(),
    this.backupFolder = const Value.absent(),
    this.appLockEnabled = const Value.absent(),
    this.lockTimeoutMinutes = const Value.absent(),
    this.notificationDetail = const Value.absent(),
    this.dbSuspect = const Value.absent(),
    this.lastDataCheckAt = const Value.absent(),
    this.lastDataCheckIssues = const Value.absent(),
    this.backupEncryptionEnabled = const Value.absent(),
    this.backupModeChosen = const Value.absent(),
    this.lockPromptDismissed = const Value.absent(),
    this.auditRetentionMonths = const Value.absent(),
    this.lastAuditPurgeMonth = const Value.absent(),
  });
  static Insertable<Setting> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? phone,
    Expression<String>? address,
    Expression<int>? defaultInterestRate,
    Expression<String>? defaultItemCategory,
    Expression<int>? lastBackupAt,
    Expression<int>? dataRevision,
    Expression<int>? backedUpRevision,
    Expression<String>? lastBackupError,
    Expression<bool>? autoBackupEnabled,
    Expression<String>? restoreToken,
    Expression<String>? lastDataBackupFile,
    Expression<String>? deviceTag,
    Expression<String>? backupFolder,
    Expression<bool>? appLockEnabled,
    Expression<int>? lockTimeoutMinutes,
    Expression<bool>? notificationDetail,
    Expression<bool>? dbSuspect,
    Expression<int>? lastDataCheckAt,
    Expression<int>? lastDataCheckIssues,
    Expression<bool>? backupEncryptionEnabled,
    Expression<bool>? backupModeChosen,
    Expression<bool>? lockPromptDismissed,
    Expression<int>? auditRetentionMonths,
    Expression<String>? lastAuditPurgeMonth,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (address != null) 'address': address,
      if (defaultInterestRate != null)
        'default_interest_rate': defaultInterestRate,
      if (defaultItemCategory != null)
        'default_item_category': defaultItemCategory,
      if (lastBackupAt != null) 'last_backup_at': lastBackupAt,
      if (dataRevision != null) 'data_revision': dataRevision,
      if (backedUpRevision != null) 'backed_up_revision': backedUpRevision,
      if (lastBackupError != null) 'last_backup_error': lastBackupError,
      if (autoBackupEnabled != null) 'auto_backup_enabled': autoBackupEnabled,
      if (restoreToken != null) 'restore_token': restoreToken,
      if (lastDataBackupFile != null)
        'last_data_backup_file': lastDataBackupFile,
      if (deviceTag != null) 'device_tag': deviceTag,
      if (backupFolder != null) 'backup_folder': backupFolder,
      if (appLockEnabled != null) 'app_lock_enabled': appLockEnabled,
      if (lockTimeoutMinutes != null)
        'lock_timeout_minutes': lockTimeoutMinutes,
      if (notificationDetail != null) 'notification_detail': notificationDetail,
      if (dbSuspect != null) 'db_suspect': dbSuspect,
      if (lastDataCheckAt != null) 'last_data_check_at': lastDataCheckAt,
      if (lastDataCheckIssues != null)
        'last_data_check_issues': lastDataCheckIssues,
      if (backupEncryptionEnabled != null)
        'backup_encryption_enabled': backupEncryptionEnabled,
      if (backupModeChosen != null) 'backup_mode_chosen': backupModeChosen,
      if (lockPromptDismissed != null)
        'lock_prompt_dismissed': lockPromptDismissed,
      if (auditRetentionMonths != null)
        'audit_retention_months': auditRetentionMonths,
      if (lastAuditPurgeMonth != null)
        'last_audit_purge_month': lastAuditPurgeMonth,
    });
  }

  SettingsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String?>? phone,
    Value<String>? address,
    Value<int>? defaultInterestRate,
    Value<String>? defaultItemCategory,
    Value<int?>? lastBackupAt,
    Value<int>? dataRevision,
    Value<int>? backedUpRevision,
    Value<String?>? lastBackupError,
    Value<bool>? autoBackupEnabled,
    Value<String?>? restoreToken,
    Value<String?>? lastDataBackupFile,
    Value<String>? deviceTag,
    Value<String?>? backupFolder,
    Value<bool>? appLockEnabled,
    Value<int>? lockTimeoutMinutes,
    Value<bool>? notificationDetail,
    Value<bool>? dbSuspect,
    Value<int?>? lastDataCheckAt,
    Value<int?>? lastDataCheckIssues,
    Value<bool>? backupEncryptionEnabled,
    Value<bool>? backupModeChosen,
    Value<bool>? lockPromptDismissed,
    Value<int>? auditRetentionMonths,
    Value<String?>? lastAuditPurgeMonth,
  }) {
    return SettingsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      defaultInterestRate: defaultInterestRate ?? this.defaultInterestRate,
      defaultItemCategory: defaultItemCategory ?? this.defaultItemCategory,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      dataRevision: dataRevision ?? this.dataRevision,
      backedUpRevision: backedUpRevision ?? this.backedUpRevision,
      lastBackupError: lastBackupError ?? this.lastBackupError,
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      restoreToken: restoreToken ?? this.restoreToken,
      lastDataBackupFile: lastDataBackupFile ?? this.lastDataBackupFile,
      deviceTag: deviceTag ?? this.deviceTag,
      backupFolder: backupFolder ?? this.backupFolder,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      lockTimeoutMinutes: lockTimeoutMinutes ?? this.lockTimeoutMinutes,
      notificationDetail: notificationDetail ?? this.notificationDetail,
      dbSuspect: dbSuspect ?? this.dbSuspect,
      lastDataCheckAt: lastDataCheckAt ?? this.lastDataCheckAt,
      lastDataCheckIssues: lastDataCheckIssues ?? this.lastDataCheckIssues,
      backupEncryptionEnabled:
          backupEncryptionEnabled ?? this.backupEncryptionEnabled,
      backupModeChosen: backupModeChosen ?? this.backupModeChosen,
      lockPromptDismissed: lockPromptDismissed ?? this.lockPromptDismissed,
      auditRetentionMonths: auditRetentionMonths ?? this.auditRetentionMonths,
      lastAuditPurgeMonth: lastAuditPurgeMonth ?? this.lastAuditPurgeMonth,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (address.present) {
      map['address'] = Variable<String>(address.value);
    }
    if (defaultInterestRate.present) {
      map['default_interest_rate'] = Variable<int>(defaultInterestRate.value);
    }
    if (defaultItemCategory.present) {
      map['default_item_category'] = Variable<String>(
        defaultItemCategory.value,
      );
    }
    if (lastBackupAt.present) {
      map['last_backup_at'] = Variable<int>(lastBackupAt.value);
    }
    if (dataRevision.present) {
      map['data_revision'] = Variable<int>(dataRevision.value);
    }
    if (backedUpRevision.present) {
      map['backed_up_revision'] = Variable<int>(backedUpRevision.value);
    }
    if (lastBackupError.present) {
      map['last_backup_error'] = Variable<String>(lastBackupError.value);
    }
    if (autoBackupEnabled.present) {
      map['auto_backup_enabled'] = Variable<bool>(autoBackupEnabled.value);
    }
    if (restoreToken.present) {
      map['restore_token'] = Variable<String>(restoreToken.value);
    }
    if (lastDataBackupFile.present) {
      map['last_data_backup_file'] = Variable<String>(lastDataBackupFile.value);
    }
    if (deviceTag.present) {
      map['device_tag'] = Variable<String>(deviceTag.value);
    }
    if (backupFolder.present) {
      map['backup_folder'] = Variable<String>(backupFolder.value);
    }
    if (appLockEnabled.present) {
      map['app_lock_enabled'] = Variable<bool>(appLockEnabled.value);
    }
    if (lockTimeoutMinutes.present) {
      map['lock_timeout_minutes'] = Variable<int>(lockTimeoutMinutes.value);
    }
    if (notificationDetail.present) {
      map['notification_detail'] = Variable<bool>(notificationDetail.value);
    }
    if (dbSuspect.present) {
      map['db_suspect'] = Variable<bool>(dbSuspect.value);
    }
    if (lastDataCheckAt.present) {
      map['last_data_check_at'] = Variable<int>(lastDataCheckAt.value);
    }
    if (lastDataCheckIssues.present) {
      map['last_data_check_issues'] = Variable<int>(lastDataCheckIssues.value);
    }
    if (backupEncryptionEnabled.present) {
      map['backup_encryption_enabled'] = Variable<bool>(
        backupEncryptionEnabled.value,
      );
    }
    if (backupModeChosen.present) {
      map['backup_mode_chosen'] = Variable<bool>(backupModeChosen.value);
    }
    if (lockPromptDismissed.present) {
      map['lock_prompt_dismissed'] = Variable<bool>(lockPromptDismissed.value);
    }
    if (auditRetentionMonths.present) {
      map['audit_retention_months'] = Variable<int>(auditRetentionMonths.value);
    }
    if (lastAuditPurgeMonth.present) {
      map['last_audit_purge_month'] = Variable<String>(
        lastAuditPurgeMonth.value,
      );
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('address: $address, ')
          ..write('defaultInterestRate: $defaultInterestRate, ')
          ..write('defaultItemCategory: $defaultItemCategory, ')
          ..write('lastBackupAt: $lastBackupAt, ')
          ..write('dataRevision: $dataRevision, ')
          ..write('backedUpRevision: $backedUpRevision, ')
          ..write('lastBackupError: $lastBackupError, ')
          ..write('autoBackupEnabled: $autoBackupEnabled, ')
          ..write('restoreToken: $restoreToken, ')
          ..write('lastDataBackupFile: $lastDataBackupFile, ')
          ..write('deviceTag: $deviceTag, ')
          ..write('backupFolder: $backupFolder, ')
          ..write('appLockEnabled: $appLockEnabled, ')
          ..write('lockTimeoutMinutes: $lockTimeoutMinutes, ')
          ..write('notificationDetail: $notificationDetail, ')
          ..write('dbSuspect: $dbSuspect, ')
          ..write('lastDataCheckAt: $lastDataCheckAt, ')
          ..write('lastDataCheckIssues: $lastDataCheckIssues, ')
          ..write('backupEncryptionEnabled: $backupEncryptionEnabled, ')
          ..write('backupModeChosen: $backupModeChosen, ')
          ..write('lockPromptDismissed: $lockPromptDismissed, ')
          ..write('auditRetentionMonths: $auditRetentionMonths, ')
          ..write('lastAuditPurgeMonth: $lastAuditPurgeMonth')
          ..write(')'))
        .toString();
  }
}

class $ItemRatesTable extends ItemRates
    with TableInfo<$ItemRatesTable, ItemRate> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ItemRatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemCategoryMeta = const VerificationMeta(
    'itemCategory',
  );
  @override
  late final GeneratedColumn<String> itemCategory = GeneratedColumn<String>(
    'item_category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL COLLATE NOCASE',
  );
  @override
  late final GeneratedColumnWithTypeConverter<Money, int> ratePerUnit =
      GeneratedColumn<int>(
        'rate_per_unit',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<Money>($ItemRatesTable.$converterratePerUnit);
  @override
  late final GeneratedColumnWithTypeConverter<DateOnly, String> effectiveDate =
      GeneratedColumn<String>(
        'effective_date',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DateOnly>($ItemRatesTable.$convertereffectiveDate);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    itemCategory,
    ratePerUnit,
    effectiveDate,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'item_rates';
  @override
  VerificationContext validateIntegrity(
    Insertable<ItemRate> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('item_category')) {
      context.handle(
        _itemCategoryMeta,
        itemCategory.isAcceptableOrUnknown(
          data['item_category']!,
          _itemCategoryMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_itemCategoryMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ItemRate map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ItemRate(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      itemCategory: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_category'],
      )!,
      ratePerUnit: $ItemRatesTable.$converterratePerUnit.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}rate_per_unit'],
        )!,
      ),
      effectiveDate: $ItemRatesTable.$convertereffectiveDate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}effective_date'],
        )!,
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ItemRatesTable createAlias(String alias) {
    return $ItemRatesTable(attachedDatabase, alias);
  }

  static TypeConverter<Money, int> $converterratePerUnit =
      const MoneyConverter();
  static TypeConverter<DateOnly, String> $convertereffectiveDate =
      const DriftDateOnlyConverter();
}

class ItemRate extends DataClass implements Insertable<ItemRate> {
  final String id;
  final String itemCategory;
  final Money ratePerUnit;
  final DateOnly effectiveDate;
  final int updatedAt;
  const ItemRate({
    required this.id,
    required this.itemCategory,
    required this.ratePerUnit,
    required this.effectiveDate,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['item_category'] = Variable<String>(itemCategory);
    {
      map['rate_per_unit'] = Variable<int>(
        $ItemRatesTable.$converterratePerUnit.toSql(ratePerUnit),
      );
    }
    {
      map['effective_date'] = Variable<String>(
        $ItemRatesTable.$convertereffectiveDate.toSql(effectiveDate),
      );
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ItemRatesCompanion toCompanion(bool nullToAbsent) {
    return ItemRatesCompanion(
      id: Value(id),
      itemCategory: Value(itemCategory),
      ratePerUnit: Value(ratePerUnit),
      effectiveDate: Value(effectiveDate),
      updatedAt: Value(updatedAt),
    );
  }

  factory ItemRate.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ItemRate(
      id: serializer.fromJson<String>(json['id']),
      itemCategory: serializer.fromJson<String>(json['itemCategory']),
      ratePerUnit: serializer.fromJson<Money>(json['ratePerUnit']),
      effectiveDate: serializer.fromJson<DateOnly>(json['effectiveDate']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'itemCategory': serializer.toJson<String>(itemCategory),
      'ratePerUnit': serializer.toJson<Money>(ratePerUnit),
      'effectiveDate': serializer.toJson<DateOnly>(effectiveDate),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ItemRate copyWith({
    String? id,
    String? itemCategory,
    Money? ratePerUnit,
    DateOnly? effectiveDate,
    int? updatedAt,
  }) => ItemRate(
    id: id ?? this.id,
    itemCategory: itemCategory ?? this.itemCategory,
    ratePerUnit: ratePerUnit ?? this.ratePerUnit,
    effectiveDate: effectiveDate ?? this.effectiveDate,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ItemRate copyWithCompanion(ItemRatesCompanion data) {
    return ItemRate(
      id: data.id.present ? data.id.value : this.id,
      itemCategory: data.itemCategory.present
          ? data.itemCategory.value
          : this.itemCategory,
      ratePerUnit: data.ratePerUnit.present
          ? data.ratePerUnit.value
          : this.ratePerUnit,
      effectiveDate: data.effectiveDate.present
          ? data.effectiveDate.value
          : this.effectiveDate,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ItemRate(')
          ..write('id: $id, ')
          ..write('itemCategory: $itemCategory, ')
          ..write('ratePerUnit: $ratePerUnit, ')
          ..write('effectiveDate: $effectiveDate, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, itemCategory, ratePerUnit, effectiveDate, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ItemRate &&
          other.id == this.id &&
          other.itemCategory == this.itemCategory &&
          other.ratePerUnit == this.ratePerUnit &&
          other.effectiveDate == this.effectiveDate &&
          other.updatedAt == this.updatedAt);
}

class ItemRatesCompanion extends UpdateCompanion<ItemRate> {
  final Value<String> id;
  final Value<String> itemCategory;
  final Value<Money> ratePerUnit;
  final Value<DateOnly> effectiveDate;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ItemRatesCompanion({
    this.id = const Value.absent(),
    this.itemCategory = const Value.absent(),
    this.ratePerUnit = const Value.absent(),
    this.effectiveDate = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ItemRatesCompanion.insert({
    required String id,
    required String itemCategory,
    required Money ratePerUnit,
    required DateOnly effectiveDate,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       itemCategory = Value(itemCategory),
       ratePerUnit = Value(ratePerUnit),
       effectiveDate = Value(effectiveDate),
       updatedAt = Value(updatedAt);
  static Insertable<ItemRate> custom({
    Expression<String>? id,
    Expression<String>? itemCategory,
    Expression<int>? ratePerUnit,
    Expression<String>? effectiveDate,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (itemCategory != null) 'item_category': itemCategory,
      if (ratePerUnit != null) 'rate_per_unit': ratePerUnit,
      if (effectiveDate != null) 'effective_date': effectiveDate,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ItemRatesCompanion copyWith({
    Value<String>? id,
    Value<String>? itemCategory,
    Value<Money>? ratePerUnit,
    Value<DateOnly>? effectiveDate,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ItemRatesCompanion(
      id: id ?? this.id,
      itemCategory: itemCategory ?? this.itemCategory,
      ratePerUnit: ratePerUnit ?? this.ratePerUnit,
      effectiveDate: effectiveDate ?? this.effectiveDate,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (itemCategory.present) {
      map['item_category'] = Variable<String>(itemCategory.value);
    }
    if (ratePerUnit.present) {
      map['rate_per_unit'] = Variable<int>(
        $ItemRatesTable.$converterratePerUnit.toSql(ratePerUnit.value),
      );
    }
    if (effectiveDate.present) {
      map['effective_date'] = Variable<String>(
        $ItemRatesTable.$convertereffectiveDate.toSql(effectiveDate.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ItemRatesCompanion(')
          ..write('id: $id, ')
          ..write('itemCategory: $itemCategory, ')
          ..write('ratePerUnit: $ratePerUnit, ')
          ..write('effectiveDate: $effectiveDate, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RetiredIdsTable extends RetiredIds
    with TableInfo<$RetiredIdsTable, RetiredId> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RetiredIdsTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<IdKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<IdKind>($RetiredIdsTable.$converterkind);
  static const VerificationMeta _displayIdMeta = const VerificationMeta(
    'displayId',
  );
  @override
  late final GeneratedColumn<String> displayId = GeneratedColumn<String>(
    'display_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _retiredAtMeta = const VerificationMeta(
    'retiredAt',
  );
  @override
  late final GeneratedColumn<int> retiredAt = GeneratedColumn<int>(
    'retired_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [kind, displayId, retiredAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'retired_ids';
  @override
  VerificationContext validateIntegrity(
    Insertable<RetiredId> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('display_id')) {
      context.handle(
        _displayIdMeta,
        displayId.isAcceptableOrUnknown(data['display_id']!, _displayIdMeta),
      );
    } else if (isInserting) {
      context.missing(_displayIdMeta);
    }
    if (data.containsKey('retired_at')) {
      context.handle(
        _retiredAtMeta,
        retiredAt.isAcceptableOrUnknown(data['retired_at']!, _retiredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_retiredAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {kind, displayId};
  @override
  RetiredId map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RetiredId(
      kind: $RetiredIdsTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      displayId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_id'],
      )!,
      retiredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retired_at'],
      )!,
    );
  }

  @override
  $RetiredIdsTable createAlias(String alias) {
    return $RetiredIdsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<IdKind, String, String> $converterkind =
      const EnumNameConverter<IdKind>(IdKind.values);
}

class RetiredId extends DataClass implements Insertable<RetiredId> {
  final IdKind kind;
  final String displayId;
  final int retiredAt;
  const RetiredId({
    required this.kind,
    required this.displayId,
    required this.retiredAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    {
      map['kind'] = Variable<String>(
        $RetiredIdsTable.$converterkind.toSql(kind),
      );
    }
    map['display_id'] = Variable<String>(displayId);
    map['retired_at'] = Variable<int>(retiredAt);
    return map;
  }

  RetiredIdsCompanion toCompanion(bool nullToAbsent) {
    return RetiredIdsCompanion(
      kind: Value(kind),
      displayId: Value(displayId),
      retiredAt: Value(retiredAt),
    );
  }

  factory RetiredId.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RetiredId(
      kind: $RetiredIdsTable.$converterkind.fromJson(
        serializer.fromJson<String>(json['kind']),
      ),
      displayId: serializer.fromJson<String>(json['displayId']),
      retiredAt: serializer.fromJson<int>(json['retiredAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kind': serializer.toJson<String>(
        $RetiredIdsTable.$converterkind.toJson(kind),
      ),
      'displayId': serializer.toJson<String>(displayId),
      'retiredAt': serializer.toJson<int>(retiredAt),
    };
  }

  RetiredId copyWith({IdKind? kind, String? displayId, int? retiredAt}) =>
      RetiredId(
        kind: kind ?? this.kind,
        displayId: displayId ?? this.displayId,
        retiredAt: retiredAt ?? this.retiredAt,
      );
  RetiredId copyWithCompanion(RetiredIdsCompanion data) {
    return RetiredId(
      kind: data.kind.present ? data.kind.value : this.kind,
      displayId: data.displayId.present ? data.displayId.value : this.displayId,
      retiredAt: data.retiredAt.present ? data.retiredAt.value : this.retiredAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RetiredId(')
          ..write('kind: $kind, ')
          ..write('displayId: $displayId, ')
          ..write('retiredAt: $retiredAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(kind, displayId, retiredAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RetiredId &&
          other.kind == this.kind &&
          other.displayId == this.displayId &&
          other.retiredAt == this.retiredAt);
}

class RetiredIdsCompanion extends UpdateCompanion<RetiredId> {
  final Value<IdKind> kind;
  final Value<String> displayId;
  final Value<int> retiredAt;
  final Value<int> rowid;
  const RetiredIdsCompanion({
    this.kind = const Value.absent(),
    this.displayId = const Value.absent(),
    this.retiredAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RetiredIdsCompanion.insert({
    required IdKind kind,
    required String displayId,
    required int retiredAt,
    this.rowid = const Value.absent(),
  }) : kind = Value(kind),
       displayId = Value(displayId),
       retiredAt = Value(retiredAt);
  static Insertable<RetiredId> custom({
    Expression<String>? kind,
    Expression<String>? displayId,
    Expression<int>? retiredAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kind != null) 'kind': kind,
      if (displayId != null) 'display_id': displayId,
      if (retiredAt != null) 'retired_at': retiredAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RetiredIdsCompanion copyWith({
    Value<IdKind>? kind,
    Value<String>? displayId,
    Value<int>? retiredAt,
    Value<int>? rowid,
  }) {
    return RetiredIdsCompanion(
      kind: kind ?? this.kind,
      displayId: displayId ?? this.displayId,
      retiredAt: retiredAt ?? this.retiredAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kind.present) {
      map['kind'] = Variable<String>(
        $RetiredIdsTable.$converterkind.toSql(kind.value),
      );
    }
    if (displayId.present) {
      map['display_id'] = Variable<String>(displayId.value);
    }
    if (retiredAt.present) {
      map['retired_at'] = Variable<int>(retiredAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RetiredIdsCompanion(')
          ..write('kind: $kind, ')
          ..write('displayId: $displayId, ')
          ..write('retiredAt: $retiredAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordAuditTable extends RecordAudit
    with TableInfo<$RecordAuditTable, RecordAuditData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordAuditTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<AuditEntityKind, String>
  entityKind = GeneratedColumn<String>(
    'entity_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<AuditEntityKind>($RecordAuditTable.$converterentityKind);
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordDisplayIdMeta = const VerificationMeta(
    'recordDisplayId',
  );
  @override
  late final GeneratedColumn<String> recordDisplayId = GeneratedColumn<String>(
    'record_display_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<AuditAction, String> action =
      GeneratedColumn<String>(
        'action',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<AuditAction>($RecordAuditTable.$converteraction);
  static const VerificationMeta _changedAtMeta = const VerificationMeta(
    'changedAt',
  );
  @override
  late final GeneratedColumn<int> changedAt = GeneratedColumn<int>(
    'changed_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _oldValueMeta = const VerificationMeta(
    'oldValue',
  );
  @override
  late final GeneratedColumn<String> oldValue = GeneratedColumn<String>(
    'old_value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _newValueMeta = const VerificationMeta(
    'newValue',
  );
  @override
  late final GeneratedColumn<String> newValue = GeneratedColumn<String>(
    'new_value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _prevHashMeta = const VerificationMeta(
    'prevHash',
  );
  @override
  late final GeneratedColumn<String> prevHash = GeneratedColumn<String>(
    'prev_hash',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hashMeta = const VerificationMeta('hash');
  @override
  late final GeneratedColumn<String> hash = GeneratedColumn<String>(
    'hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    entityKind,
    entityId,
    recordDisplayId,
    action,
    changedAt,
    oldValue,
    newValue,
    prevHash,
    hash,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'record_audit';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordAuditData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('record_display_id')) {
      context.handle(
        _recordDisplayIdMeta,
        recordDisplayId.isAcceptableOrUnknown(
          data['record_display_id']!,
          _recordDisplayIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recordDisplayIdMeta);
    }
    if (data.containsKey('changed_at')) {
      context.handle(
        _changedAtMeta,
        changedAt.isAcceptableOrUnknown(data['changed_at']!, _changedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_changedAtMeta);
    }
    if (data.containsKey('old_value')) {
      context.handle(
        _oldValueMeta,
        oldValue.isAcceptableOrUnknown(data['old_value']!, _oldValueMeta),
      );
    }
    if (data.containsKey('new_value')) {
      context.handle(
        _newValueMeta,
        newValue.isAcceptableOrUnknown(data['new_value']!, _newValueMeta),
      );
    }
    if (data.containsKey('prev_hash')) {
      context.handle(
        _prevHashMeta,
        prevHash.isAcceptableOrUnknown(data['prev_hash']!, _prevHashMeta),
      );
    }
    if (data.containsKey('hash')) {
      context.handle(
        _hashMeta,
        hash.isAcceptableOrUnknown(data['hash']!, _hashMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecordAuditData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordAuditData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      entityKind: $RecordAuditTable.$converterentityKind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}entity_kind'],
        )!,
      ),
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      recordDisplayId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_display_id'],
      )!,
      action: $RecordAuditTable.$converteraction.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}action'],
        )!,
      ),
      changedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}changed_at'],
      )!,
      oldValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}old_value'],
      ),
      newValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}new_value'],
      ),
      prevHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prev_hash'],
      ),
      hash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hash'],
      )!,
    );
  }

  @override
  $RecordAuditTable createAlias(String alias) {
    return $RecordAuditTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<AuditEntityKind, String, String>
  $converterentityKind = const EnumNameConverter<AuditEntityKind>(
    AuditEntityKind.values,
  );
  static JsonTypeConverter2<AuditAction, String, String> $converteraction =
      const EnumNameConverter<AuditAction>(AuditAction.values);
}

class RecordAuditData extends DataClass implements Insertable<RecordAuditData> {
  final String id;
  final AuditEntityKind entityKind;
  final String entityId;
  final String recordDisplayId;
  final AuditAction action;
  final int changedAt;
  final String? oldValue;
  final String? newValue;
  final String? prevHash;
  final String hash;
  const RecordAuditData({
    required this.id,
    required this.entityKind,
    required this.entityId,
    required this.recordDisplayId,
    required this.action,
    required this.changedAt,
    this.oldValue,
    this.newValue,
    this.prevHash,
    required this.hash,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    {
      map['entity_kind'] = Variable<String>(
        $RecordAuditTable.$converterentityKind.toSql(entityKind),
      );
    }
    map['entity_id'] = Variable<String>(entityId);
    map['record_display_id'] = Variable<String>(recordDisplayId);
    {
      map['action'] = Variable<String>(
        $RecordAuditTable.$converteraction.toSql(action),
      );
    }
    map['changed_at'] = Variable<int>(changedAt);
    if (!nullToAbsent || oldValue != null) {
      map['old_value'] = Variable<String>(oldValue);
    }
    if (!nullToAbsent || newValue != null) {
      map['new_value'] = Variable<String>(newValue);
    }
    if (!nullToAbsent || prevHash != null) {
      map['prev_hash'] = Variable<String>(prevHash);
    }
    map['hash'] = Variable<String>(hash);
    return map;
  }

  RecordAuditCompanion toCompanion(bool nullToAbsent) {
    return RecordAuditCompanion(
      id: Value(id),
      entityKind: Value(entityKind),
      entityId: Value(entityId),
      recordDisplayId: Value(recordDisplayId),
      action: Value(action),
      changedAt: Value(changedAt),
      oldValue: oldValue == null && nullToAbsent
          ? const Value.absent()
          : Value(oldValue),
      newValue: newValue == null && nullToAbsent
          ? const Value.absent()
          : Value(newValue),
      prevHash: prevHash == null && nullToAbsent
          ? const Value.absent()
          : Value(prevHash),
      hash: Value(hash),
    );
  }

  factory RecordAuditData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordAuditData(
      id: serializer.fromJson<String>(json['id']),
      entityKind: $RecordAuditTable.$converterentityKind.fromJson(
        serializer.fromJson<String>(json['entityKind']),
      ),
      entityId: serializer.fromJson<String>(json['entityId']),
      recordDisplayId: serializer.fromJson<String>(json['recordDisplayId']),
      action: $RecordAuditTable.$converteraction.fromJson(
        serializer.fromJson<String>(json['action']),
      ),
      changedAt: serializer.fromJson<int>(json['changedAt']),
      oldValue: serializer.fromJson<String?>(json['oldValue']),
      newValue: serializer.fromJson<String?>(json['newValue']),
      prevHash: serializer.fromJson<String?>(json['prevHash']),
      hash: serializer.fromJson<String>(json['hash']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'entityKind': serializer.toJson<String>(
        $RecordAuditTable.$converterentityKind.toJson(entityKind),
      ),
      'entityId': serializer.toJson<String>(entityId),
      'recordDisplayId': serializer.toJson<String>(recordDisplayId),
      'action': serializer.toJson<String>(
        $RecordAuditTable.$converteraction.toJson(action),
      ),
      'changedAt': serializer.toJson<int>(changedAt),
      'oldValue': serializer.toJson<String?>(oldValue),
      'newValue': serializer.toJson<String?>(newValue),
      'prevHash': serializer.toJson<String?>(prevHash),
      'hash': serializer.toJson<String>(hash),
    };
  }

  RecordAuditData copyWith({
    String? id,
    AuditEntityKind? entityKind,
    String? entityId,
    String? recordDisplayId,
    AuditAction? action,
    int? changedAt,
    Value<String?> oldValue = const Value.absent(),
    Value<String?> newValue = const Value.absent(),
    Value<String?> prevHash = const Value.absent(),
    String? hash,
  }) => RecordAuditData(
    id: id ?? this.id,
    entityKind: entityKind ?? this.entityKind,
    entityId: entityId ?? this.entityId,
    recordDisplayId: recordDisplayId ?? this.recordDisplayId,
    action: action ?? this.action,
    changedAt: changedAt ?? this.changedAt,
    oldValue: oldValue.present ? oldValue.value : this.oldValue,
    newValue: newValue.present ? newValue.value : this.newValue,
    prevHash: prevHash.present ? prevHash.value : this.prevHash,
    hash: hash ?? this.hash,
  );
  RecordAuditData copyWithCompanion(RecordAuditCompanion data) {
    return RecordAuditData(
      id: data.id.present ? data.id.value : this.id,
      entityKind: data.entityKind.present
          ? data.entityKind.value
          : this.entityKind,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      recordDisplayId: data.recordDisplayId.present
          ? data.recordDisplayId.value
          : this.recordDisplayId,
      action: data.action.present ? data.action.value : this.action,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
      oldValue: data.oldValue.present ? data.oldValue.value : this.oldValue,
      newValue: data.newValue.present ? data.newValue.value : this.newValue,
      prevHash: data.prevHash.present ? data.prevHash.value : this.prevHash,
      hash: data.hash.present ? data.hash.value : this.hash,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordAuditData(')
          ..write('id: $id, ')
          ..write('entityKind: $entityKind, ')
          ..write('entityId: $entityId, ')
          ..write('recordDisplayId: $recordDisplayId, ')
          ..write('action: $action, ')
          ..write('changedAt: $changedAt, ')
          ..write('oldValue: $oldValue, ')
          ..write('newValue: $newValue, ')
          ..write('prevHash: $prevHash, ')
          ..write('hash: $hash')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    entityKind,
    entityId,
    recordDisplayId,
    action,
    changedAt,
    oldValue,
    newValue,
    prevHash,
    hash,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordAuditData &&
          other.id == this.id &&
          other.entityKind == this.entityKind &&
          other.entityId == this.entityId &&
          other.recordDisplayId == this.recordDisplayId &&
          other.action == this.action &&
          other.changedAt == this.changedAt &&
          other.oldValue == this.oldValue &&
          other.newValue == this.newValue &&
          other.prevHash == this.prevHash &&
          other.hash == this.hash);
}

class RecordAuditCompanion extends UpdateCompanion<RecordAuditData> {
  final Value<String> id;
  final Value<AuditEntityKind> entityKind;
  final Value<String> entityId;
  final Value<String> recordDisplayId;
  final Value<AuditAction> action;
  final Value<int> changedAt;
  final Value<String?> oldValue;
  final Value<String?> newValue;
  final Value<String?> prevHash;
  final Value<String> hash;
  final Value<int> rowid;
  const RecordAuditCompanion({
    this.id = const Value.absent(),
    this.entityKind = const Value.absent(),
    this.entityId = const Value.absent(),
    this.recordDisplayId = const Value.absent(),
    this.action = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.oldValue = const Value.absent(),
    this.newValue = const Value.absent(),
    this.prevHash = const Value.absent(),
    this.hash = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordAuditCompanion.insert({
    required String id,
    required AuditEntityKind entityKind,
    required String entityId,
    required String recordDisplayId,
    required AuditAction action,
    required int changedAt,
    this.oldValue = const Value.absent(),
    this.newValue = const Value.absent(),
    this.prevHash = const Value.absent(),
    this.hash = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       entityKind = Value(entityKind),
       entityId = Value(entityId),
       recordDisplayId = Value(recordDisplayId),
       action = Value(action),
       changedAt = Value(changedAt);
  static Insertable<RecordAuditData> custom({
    Expression<String>? id,
    Expression<String>? entityKind,
    Expression<String>? entityId,
    Expression<String>? recordDisplayId,
    Expression<String>? action,
    Expression<int>? changedAt,
    Expression<String>? oldValue,
    Expression<String>? newValue,
    Expression<String>? prevHash,
    Expression<String>? hash,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entityKind != null) 'entity_kind': entityKind,
      if (entityId != null) 'entity_id': entityId,
      if (recordDisplayId != null) 'record_display_id': recordDisplayId,
      if (action != null) 'action': action,
      if (changedAt != null) 'changed_at': changedAt,
      if (oldValue != null) 'old_value': oldValue,
      if (newValue != null) 'new_value': newValue,
      if (prevHash != null) 'prev_hash': prevHash,
      if (hash != null) 'hash': hash,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordAuditCompanion copyWith({
    Value<String>? id,
    Value<AuditEntityKind>? entityKind,
    Value<String>? entityId,
    Value<String>? recordDisplayId,
    Value<AuditAction>? action,
    Value<int>? changedAt,
    Value<String?>? oldValue,
    Value<String?>? newValue,
    Value<String?>? prevHash,
    Value<String>? hash,
    Value<int>? rowid,
  }) {
    return RecordAuditCompanion(
      id: id ?? this.id,
      entityKind: entityKind ?? this.entityKind,
      entityId: entityId ?? this.entityId,
      recordDisplayId: recordDisplayId ?? this.recordDisplayId,
      action: action ?? this.action,
      changedAt: changedAt ?? this.changedAt,
      oldValue: oldValue ?? this.oldValue,
      newValue: newValue ?? this.newValue,
      prevHash: prevHash ?? this.prevHash,
      hash: hash ?? this.hash,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (entityKind.present) {
      map['entity_kind'] = Variable<String>(
        $RecordAuditTable.$converterentityKind.toSql(entityKind.value),
      );
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (recordDisplayId.present) {
      map['record_display_id'] = Variable<String>(recordDisplayId.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(
        $RecordAuditTable.$converteraction.toSql(action.value),
      );
    }
    if (changedAt.present) {
      map['changed_at'] = Variable<int>(changedAt.value);
    }
    if (oldValue.present) {
      map['old_value'] = Variable<String>(oldValue.value);
    }
    if (newValue.present) {
      map['new_value'] = Variable<String>(newValue.value);
    }
    if (prevHash.present) {
      map['prev_hash'] = Variable<String>(prevHash.value);
    }
    if (hash.present) {
      map['hash'] = Variable<String>(hash.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordAuditCompanion(')
          ..write('id: $id, ')
          ..write('entityKind: $entityKind, ')
          ..write('entityId: $entityId, ')
          ..write('recordDisplayId: $recordDisplayId, ')
          ..write('action: $action, ')
          ..write('changedAt: $changedAt, ')
          ..write('oldValue: $oldValue, ')
          ..write('newValue: $newValue, ')
          ..write('prevHash: $prevHash, ')
          ..write('hash: $hash, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PhotoBackupStateTable extends PhotoBackupState
    with TableInfo<$PhotoBackupStateTable, PhotoBackupStateData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PhotoBackupStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _fileMeta = const VerificationMeta('file');
  @override
  late final GeneratedColumn<String> file = GeneratedColumn<String>(
    'file',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _copiedAtMeta = const VerificationMeta(
    'copiedAt',
  );
  @override
  late final GeneratedColumn<int> copiedAt = GeneratedColumn<int>(
    'copied_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [file, copiedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'photo_backup_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<PhotoBackupStateData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('file')) {
      context.handle(
        _fileMeta,
        file.isAcceptableOrUnknown(data['file']!, _fileMeta),
      );
    } else if (isInserting) {
      context.missing(_fileMeta);
    }
    if (data.containsKey('copied_at')) {
      context.handle(
        _copiedAtMeta,
        copiedAt.isAcceptableOrUnknown(data['copied_at']!, _copiedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_copiedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {file};
  @override
  PhotoBackupStateData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PhotoBackupStateData(
      file: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file'],
      )!,
      copiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}copied_at'],
      )!,
    );
  }

  @override
  $PhotoBackupStateTable createAlias(String alias) {
    return $PhotoBackupStateTable(attachedDatabase, alias);
  }
}

class PhotoBackupStateData extends DataClass
    implements Insertable<PhotoBackupStateData> {
  final String file;
  final int copiedAt;
  const PhotoBackupStateData({required this.file, required this.copiedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['file'] = Variable<String>(file);
    map['copied_at'] = Variable<int>(copiedAt);
    return map;
  }

  PhotoBackupStateCompanion toCompanion(bool nullToAbsent) {
    return PhotoBackupStateCompanion(
      file: Value(file),
      copiedAt: Value(copiedAt),
    );
  }

  factory PhotoBackupStateData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PhotoBackupStateData(
      file: serializer.fromJson<String>(json['file']),
      copiedAt: serializer.fromJson<int>(json['copiedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'file': serializer.toJson<String>(file),
      'copiedAt': serializer.toJson<int>(copiedAt),
    };
  }

  PhotoBackupStateData copyWith({String? file, int? copiedAt}) =>
      PhotoBackupStateData(
        file: file ?? this.file,
        copiedAt: copiedAt ?? this.copiedAt,
      );
  PhotoBackupStateData copyWithCompanion(PhotoBackupStateCompanion data) {
    return PhotoBackupStateData(
      file: data.file.present ? data.file.value : this.file,
      copiedAt: data.copiedAt.present ? data.copiedAt.value : this.copiedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PhotoBackupStateData(')
          ..write('file: $file, ')
          ..write('copiedAt: $copiedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(file, copiedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PhotoBackupStateData &&
          other.file == this.file &&
          other.copiedAt == this.copiedAt);
}

class PhotoBackupStateCompanion extends UpdateCompanion<PhotoBackupStateData> {
  final Value<String> file;
  final Value<int> copiedAt;
  final Value<int> rowid;
  const PhotoBackupStateCompanion({
    this.file = const Value.absent(),
    this.copiedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PhotoBackupStateCompanion.insert({
    required String file,
    required int copiedAt,
    this.rowid = const Value.absent(),
  }) : file = Value(file),
       copiedAt = Value(copiedAt);
  static Insertable<PhotoBackupStateData> custom({
    Expression<String>? file,
    Expression<int>? copiedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (file != null) 'file': file,
      if (copiedAt != null) 'copied_at': copiedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PhotoBackupStateCompanion copyWith({
    Value<String>? file,
    Value<int>? copiedAt,
    Value<int>? rowid,
  }) {
    return PhotoBackupStateCompanion(
      file: file ?? this.file,
      copiedAt: copiedAt ?? this.copiedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (file.present) {
      map['file'] = Variable<String>(file.value);
    }
    if (copiedAt.present) {
      map['copied_at'] = Variable<int>(copiedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PhotoBackupStateCompanion(')
          ..write('file: $file, ')
          ..write('copiedAt: $copiedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $BorrowersTable borrowers = $BorrowersTable(this);
  late final $LendersTable lenders = $LendersTable(this);
  late final $RecordsTable records = $RecordsTable(this);
  late final $LedgerItemsTable ledgerItems = $LedgerItemsTable(this);
  late final $ItemImagesTable itemImages = $ItemImagesTable(this);
  late final $PaymentsTable payments = $PaymentsTable(this);
  late final $AdvancesTable advances = $AdvancesTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  late final $ItemRatesTable itemRates = $ItemRatesTable(this);
  late final $RetiredIdsTable retiredIds = $RetiredIdsTable(this);
  late final $RecordAuditTable recordAudit = $RecordAuditTable(this);
  late final $PhotoBackupStateTable photoBackupState = $PhotoBackupStateTable(
    this,
  );
  late final Index borrowersNameNocaseIdx = Index(
    'borrowers_name_nocase_idx',
    'CREATE INDEX borrowers_name_nocase_idx ON borrowers (name COLLATE NOCASE)',
  );
  late final Index lendersNameNocaseIdx = Index(
    'lenders_name_nocase_idx',
    'CREATE INDEX lenders_name_nocase_idx ON lenders (name COLLATE NOCASE)',
  );
  late final Index recordsStartDateTxnSeqIdIdx = Index(
    'records_start_date_txn_seq_id_idx',
    'CREATE INDEX records_start_date_txn_seq_id_idx ON records (start_date DESC, txn_seq DESC, id DESC)',
  );
  late final Index recordsStatusStartDateTxnSeqIdIdx = Index(
    'records_status_start_date_txn_seq_id_idx',
    'CREATE INDEX records_status_start_date_txn_seq_id_idx ON records (status, start_date DESC, txn_seq DESC, id DESC)',
  );
  late final Index recordsBorrowerIdStartDateIdx = Index(
    'records_borrower_id_start_date_idx',
    'CREATE INDEX records_borrower_id_start_date_idx ON records (borrower_id, start_date)',
  );
  late final Index recordsLenderIdStartDateIdx = Index(
    'records_lender_id_start_date_idx',
    'CREATE INDEX records_lender_id_start_date_idx ON records (lender_id, start_date)',
  );
  late final Index recordsLinkedRecordIdIdx = Index(
    'records_linked_record_id_idx',
    'CREATE INDEX records_linked_record_id_idx ON records (linked_record_id)',
  );
  late final Index recordsStatusSettledDateIdx = Index(
    'records_status_settled_date_idx',
    'CREATE INDEX records_status_settled_date_idx ON records (status, settled_date)',
  );
  late final Index ledgerItemsRecordIdSortOrderIdx = Index(
    'ledger_items_record_id_sort_order_idx',
    'CREATE INDEX ledger_items_record_id_sort_order_idx ON ledger_items (record_id, sort_order)',
  );
  late final Index ledgerItemsSourceItemIdIdx = Index(
    'ledger_items_source_item_id_idx',
    'CREATE INDEX ledger_items_source_item_id_idx ON ledger_items (source_item_id)',
  );
  late final Index itemImagesItemIdIdx = Index(
    'item_images_item_id_idx',
    'CREATE INDEX item_images_item_id_idx ON item_images (item_id)',
  );
  late final Index paymentsRecordIdDateIdx = Index(
    'payments_record_id_date_idx',
    'CREATE INDEX payments_record_id_date_idx ON payments (record_id, date)',
  );
  late final Index paymentsDateRecordIdInterestPaidIdx = Index(
    'payments_date_record_id_interest_paid_idx',
    'CREATE INDEX payments_date_record_id_interest_paid_idx ON payments (date, record_id, interest_paid)',
  );
  late final Index advancesRecordIdDateIdx = Index(
    'advances_record_id_date_idx',
    'CREATE INDEX advances_record_id_date_idx ON advances (record_id, date)',
  );
  late final Index recordAuditEntityIdx = Index(
    'record_audit_entity_idx',
    'CREATE INDEX record_audit_entity_idx ON record_audit (entity_kind, entity_id)',
  );
  late final Index recordAuditChangedAtIdDescIdx = Index(
    'record_audit_changed_at_id_desc_idx',
    'CREATE INDEX record_audit_changed_at_id_desc_idx ON record_audit (changed_at DESC, id DESC)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    borrowers,
    lenders,
    records,
    ledgerItems,
    itemImages,
    payments,
    advances,
    settings,
    itemRates,
    retiredIds,
    recordAudit,
    photoBackupState,
    borrowersNameNocaseIdx,
    lendersNameNocaseIdx,
    recordsStartDateTxnSeqIdIdx,
    recordsStatusStartDateTxnSeqIdIdx,
    recordsBorrowerIdStartDateIdx,
    recordsLenderIdStartDateIdx,
    recordsLinkedRecordIdIdx,
    recordsStatusSettledDateIdx,
    ledgerItemsRecordIdSortOrderIdx,
    ledgerItemsSourceItemIdIdx,
    itemImagesItemIdIdx,
    paymentsRecordIdDateIdx,
    paymentsDateRecordIdInterestPaidIdx,
    advancesRecordIdDateIdx,
    recordAuditEntityIdx,
    recordAuditChangedAtIdDescIdx,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'records',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('records', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'records',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('ledger_items', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'ledger_items',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('ledger_items', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'ledger_items',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('item_images', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'records',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('payments', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'records',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('advances', kind: UpdateKind.delete)],
    ),
  ]);
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$BorrowersTableCreateCompanionBuilder =
    BorrowersCompanion Function({
      required String id,
      required String displayId,
      required String name,
      Value<String?> phone,
      Value<String> address,
      Value<String?> photoFile,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$BorrowersTableUpdateCompanionBuilder =
    BorrowersCompanion Function({
      Value<String> id,
      Value<String> displayId,
      Value<String> name,
      Value<String?> phone,
      Value<String> address,
      Value<String?> photoFile,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$BorrowersTableReferences
    extends BaseReferences<_$AppDatabase, $BorrowersTable, Borrower> {
  $$BorrowersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RecordsTable, List<Record>> _recordsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.records,
    aliasName: 'borrowers__id__records__borrower_id',
  );

  $$RecordsTableProcessedTableManager get recordsRefs {
    final manager = $$RecordsTableTableManager(
      $_db,
      $_db.records,
    ).filter((f) => f.borrowerId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_recordsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$BorrowersTableFilterComposer
    extends Composer<_$AppDatabase, $BorrowersTable> {
  $$BorrowersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayId => $composableBuilder(
    column: $table.displayId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get photoFile => $composableBuilder(
    column: $table.photoFile,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> recordsRefs(
    Expression<bool> Function($$RecordsTableFilterComposer f) f,
  ) {
    final $$RecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.borrowerId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableFilterComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BorrowersTableOrderingComposer
    extends Composer<_$AppDatabase, $BorrowersTable> {
  $$BorrowersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayId => $composableBuilder(
    column: $table.displayId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get photoFile => $composableBuilder(
    column: $table.photoFile,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BorrowersTableAnnotationComposer
    extends Composer<_$AppDatabase, $BorrowersTable> {
  $$BorrowersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get displayId =>
      $composableBuilder(column: $table.displayId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);

  GeneratedColumn<String> get photoFile =>
      $composableBuilder(column: $table.photoFile, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> recordsRefs<T extends Object>(
    Expression<T> Function($$RecordsTableAnnotationComposer a) f,
  ) {
    final $$RecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.borrowerId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BorrowersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BorrowersTable,
          Borrower,
          $$BorrowersTableFilterComposer,
          $$BorrowersTableOrderingComposer,
          $$BorrowersTableAnnotationComposer,
          $$BorrowersTableCreateCompanionBuilder,
          $$BorrowersTableUpdateCompanionBuilder,
          (Borrower, $$BorrowersTableReferences),
          Borrower,
          PrefetchHooks Function({bool recordsRefs})
        > {
  $$BorrowersTableTableManager(_$AppDatabase db, $BorrowersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BorrowersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BorrowersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BorrowersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> displayId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> phone = const Value.absent(),
                Value<String> address = const Value.absent(),
                Value<String?> photoFile = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BorrowersCompanion(
                id: id,
                displayId: displayId,
                name: name,
                phone: phone,
                address: address,
                photoFile: photoFile,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String displayId,
                required String name,
                Value<String?> phone = const Value.absent(),
                Value<String> address = const Value.absent(),
                Value<String?> photoFile = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => BorrowersCompanion.insert(
                id: id,
                displayId: displayId,
                name: name,
                phone: phone,
                address: address,
                photoFile: photoFile,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BorrowersTable, Borrower>(table),
                  $$BorrowersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (recordsRefs) db.records],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (recordsRefs)
                    await $_getPrefetchedDataByColumns<
                      Borrower,
                      $BorrowersTable,
                      Record,
                      $RecordsTable
                    >(
                      currentTable: table,
                      referencedTable: $$BorrowersTableReferences
                          ._recordsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$BorrowersTableReferences(db, table, p0).recordsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'borrower_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$BorrowersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BorrowersTable,
      Borrower,
      $$BorrowersTableFilterComposer,
      $$BorrowersTableOrderingComposer,
      $$BorrowersTableAnnotationComposer,
      $$BorrowersTableCreateCompanionBuilder,
      $$BorrowersTableUpdateCompanionBuilder,
      (Borrower, $$BorrowersTableReferences),
      Borrower,
      PrefetchHooks Function({bool recordsRefs})
    >;
typedef $$LendersTableCreateCompanionBuilder =
    LendersCompanion Function({
      required String id,
      required String displayId,
      required LenderType lenderType,
      required String name,
      Value<String?> phone,
      Value<String?> institutionDetails,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$LendersTableUpdateCompanionBuilder =
    LendersCompanion Function({
      Value<String> id,
      Value<String> displayId,
      Value<LenderType> lenderType,
      Value<String> name,
      Value<String?> phone,
      Value<String?> institutionDetails,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$LendersTableReferences
    extends BaseReferences<_$AppDatabase, $LendersTable, Lender> {
  $$LendersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RecordsTable, List<Record>> _recordsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.records,
    aliasName: 'lenders__id__records__lender_id',
  );

  $$RecordsTableProcessedTableManager get recordsRefs {
    final manager = $$RecordsTableTableManager(
      $_db,
      $_db.records,
    ).filter((f) => f.lenderId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_recordsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LendersTableFilterComposer
    extends Composer<_$AppDatabase, $LendersTable> {
  $$LendersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayId => $composableBuilder(
    column: $table.displayId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<LenderType, LenderType, String>
  get lenderType => $composableBuilder(
    column: $table.lenderType,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get institutionDetails => $composableBuilder(
    column: $table.institutionDetails,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> recordsRefs(
    Expression<bool> Function($$RecordsTableFilterComposer f) f,
  ) {
    final $$RecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.lenderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableFilterComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LendersTableOrderingComposer
    extends Composer<_$AppDatabase, $LendersTable> {
  $$LendersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayId => $composableBuilder(
    column: $table.displayId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lenderType => $composableBuilder(
    column: $table.lenderType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get institutionDetails => $composableBuilder(
    column: $table.institutionDetails,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LendersTableAnnotationComposer
    extends Composer<_$AppDatabase, $LendersTable> {
  $$LendersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get displayId =>
      $composableBuilder(column: $table.displayId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LenderType, String> get lenderType =>
      $composableBuilder(
        column: $table.lenderType,
        builder: (column) => column,
      );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get institutionDetails => $composableBuilder(
    column: $table.institutionDetails,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> recordsRefs<T extends Object>(
    Expression<T> Function($$RecordsTableAnnotationComposer a) f,
  ) {
    final $$RecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.lenderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LendersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LendersTable,
          Lender,
          $$LendersTableFilterComposer,
          $$LendersTableOrderingComposer,
          $$LendersTableAnnotationComposer,
          $$LendersTableCreateCompanionBuilder,
          $$LendersTableUpdateCompanionBuilder,
          (Lender, $$LendersTableReferences),
          Lender,
          PrefetchHooks Function({bool recordsRefs})
        > {
  $$LendersTableTableManager(_$AppDatabase db, $LendersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LendersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LendersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LendersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> displayId = const Value.absent(),
                Value<LenderType> lenderType = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> phone = const Value.absent(),
                Value<String?> institutionDetails = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LendersCompanion(
                id: id,
                displayId: displayId,
                lenderType: lenderType,
                name: name,
                phone: phone,
                institutionDetails: institutionDetails,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String displayId,
                required LenderType lenderType,
                required String name,
                Value<String?> phone = const Value.absent(),
                Value<String?> institutionDetails = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LendersCompanion.insert(
                id: id,
                displayId: displayId,
                lenderType: lenderType,
                name: name,
                phone: phone,
                institutionDetails: institutionDetails,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LendersTable, Lender>(table),
                  $$LendersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (recordsRefs) db.records],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (recordsRefs)
                    await $_getPrefetchedDataByColumns<
                      Lender,
                      $LendersTable,
                      Record,
                      $RecordsTable
                    >(
                      currentTable: table,
                      referencedTable: $$LendersTableReferences
                          ._recordsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$LendersTableReferences(db, table, p0).recordsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'lender_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$LendersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LendersTable,
      Lender,
      $$LendersTableFilterComposer,
      $$LendersTableOrderingComposer,
      $$LendersTableAnnotationComposer,
      $$LendersTableCreateCompanionBuilder,
      $$LendersTableUpdateCompanionBuilder,
      (Lender, $$LendersTableReferences),
      Lender,
      PrefetchHooks Function({bool recordsRefs})
    >;
typedef $$RecordsTableCreateCompanionBuilder =
    RecordsCompanion Function({
      required String id,
      required String transactionId,
      Value<int> txnSeq,
      required RecordType type,
      Value<String?> borrowerId,
      Value<String?> lenderId,
      required DateOnly startDate,
      required Money principalAmount,
      required int interestRate,
      Value<DateOnly?> endDate,
      required RecordStatus status,
      Value<DateOnly?> settledDate,
      Value<Money?> calculatedInterest,
      Value<String?> linkedRecordId,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$RecordsTableUpdateCompanionBuilder =
    RecordsCompanion Function({
      Value<String> id,
      Value<String> transactionId,
      Value<int> txnSeq,
      Value<RecordType> type,
      Value<String?> borrowerId,
      Value<String?> lenderId,
      Value<DateOnly> startDate,
      Value<Money> principalAmount,
      Value<int> interestRate,
      Value<DateOnly?> endDate,
      Value<RecordStatus> status,
      Value<DateOnly?> settledDate,
      Value<Money?> calculatedInterest,
      Value<String?> linkedRecordId,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

final class $$RecordsTableReferences
    extends BaseReferences<_$AppDatabase, $RecordsTable, Record> {
  $$RecordsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BorrowersTable _borrowerIdTable(_$AppDatabase db) =>
      db.borrowers.createAlias('records__borrower_id__borrowers__id');

  $$BorrowersTableProcessedTableManager? get borrowerId {
    final $_column = $_itemColumn<String>('borrower_id');
    if ($_column == null) return null;
    final manager = $$BorrowersTableTableManager(
      $_db,
      $_db.borrowers,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_borrowerIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $LendersTable _lenderIdTable(_$AppDatabase db) =>
      db.lenders.createAlias('records__lender_id__lenders__id');

  $$LendersTableProcessedTableManager? get lenderId {
    final $_column = $_itemColumn<String>('lender_id');
    if ($_column == null) return null;
    final manager = $$LendersTableTableManager(
      $_db,
      $_db.lenders,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_lenderIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $RecordsTable _linkedRecordIdTable(_$AppDatabase db) =>
      db.records.createAlias('records__linked_record_id__records__id');

  $$RecordsTableProcessedTableManager? get linkedRecordId {
    final $_column = $_itemColumn<String>('linked_record_id');
    if ($_column == null) return null;
    final manager = $$RecordsTableTableManager(
      $_db,
      $_db.records,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_linkedRecordIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$LedgerItemsTable, List<LedgerItem>>
  _ledgerItemsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.ledgerItems,
    aliasName: 'records__id__ledger_items__record_id',
  );

  $$LedgerItemsTableProcessedTableManager get ledgerItemsRefs {
    final manager = $$LedgerItemsTableTableManager(
      $_db,
      $_db.ledgerItems,
    ).filter((f) => f.recordId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_ledgerItemsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PaymentsTable, List<Payment>> _paymentsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.payments,
    aliasName: 'records__id__payments__record_id',
  );

  $$PaymentsTableProcessedTableManager get paymentsRefs {
    final manager = $$PaymentsTableTableManager(
      $_db,
      $_db.payments,
    ).filter((f) => f.recordId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_paymentsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$AdvancesTable, List<Advance>> _advancesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.advances,
    aliasName: 'records__id__advances__record_id',
  );

  $$AdvancesTableProcessedTableManager get advancesRefs {
    final manager = $$AdvancesTableTableManager(
      $_db,
      $_db.advances,
    ).filter((f) => f.recordId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_advancesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RecordsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordsTable> {
  $$RecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transactionId => $composableBuilder(
    column: $table.transactionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get txnSeq => $composableBuilder(
    column: $table.txnSeq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<RecordType, RecordType, String> get type =>
      $composableBuilder(
        column: $table.type,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateOnly, DateOnly, String> get startDate =>
      $composableBuilder(
        column: $table.startDate,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<Money, Money, int> get principalAmount =>
      $composableBuilder(
        column: $table.principalAmount,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get interestRate => $composableBuilder(
    column: $table.interestRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateOnly?, DateOnly, String> get endDate =>
      $composableBuilder(
        column: $table.endDate,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<RecordStatus, RecordStatus, String>
  get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<DateOnly?, DateOnly, String> get settledDate =>
      $composableBuilder(
        column: $table.settledDate,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<Money?, Money, int> get calculatedInterest =>
      $composableBuilder(
        column: $table.calculatedInterest,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$BorrowersTableFilterComposer get borrowerId {
    final $$BorrowersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.borrowerId,
      referencedTable: $db.borrowers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BorrowersTableFilterComposer(
            $db: $db,
            $table: $db.borrowers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LendersTableFilterComposer get lenderId {
    final $$LendersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.lenderId,
      referencedTable: $db.lenders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LendersTableFilterComposer(
            $db: $db,
            $table: $db.lenders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecordsTableFilterComposer get linkedRecordId {
    final $$RecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedRecordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableFilterComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> ledgerItemsRefs(
    Expression<bool> Function($$LedgerItemsTableFilterComposer f) f,
  ) {
    final $$LedgerItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerItems,
      getReferencedColumn: (t) => t.recordId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerItemsTableFilterComposer(
            $db: $db,
            $table: $db.ledgerItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> paymentsRefs(
    Expression<bool> Function($$PaymentsTableFilterComposer f) f,
  ) {
    final $$PaymentsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.payments,
      getReferencedColumn: (t) => t.recordId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentsTableFilterComposer(
            $db: $db,
            $table: $db.payments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> advancesRefs(
    Expression<bool> Function($$AdvancesTableFilterComposer f) f,
  ) {
    final $$AdvancesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.advances,
      getReferencedColumn: (t) => t.recordId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdvancesTableFilterComposer(
            $db: $db,
            $table: $db.advances,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordsTable> {
  $$RecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transactionId => $composableBuilder(
    column: $table.transactionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get txnSeq => $composableBuilder(
    column: $table.txnSeq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startDate => $composableBuilder(
    column: $table.startDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get principalAmount => $composableBuilder(
    column: $table.principalAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get interestRate => $composableBuilder(
    column: $table.interestRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endDate => $composableBuilder(
    column: $table.endDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get settledDate => $composableBuilder(
    column: $table.settledDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get calculatedInterest => $composableBuilder(
    column: $table.calculatedInterest,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$BorrowersTableOrderingComposer get borrowerId {
    final $$BorrowersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.borrowerId,
      referencedTable: $db.borrowers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BorrowersTableOrderingComposer(
            $db: $db,
            $table: $db.borrowers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LendersTableOrderingComposer get lenderId {
    final $$LendersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.lenderId,
      referencedTable: $db.lenders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LendersTableOrderingComposer(
            $db: $db,
            $table: $db.lenders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecordsTableOrderingComposer get linkedRecordId {
    final $$RecordsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedRecordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableOrderingComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordsTable> {
  $$RecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get transactionId => $composableBuilder(
    column: $table.transactionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get txnSeq =>
      $composableBuilder(column: $table.txnSeq, builder: (column) => column);

  GeneratedColumnWithTypeConverter<RecordType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateOnly, String> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Money, int> get principalAmount =>
      $composableBuilder(
        column: $table.principalAmount,
        builder: (column) => column,
      );

  GeneratedColumn<int> get interestRate => $composableBuilder(
    column: $table.interestRate,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateOnly?, String> get endDate =>
      $composableBuilder(column: $table.endDate, builder: (column) => column);

  GeneratedColumnWithTypeConverter<RecordStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateOnly?, String> get settledDate =>
      $composableBuilder(
        column: $table.settledDate,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<Money?, int> get calculatedInterest =>
      $composableBuilder(
        column: $table.calculatedInterest,
        builder: (column) => column,
      );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$BorrowersTableAnnotationComposer get borrowerId {
    final $$BorrowersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.borrowerId,
      referencedTable: $db.borrowers,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BorrowersTableAnnotationComposer(
            $db: $db,
            $table: $db.borrowers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LendersTableAnnotationComposer get lenderId {
    final $$LendersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.lenderId,
      referencedTable: $db.lenders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LendersTableAnnotationComposer(
            $db: $db,
            $table: $db.lenders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$RecordsTableAnnotationComposer get linkedRecordId {
    final $$RecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.linkedRecordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> ledgerItemsRefs<T extends Object>(
    Expression<T> Function($$LedgerItemsTableAnnotationComposer a) f,
  ) {
    final $$LedgerItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ledgerItems,
      getReferencedColumn: (t) => t.recordId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.ledgerItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> paymentsRefs<T extends Object>(
    Expression<T> Function($$PaymentsTableAnnotationComposer a) f,
  ) {
    final $$PaymentsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.payments,
      getReferencedColumn: (t) => t.recordId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PaymentsTableAnnotationComposer(
            $db: $db,
            $table: $db.payments,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> advancesRefs<T extends Object>(
    Expression<T> Function($$AdvancesTableAnnotationComposer a) f,
  ) {
    final $$AdvancesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.advances,
      getReferencedColumn: (t) => t.recordId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AdvancesTableAnnotationComposer(
            $db: $db,
            $table: $db.advances,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordsTable,
          Record,
          $$RecordsTableFilterComposer,
          $$RecordsTableOrderingComposer,
          $$RecordsTableAnnotationComposer,
          $$RecordsTableCreateCompanionBuilder,
          $$RecordsTableUpdateCompanionBuilder,
          (Record, $$RecordsTableReferences),
          Record,
          PrefetchHooks Function({
            bool borrowerId,
            bool lenderId,
            bool linkedRecordId,
            bool ledgerItemsRefs,
            bool paymentsRefs,
            bool advancesRefs,
          })
        > {
  $$RecordsTableTableManager(_$AppDatabase db, $RecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> transactionId = const Value.absent(),
                Value<int> txnSeq = const Value.absent(),
                Value<RecordType> type = const Value.absent(),
                Value<String?> borrowerId = const Value.absent(),
                Value<String?> lenderId = const Value.absent(),
                Value<DateOnly> startDate = const Value.absent(),
                Value<Money> principalAmount = const Value.absent(),
                Value<int> interestRate = const Value.absent(),
                Value<DateOnly?> endDate = const Value.absent(),
                Value<RecordStatus> status = const Value.absent(),
                Value<DateOnly?> settledDate = const Value.absent(),
                Value<Money?> calculatedInterest = const Value.absent(),
                Value<String?> linkedRecordId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordsCompanion(
                id: id,
                transactionId: transactionId,
                txnSeq: txnSeq,
                type: type,
                borrowerId: borrowerId,
                lenderId: lenderId,
                startDate: startDate,
                principalAmount: principalAmount,
                interestRate: interestRate,
                endDate: endDate,
                status: status,
                settledDate: settledDate,
                calculatedInterest: calculatedInterest,
                linkedRecordId: linkedRecordId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String transactionId,
                Value<int> txnSeq = const Value.absent(),
                required RecordType type,
                Value<String?> borrowerId = const Value.absent(),
                Value<String?> lenderId = const Value.absent(),
                required DateOnly startDate,
                required Money principalAmount,
                required int interestRate,
                Value<DateOnly?> endDate = const Value.absent(),
                required RecordStatus status,
                Value<DateOnly?> settledDate = const Value.absent(),
                Value<Money?> calculatedInterest = const Value.absent(),
                Value<String?> linkedRecordId = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => RecordsCompanion.insert(
                id: id,
                transactionId: transactionId,
                txnSeq: txnSeq,
                type: type,
                borrowerId: borrowerId,
                lenderId: lenderId,
                startDate: startDate,
                principalAmount: principalAmount,
                interestRate: interestRate,
                endDate: endDate,
                status: status,
                settledDate: settledDate,
                calculatedInterest: calculatedInterest,
                linkedRecordId: linkedRecordId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordsTable, Record>(table),
                  $$RecordsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                borrowerId = false,
                lenderId = false,
                linkedRecordId = false,
                ledgerItemsRefs = false,
                paymentsRefs = false,
                advancesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (ledgerItemsRefs) db.ledgerItems,
                    if (paymentsRefs) db.payments,
                    if (advancesRefs) db.advances,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (borrowerId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.borrowerId,
                                    referencedTable: $$RecordsTableReferences
                                        ._borrowerIdTable(db),
                                    referencedColumn: $$RecordsTableReferences
                                        ._borrowerIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }
                        if (lenderId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.lenderId,
                                    referencedTable: $$RecordsTableReferences
                                        ._lenderIdTable(db),
                                    referencedColumn: $$RecordsTableReferences
                                        ._lenderIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }
                        if (linkedRecordId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.linkedRecordId,
                                    referencedTable: $$RecordsTableReferences
                                        ._linkedRecordIdTable(db),
                                    referencedColumn: $$RecordsTableReferences
                                        ._linkedRecordIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (ledgerItemsRefs)
                        await $_getPrefetchedDataByColumns<
                          Record,
                          $RecordsTable,
                          LedgerItem,
                          $LedgerItemsTable
                        >(
                          currentTable: table,
                          referencedTable: $$RecordsTableReferences
                              ._ledgerItemsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecordsTableReferences(
                                db,
                                table,
                                p0,
                              ).ledgerItemsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'record_id',
                          typedResults: items,
                        ),
                      if (paymentsRefs)
                        await $_getPrefetchedDataByColumns<
                          Record,
                          $RecordsTable,
                          Payment,
                          $PaymentsTable
                        >(
                          currentTable: table,
                          referencedTable: $$RecordsTableReferences
                              ._paymentsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecordsTableReferences(
                                db,
                                table,
                                p0,
                              ).paymentsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'record_id',
                          typedResults: items,
                        ),
                      if (advancesRefs)
                        await $_getPrefetchedDataByColumns<
                          Record,
                          $RecordsTable,
                          Advance,
                          $AdvancesTable
                        >(
                          currentTable: table,
                          referencedTable: $$RecordsTableReferences
                              ._advancesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RecordsTableReferences(
                                db,
                                table,
                                p0,
                              ).advancesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'record_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordsTable,
      Record,
      $$RecordsTableFilterComposer,
      $$RecordsTableOrderingComposer,
      $$RecordsTableAnnotationComposer,
      $$RecordsTableCreateCompanionBuilder,
      $$RecordsTableUpdateCompanionBuilder,
      (Record, $$RecordsTableReferences),
      Record,
      PrefetchHooks Function({
        bool borrowerId,
        bool lenderId,
        bool linkedRecordId,
        bool ledgerItemsRefs,
        bool paymentsRefs,
        bool advancesRefs,
      })
    >;
typedef $$LedgerItemsTableCreateCompanionBuilder =
    LedgerItemsCompanion Function({
      required String id,
      required String recordId,
      required String name,
      required String itemCategory,
      Value<String?> description,
      required int weight,
      required int purity,
      required Money rate,
      required Money itemValue,
      required int lendPercentage,
      required Money lendableAmount,
      Value<String?> sourceItemId,
      Value<int> sortOrder,
      Value<int> rowid,
    });
typedef $$LedgerItemsTableUpdateCompanionBuilder =
    LedgerItemsCompanion Function({
      Value<String> id,
      Value<String> recordId,
      Value<String> name,
      Value<String> itemCategory,
      Value<String?> description,
      Value<int> weight,
      Value<int> purity,
      Value<Money> rate,
      Value<Money> itemValue,
      Value<int> lendPercentage,
      Value<Money> lendableAmount,
      Value<String?> sourceItemId,
      Value<int> sortOrder,
      Value<int> rowid,
    });

final class $$LedgerItemsTableReferences
    extends BaseReferences<_$AppDatabase, $LedgerItemsTable, LedgerItem> {
  $$LedgerItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RecordsTable _recordIdTable(_$AppDatabase db) =>
      db.records.createAlias('ledger_items__record_id__records__id');

  $$RecordsTableProcessedTableManager get recordId {
    final $_column = $_itemColumn<String>('record_id')!;

    final manager = $$RecordsTableTableManager(
      $_db,
      $_db.records,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $LedgerItemsTable _sourceItemIdTable(_$AppDatabase db) => db
      .ledgerItems
      .createAlias('ledger_items__source_item_id__ledger_items__id');

  $$LedgerItemsTableProcessedTableManager? get sourceItemId {
    final $_column = $_itemColumn<String>('source_item_id');
    if ($_column == null) return null;
    final manager = $$LedgerItemsTableTableManager(
      $_db,
      $_db.ledgerItems,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sourceItemIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ItemImagesTable, List<ItemImage>>
  _itemImagesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.itemImages,
    aliasName: 'ledger_items__id__item_images__item_id',
  );

  $$ItemImagesTableProcessedTableManager get itemImagesRefs {
    final manager = $$ItemImagesTableTableManager(
      $_db,
      $_db.itemImages,
    ).filter((f) => f.itemId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_itemImagesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LedgerItemsTableFilterComposer
    extends Composer<_$AppDatabase, $LedgerItemsTable> {
  $$LedgerItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemCategory => $composableBuilder(
    column: $table.itemCategory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get purity => $composableBuilder(
    column: $table.purity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Money, Money, int> get rate =>
      $composableBuilder(
        column: $table.rate,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<Money, Money, int> get itemValue =>
      $composableBuilder(
        column: $table.itemValue,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get lendPercentage => $composableBuilder(
    column: $table.lendPercentage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Money, Money, int> get lendableAmount =>
      $composableBuilder(
        column: $table.lendableAmount,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  $$RecordsTableFilterComposer get recordId {
    final $$RecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableFilterComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LedgerItemsTableFilterComposer get sourceItemId {
    final $$LedgerItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sourceItemId,
      referencedTable: $db.ledgerItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerItemsTableFilterComposer(
            $db: $db,
            $table: $db.ledgerItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> itemImagesRefs(
    Expression<bool> Function($$ItemImagesTableFilterComposer f) f,
  ) {
    final $$ItemImagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.itemImages,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemImagesTableFilterComposer(
            $db: $db,
            $table: $db.itemImages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LedgerItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $LedgerItemsTable> {
  $$LedgerItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemCategory => $composableBuilder(
    column: $table.itemCategory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get purity => $composableBuilder(
    column: $table.purity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rate => $composableBuilder(
    column: $table.rate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get itemValue => $composableBuilder(
    column: $table.itemValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lendPercentage => $composableBuilder(
    column: $table.lendPercentage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lendableAmount => $composableBuilder(
    column: $table.lendableAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordsTableOrderingComposer get recordId {
    final $$RecordsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableOrderingComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LedgerItemsTableOrderingComposer get sourceItemId {
    final $$LedgerItemsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sourceItemId,
      referencedTable: $db.ledgerItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerItemsTableOrderingComposer(
            $db: $db,
            $table: $db.ledgerItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LedgerItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LedgerItemsTable> {
  $$LedgerItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get itemCategory => $composableBuilder(
    column: $table.itemCategory,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<int> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<int> get purity =>
      $composableBuilder(column: $table.purity, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Money, int> get rate =>
      $composableBuilder(column: $table.rate, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Money, int> get itemValue =>
      $composableBuilder(column: $table.itemValue, builder: (column) => column);

  GeneratedColumn<int> get lendPercentage => $composableBuilder(
    column: $table.lendPercentage,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<Money, int> get lendableAmount =>
      $composableBuilder(
        column: $table.lendableAmount,
        builder: (column) => column,
      );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  $$RecordsTableAnnotationComposer get recordId {
    final $$RecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$LedgerItemsTableAnnotationComposer get sourceItemId {
    final $$LedgerItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sourceItemId,
      referencedTable: $db.ledgerItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.ledgerItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> itemImagesRefs<T extends Object>(
    Expression<T> Function($$ItemImagesTableAnnotationComposer a) f,
  ) {
    final $$ItemImagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.itemImages,
      getReferencedColumn: (t) => t.itemId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ItemImagesTableAnnotationComposer(
            $db: $db,
            $table: $db.itemImages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LedgerItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LedgerItemsTable,
          LedgerItem,
          $$LedgerItemsTableFilterComposer,
          $$LedgerItemsTableOrderingComposer,
          $$LedgerItemsTableAnnotationComposer,
          $$LedgerItemsTableCreateCompanionBuilder,
          $$LedgerItemsTableUpdateCompanionBuilder,
          (LedgerItem, $$LedgerItemsTableReferences),
          LedgerItem,
          PrefetchHooks Function({
            bool recordId,
            bool sourceItemId,
            bool itemImagesRefs,
          })
        > {
  $$LedgerItemsTableTableManager(_$AppDatabase db, $LedgerItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LedgerItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LedgerItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LedgerItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> recordId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> itemCategory = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int> weight = const Value.absent(),
                Value<int> purity = const Value.absent(),
                Value<Money> rate = const Value.absent(),
                Value<Money> itemValue = const Value.absent(),
                Value<int> lendPercentage = const Value.absent(),
                Value<Money> lendableAmount = const Value.absent(),
                Value<String?> sourceItemId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LedgerItemsCompanion(
                id: id,
                recordId: recordId,
                name: name,
                itemCategory: itemCategory,
                description: description,
                weight: weight,
                purity: purity,
                rate: rate,
                itemValue: itemValue,
                lendPercentage: lendPercentage,
                lendableAmount: lendableAmount,
                sourceItemId: sourceItemId,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String recordId,
                required String name,
                required String itemCategory,
                Value<String?> description = const Value.absent(),
                required int weight,
                required int purity,
                required Money rate,
                required Money itemValue,
                required int lendPercentage,
                required Money lendableAmount,
                Value<String?> sourceItemId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LedgerItemsCompanion.insert(
                id: id,
                recordId: recordId,
                name: name,
                itemCategory: itemCategory,
                description: description,
                weight: weight,
                purity: purity,
                rate: rate,
                itemValue: itemValue,
                lendPercentage: lendPercentage,
                lendableAmount: lendableAmount,
                sourceItemId: sourceItemId,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LedgerItemsTable, LedgerItem>(table),
                  $$LedgerItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                recordId = false,
                sourceItemId = false,
                itemImagesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [if (itemImagesRefs) db.itemImages],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (recordId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.recordId,
                                    referencedTable:
                                        $$LedgerItemsTableReferences
                                            ._recordIdTable(db),
                                    referencedColumn:
                                        $$LedgerItemsTableReferences
                                            ._recordIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (sourceItemId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.sourceItemId,
                                    referencedTable:
                                        $$LedgerItemsTableReferences
                                            ._sourceItemIdTable(db),
                                    referencedColumn:
                                        $$LedgerItemsTableReferences
                                            ._sourceItemIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (itemImagesRefs)
                        await $_getPrefetchedDataByColumns<
                          LedgerItem,
                          $LedgerItemsTable,
                          ItemImage,
                          $ItemImagesTable
                        >(
                          currentTable: table,
                          referencedTable: $$LedgerItemsTableReferences
                              ._itemImagesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LedgerItemsTableReferences(
                                db,
                                table,
                                p0,
                              ).itemImagesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'item_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$LedgerItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LedgerItemsTable,
      LedgerItem,
      $$LedgerItemsTableFilterComposer,
      $$LedgerItemsTableOrderingComposer,
      $$LedgerItemsTableAnnotationComposer,
      $$LedgerItemsTableCreateCompanionBuilder,
      $$LedgerItemsTableUpdateCompanionBuilder,
      (LedgerItem, $$LedgerItemsTableReferences),
      LedgerItem,
      PrefetchHooks Function({
        bool recordId,
        bool sourceItemId,
        bool itemImagesRefs,
      })
    >;
typedef $$ItemImagesTableCreateCompanionBuilder =
    ItemImagesCompanion Function({
      required String id,
      required String itemId,
      required String file,
      required int createdAt,
      required int sortOrder,
      Value<int> rowid,
    });
typedef $$ItemImagesTableUpdateCompanionBuilder =
    ItemImagesCompanion Function({
      Value<String> id,
      Value<String> itemId,
      Value<String> file,
      Value<int> createdAt,
      Value<int> sortOrder,
      Value<int> rowid,
    });

final class $$ItemImagesTableReferences
    extends BaseReferences<_$AppDatabase, $ItemImagesTable, ItemImage> {
  $$ItemImagesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $LedgerItemsTable _itemIdTable(_$AppDatabase db) =>
      db.ledgerItems.createAlias('item_images__item_id__ledger_items__id');

  $$LedgerItemsTableProcessedTableManager get itemId {
    final $_column = $_itemColumn<String>('item_id')!;

    final manager = $$LedgerItemsTableTableManager(
      $_db,
      $_db.ledgerItems,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_itemIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ItemImagesTableFilterComposer
    extends Composer<_$AppDatabase, $ItemImagesTable> {
  $$ItemImagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get file => $composableBuilder(
    column: $table.file,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  $$LedgerItemsTableFilterComposer get itemId {
    final $$LedgerItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.ledgerItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerItemsTableFilterComposer(
            $db: $db,
            $table: $db.ledgerItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ItemImagesTableOrderingComposer
    extends Composer<_$AppDatabase, $ItemImagesTable> {
  $$ItemImagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get file => $composableBuilder(
    column: $table.file,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  $$LedgerItemsTableOrderingComposer get itemId {
    final $$LedgerItemsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.ledgerItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerItemsTableOrderingComposer(
            $db: $db,
            $table: $db.ledgerItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ItemImagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ItemImagesTable> {
  $$ItemImagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get file =>
      $composableBuilder(column: $table.file, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  $$LedgerItemsTableAnnotationComposer get itemId {
    final $$LedgerItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.itemId,
      referencedTable: $db.ledgerItems,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LedgerItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.ledgerItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ItemImagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ItemImagesTable,
          ItemImage,
          $$ItemImagesTableFilterComposer,
          $$ItemImagesTableOrderingComposer,
          $$ItemImagesTableAnnotationComposer,
          $$ItemImagesTableCreateCompanionBuilder,
          $$ItemImagesTableUpdateCompanionBuilder,
          (ItemImage, $$ItemImagesTableReferences),
          ItemImage,
          PrefetchHooks Function({bool itemId})
        > {
  $$ItemImagesTableTableManager(_$AppDatabase db, $ItemImagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ItemImagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ItemImagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ItemImagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> file = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemImagesCompanion(
                id: id,
                itemId: itemId,
                file: file,
                createdAt: createdAt,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String itemId,
                required String file,
                required int createdAt,
                required int sortOrder,
                Value<int> rowid = const Value.absent(),
              }) => ItemImagesCompanion.insert(
                id: id,
                itemId: itemId,
                file: file,
                createdAt: createdAt,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ItemImagesTable, ItemImage>(table),
                  $$ItemImagesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({itemId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (itemId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.itemId,
                                referencedTable: $$ItemImagesTableReferences
                                    ._itemIdTable(db),
                                referencedColumn: $$ItemImagesTableReferences
                                    ._itemIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ItemImagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ItemImagesTable,
      ItemImage,
      $$ItemImagesTableFilterComposer,
      $$ItemImagesTableOrderingComposer,
      $$ItemImagesTableAnnotationComposer,
      $$ItemImagesTableCreateCompanionBuilder,
      $$ItemImagesTableUpdateCompanionBuilder,
      (ItemImage, $$ItemImagesTableReferences),
      ItemImage,
      PrefetchHooks Function({bool itemId})
    >;
typedef $$PaymentsTableCreateCompanionBuilder =
    PaymentsCompanion Function({
      required String id,
      required String recordId,
      required Money amount,
      required DateOnly date,
      Value<String?> notes,
      required Money interestPaid,
      required Money principalPaid,
      required String paymentId,
      Value<int> rowid,
    });
typedef $$PaymentsTableUpdateCompanionBuilder =
    PaymentsCompanion Function({
      Value<String> id,
      Value<String> recordId,
      Value<Money> amount,
      Value<DateOnly> date,
      Value<String?> notes,
      Value<Money> interestPaid,
      Value<Money> principalPaid,
      Value<String> paymentId,
      Value<int> rowid,
    });

final class $$PaymentsTableReferences
    extends BaseReferences<_$AppDatabase, $PaymentsTable, Payment> {
  $$PaymentsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RecordsTable _recordIdTable(_$AppDatabase db) =>
      db.records.createAlias('payments__record_id__records__id');

  $$RecordsTableProcessedTableManager get recordId {
    final $_column = $_itemColumn<String>('record_id')!;

    final manager = $$RecordsTableTableManager(
      $_db,
      $_db.records,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PaymentsTableFilterComposer
    extends Composer<_$AppDatabase, $PaymentsTable> {
  $$PaymentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Money, Money, int> get amount =>
      $composableBuilder(
        column: $table.amount,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateOnly, DateOnly, String> get date =>
      $composableBuilder(
        column: $table.date,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Money, Money, int> get interestPaid =>
      $composableBuilder(
        column: $table.interestPaid,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<Money, Money, int> get principalPaid =>
      $composableBuilder(
        column: $table.principalPaid,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get paymentId => $composableBuilder(
    column: $table.paymentId,
    builder: (column) => ColumnFilters(column),
  );

  $$RecordsTableFilterComposer get recordId {
    final $$RecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableFilterComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PaymentsTableOrderingComposer
    extends Composer<_$AppDatabase, $PaymentsTable> {
  $$PaymentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get interestPaid => $composableBuilder(
    column: $table.interestPaid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get principalPaid => $composableBuilder(
    column: $table.principalPaid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paymentId => $composableBuilder(
    column: $table.paymentId,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordsTableOrderingComposer get recordId {
    final $$RecordsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableOrderingComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PaymentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PaymentsTable> {
  $$PaymentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Money, int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateOnly, String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Money, int> get interestPaid =>
      $composableBuilder(
        column: $table.interestPaid,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<Money, int> get principalPaid =>
      $composableBuilder(
        column: $table.principalPaid,
        builder: (column) => column,
      );

  GeneratedColumn<String> get paymentId =>
      $composableBuilder(column: $table.paymentId, builder: (column) => column);

  $$RecordsTableAnnotationComposer get recordId {
    final $$RecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PaymentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PaymentsTable,
          Payment,
          $$PaymentsTableFilterComposer,
          $$PaymentsTableOrderingComposer,
          $$PaymentsTableAnnotationComposer,
          $$PaymentsTableCreateCompanionBuilder,
          $$PaymentsTableUpdateCompanionBuilder,
          (Payment, $$PaymentsTableReferences),
          Payment,
          PrefetchHooks Function({bool recordId})
        > {
  $$PaymentsTableTableManager(_$AppDatabase db, $PaymentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PaymentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PaymentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PaymentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> recordId = const Value.absent(),
                Value<Money> amount = const Value.absent(),
                Value<DateOnly> date = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<Money> interestPaid = const Value.absent(),
                Value<Money> principalPaid = const Value.absent(),
                Value<String> paymentId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PaymentsCompanion(
                id: id,
                recordId: recordId,
                amount: amount,
                date: date,
                notes: notes,
                interestPaid: interestPaid,
                principalPaid: principalPaid,
                paymentId: paymentId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String recordId,
                required Money amount,
                required DateOnly date,
                Value<String?> notes = const Value.absent(),
                required Money interestPaid,
                required Money principalPaid,
                required String paymentId,
                Value<int> rowid = const Value.absent(),
              }) => PaymentsCompanion.insert(
                id: id,
                recordId: recordId,
                amount: amount,
                date: date,
                notes: notes,
                interestPaid: interestPaid,
                principalPaid: principalPaid,
                paymentId: paymentId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PaymentsTable, Payment>(table),
                  $$PaymentsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (recordId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.recordId,
                                referencedTable: $$PaymentsTableReferences
                                    ._recordIdTable(db),
                                referencedColumn: $$PaymentsTableReferences
                                    ._recordIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PaymentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PaymentsTable,
      Payment,
      $$PaymentsTableFilterComposer,
      $$PaymentsTableOrderingComposer,
      $$PaymentsTableAnnotationComposer,
      $$PaymentsTableCreateCompanionBuilder,
      $$PaymentsTableUpdateCompanionBuilder,
      (Payment, $$PaymentsTableReferences),
      Payment,
      PrefetchHooks Function({bool recordId})
    >;
typedef $$AdvancesTableCreateCompanionBuilder =
    AdvancesCompanion Function({
      required String id,
      required String recordId,
      required String advanceId,
      required Money amount,
      required DateOnly date,
      Value<String?> notes,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$AdvancesTableUpdateCompanionBuilder =
    AdvancesCompanion Function({
      Value<String> id,
      Value<String> recordId,
      Value<String> advanceId,
      Value<Money> amount,
      Value<DateOnly> date,
      Value<String?> notes,
      Value<int> createdAt,
      Value<int> rowid,
    });

final class $$AdvancesTableReferences
    extends BaseReferences<_$AppDatabase, $AdvancesTable, Advance> {
  $$AdvancesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RecordsTable _recordIdTable(_$AppDatabase db) =>
      db.records.createAlias('advances__record_id__records__id');

  $$RecordsTableProcessedTableManager get recordId {
    final $_column = $_itemColumn<String>('record_id')!;

    final manager = $$RecordsTableTableManager(
      $_db,
      $_db.records,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_recordIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AdvancesTableFilterComposer
    extends Composer<_$AppDatabase, $AdvancesTable> {
  $$AdvancesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get advanceId => $composableBuilder(
    column: $table.advanceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Money, Money, int> get amount =>
      $composableBuilder(
        column: $table.amount,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateOnly, DateOnly, String> get date =>
      $composableBuilder(
        column: $table.date,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$RecordsTableFilterComposer get recordId {
    final $$RecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableFilterComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdvancesTableOrderingComposer
    extends Composer<_$AppDatabase, $AdvancesTable> {
  $$AdvancesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get advanceId => $composableBuilder(
    column: $table.advanceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$RecordsTableOrderingComposer get recordId {
    final $$RecordsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableOrderingComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdvancesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AdvancesTable> {
  $$AdvancesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get advanceId =>
      $composableBuilder(column: $table.advanceId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Money, int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateOnly, String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$RecordsTableAnnotationComposer get recordId {
    final $$RecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.recordId,
      referencedTable: $db.records,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.records,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AdvancesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AdvancesTable,
          Advance,
          $$AdvancesTableFilterComposer,
          $$AdvancesTableOrderingComposer,
          $$AdvancesTableAnnotationComposer,
          $$AdvancesTableCreateCompanionBuilder,
          $$AdvancesTableUpdateCompanionBuilder,
          (Advance, $$AdvancesTableReferences),
          Advance,
          PrefetchHooks Function({bool recordId})
        > {
  $$AdvancesTableTableManager(_$AppDatabase db, $AdvancesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AdvancesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AdvancesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AdvancesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> recordId = const Value.absent(),
                Value<String> advanceId = const Value.absent(),
                Value<Money> amount = const Value.absent(),
                Value<DateOnly> date = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AdvancesCompanion(
                id: id,
                recordId: recordId,
                advanceId: advanceId,
                amount: amount,
                date: date,
                notes: notes,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String recordId,
                required String advanceId,
                required Money amount,
                required DateOnly date,
                Value<String?> notes = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => AdvancesCompanion.insert(
                id: id,
                recordId: recordId,
                advanceId: advanceId,
                amount: amount,
                date: date,
                notes: notes,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AdvancesTable, Advance>(table),
                  $$AdvancesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({recordId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (recordId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.recordId,
                                referencedTable: $$AdvancesTableReferences
                                    ._recordIdTable(db),
                                referencedColumn: $$AdvancesTableReferences
                                    ._recordIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$AdvancesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AdvancesTable,
      Advance,
      $$AdvancesTableFilterComposer,
      $$AdvancesTableOrderingComposer,
      $$AdvancesTableAnnotationComposer,
      $$AdvancesTableCreateCompanionBuilder,
      $$AdvancesTableUpdateCompanionBuilder,
      (Advance, $$AdvancesTableReferences),
      Advance,
      PrefetchHooks Function({bool recordId})
    >;
typedef $$SettingsTableCreateCompanionBuilder =
    SettingsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String?> phone,
      Value<String> address,
      Value<int> defaultInterestRate,
      Value<String> defaultItemCategory,
      Value<int?> lastBackupAt,
      Value<int> dataRevision,
      Value<int> backedUpRevision,
      Value<String?> lastBackupError,
      Value<bool> autoBackupEnabled,
      Value<String?> restoreToken,
      Value<String?> lastDataBackupFile,
      Value<String> deviceTag,
      Value<String?> backupFolder,
      Value<bool> appLockEnabled,
      Value<int> lockTimeoutMinutes,
      Value<bool> notificationDetail,
      Value<bool> dbSuspect,
      Value<int?> lastDataCheckAt,
      Value<int?> lastDataCheckIssues,
      Value<bool> backupEncryptionEnabled,
      Value<bool> backupModeChosen,
      Value<bool> lockPromptDismissed,
      Value<int> auditRetentionMonths,
      Value<String?> lastAuditPurgeMonth,
    });
typedef $$SettingsTableUpdateCompanionBuilder =
    SettingsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String?> phone,
      Value<String> address,
      Value<int> defaultInterestRate,
      Value<String> defaultItemCategory,
      Value<int?> lastBackupAt,
      Value<int> dataRevision,
      Value<int> backedUpRevision,
      Value<String?> lastBackupError,
      Value<bool> autoBackupEnabled,
      Value<String?> restoreToken,
      Value<String?> lastDataBackupFile,
      Value<String> deviceTag,
      Value<String?> backupFolder,
      Value<bool> appLockEnabled,
      Value<int> lockTimeoutMinutes,
      Value<bool> notificationDetail,
      Value<bool> dbSuspect,
      Value<int?> lastDataCheckAt,
      Value<int?> lastDataCheckIssues,
      Value<bool> backupEncryptionEnabled,
      Value<bool> backupModeChosen,
      Value<bool> lockPromptDismissed,
      Value<int> auditRetentionMonths,
      Value<String?> lastAuditPurgeMonth,
    });

class $$SettingsTableFilterComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get defaultInterestRate => $composableBuilder(
    column: $table.defaultInterestRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultItemCategory => $composableBuilder(
    column: $table.defaultItemCategory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastBackupAt => $composableBuilder(
    column: $table.lastBackupAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dataRevision => $composableBuilder(
    column: $table.dataRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get backedUpRevision => $composableBuilder(
    column: $table.backedUpRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastBackupError => $composableBuilder(
    column: $table.lastBackupError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get autoBackupEnabled => $composableBuilder(
    column: $table.autoBackupEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get restoreToken => $composableBuilder(
    column: $table.restoreToken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastDataBackupFile => $composableBuilder(
    column: $table.lastDataBackupFile,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceTag => $composableBuilder(
    column: $table.deviceTag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get backupFolder => $composableBuilder(
    column: $table.backupFolder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get appLockEnabled => $composableBuilder(
    column: $table.appLockEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lockTimeoutMinutes => $composableBuilder(
    column: $table.lockTimeoutMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get notificationDetail => $composableBuilder(
    column: $table.notificationDetail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dbSuspect => $composableBuilder(
    column: $table.dbSuspect,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastDataCheckAt => $composableBuilder(
    column: $table.lastDataCheckAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastDataCheckIssues => $composableBuilder(
    column: $table.lastDataCheckIssues,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get backupEncryptionEnabled => $composableBuilder(
    column: $table.backupEncryptionEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get backupModeChosen => $composableBuilder(
    column: $table.backupModeChosen,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get lockPromptDismissed => $composableBuilder(
    column: $table.lockPromptDismissed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get auditRetentionMonths => $composableBuilder(
    column: $table.auditRetentionMonths,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastAuditPurgeMonth => $composableBuilder(
    column: $table.lastAuditPurgeMonth,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phone => $composableBuilder(
    column: $table.phone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get address => $composableBuilder(
    column: $table.address,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get defaultInterestRate => $composableBuilder(
    column: $table.defaultInterestRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultItemCategory => $composableBuilder(
    column: $table.defaultItemCategory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastBackupAt => $composableBuilder(
    column: $table.lastBackupAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dataRevision => $composableBuilder(
    column: $table.dataRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get backedUpRevision => $composableBuilder(
    column: $table.backedUpRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastBackupError => $composableBuilder(
    column: $table.lastBackupError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get autoBackupEnabled => $composableBuilder(
    column: $table.autoBackupEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get restoreToken => $composableBuilder(
    column: $table.restoreToken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastDataBackupFile => $composableBuilder(
    column: $table.lastDataBackupFile,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceTag => $composableBuilder(
    column: $table.deviceTag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get backupFolder => $composableBuilder(
    column: $table.backupFolder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get appLockEnabled => $composableBuilder(
    column: $table.appLockEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lockTimeoutMinutes => $composableBuilder(
    column: $table.lockTimeoutMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get notificationDetail => $composableBuilder(
    column: $table.notificationDetail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dbSuspect => $composableBuilder(
    column: $table.dbSuspect,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastDataCheckAt => $composableBuilder(
    column: $table.lastDataCheckAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastDataCheckIssues => $composableBuilder(
    column: $table.lastDataCheckIssues,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get backupEncryptionEnabled => $composableBuilder(
    column: $table.backupEncryptionEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get backupModeChosen => $composableBuilder(
    column: $table.backupModeChosen,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get lockPromptDismissed => $composableBuilder(
    column: $table.lockPromptDismissed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get auditRetentionMonths => $composableBuilder(
    column: $table.auditRetentionMonths,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastAuditPurgeMonth => $composableBuilder(
    column: $table.lastAuditPurgeMonth,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get address =>
      $composableBuilder(column: $table.address, builder: (column) => column);

  GeneratedColumn<int> get defaultInterestRate => $composableBuilder(
    column: $table.defaultInterestRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get defaultItemCategory => $composableBuilder(
    column: $table.defaultItemCategory,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastBackupAt => $composableBuilder(
    column: $table.lastBackupAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dataRevision => $composableBuilder(
    column: $table.dataRevision,
    builder: (column) => column,
  );

  GeneratedColumn<int> get backedUpRevision => $composableBuilder(
    column: $table.backedUpRevision,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastBackupError => $composableBuilder(
    column: $table.lastBackupError,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get autoBackupEnabled => $composableBuilder(
    column: $table.autoBackupEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get restoreToken => $composableBuilder(
    column: $table.restoreToken,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastDataBackupFile => $composableBuilder(
    column: $table.lastDataBackupFile,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deviceTag =>
      $composableBuilder(column: $table.deviceTag, builder: (column) => column);

  GeneratedColumn<String> get backupFolder => $composableBuilder(
    column: $table.backupFolder,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get appLockEnabled => $composableBuilder(
    column: $table.appLockEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lockTimeoutMinutes => $composableBuilder(
    column: $table.lockTimeoutMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get notificationDetail => $composableBuilder(
    column: $table.notificationDetail,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get dbSuspect =>
      $composableBuilder(column: $table.dbSuspect, builder: (column) => column);

  GeneratedColumn<int> get lastDataCheckAt => $composableBuilder(
    column: $table.lastDataCheckAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastDataCheckIssues => $composableBuilder(
    column: $table.lastDataCheckIssues,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get backupEncryptionEnabled => $composableBuilder(
    column: $table.backupEncryptionEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get backupModeChosen => $composableBuilder(
    column: $table.backupModeChosen,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get lockPromptDismissed => $composableBuilder(
    column: $table.lockPromptDismissed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get auditRetentionMonths => $composableBuilder(
    column: $table.auditRetentionMonths,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastAuditPurgeMonth => $composableBuilder(
    column: $table.lastAuditPurgeMonth,
    builder: (column) => column,
  );
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SettingsTable,
          Setting,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
          Setting,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$AppDatabase db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> phone = const Value.absent(),
                Value<String> address = const Value.absent(),
                Value<int> defaultInterestRate = const Value.absent(),
                Value<String> defaultItemCategory = const Value.absent(),
                Value<int?> lastBackupAt = const Value.absent(),
                Value<int> dataRevision = const Value.absent(),
                Value<int> backedUpRevision = const Value.absent(),
                Value<String?> lastBackupError = const Value.absent(),
                Value<bool> autoBackupEnabled = const Value.absent(),
                Value<String?> restoreToken = const Value.absent(),
                Value<String?> lastDataBackupFile = const Value.absent(),
                Value<String> deviceTag = const Value.absent(),
                Value<String?> backupFolder = const Value.absent(),
                Value<bool> appLockEnabled = const Value.absent(),
                Value<int> lockTimeoutMinutes = const Value.absent(),
                Value<bool> notificationDetail = const Value.absent(),
                Value<bool> dbSuspect = const Value.absent(),
                Value<int?> lastDataCheckAt = const Value.absent(),
                Value<int?> lastDataCheckIssues = const Value.absent(),
                Value<bool> backupEncryptionEnabled = const Value.absent(),
                Value<bool> backupModeChosen = const Value.absent(),
                Value<bool> lockPromptDismissed = const Value.absent(),
                Value<int> auditRetentionMonths = const Value.absent(),
                Value<String?> lastAuditPurgeMonth = const Value.absent(),
              }) => SettingsCompanion(
                id: id,
                name: name,
                phone: phone,
                address: address,
                defaultInterestRate: defaultInterestRate,
                defaultItemCategory: defaultItemCategory,
                lastBackupAt: lastBackupAt,
                dataRevision: dataRevision,
                backedUpRevision: backedUpRevision,
                lastBackupError: lastBackupError,
                autoBackupEnabled: autoBackupEnabled,
                restoreToken: restoreToken,
                lastDataBackupFile: lastDataBackupFile,
                deviceTag: deviceTag,
                backupFolder: backupFolder,
                appLockEnabled: appLockEnabled,
                lockTimeoutMinutes: lockTimeoutMinutes,
                notificationDetail: notificationDetail,
                dbSuspect: dbSuspect,
                lastDataCheckAt: lastDataCheckAt,
                lastDataCheckIssues: lastDataCheckIssues,
                backupEncryptionEnabled: backupEncryptionEnabled,
                backupModeChosen: backupModeChosen,
                lockPromptDismissed: lockPromptDismissed,
                auditRetentionMonths: auditRetentionMonths,
                lastAuditPurgeMonth: lastAuditPurgeMonth,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> phone = const Value.absent(),
                Value<String> address = const Value.absent(),
                Value<int> defaultInterestRate = const Value.absent(),
                Value<String> defaultItemCategory = const Value.absent(),
                Value<int?> lastBackupAt = const Value.absent(),
                Value<int> dataRevision = const Value.absent(),
                Value<int> backedUpRevision = const Value.absent(),
                Value<String?> lastBackupError = const Value.absent(),
                Value<bool> autoBackupEnabled = const Value.absent(),
                Value<String?> restoreToken = const Value.absent(),
                Value<String?> lastDataBackupFile = const Value.absent(),
                Value<String> deviceTag = const Value.absent(),
                Value<String?> backupFolder = const Value.absent(),
                Value<bool> appLockEnabled = const Value.absent(),
                Value<int> lockTimeoutMinutes = const Value.absent(),
                Value<bool> notificationDetail = const Value.absent(),
                Value<bool> dbSuspect = const Value.absent(),
                Value<int?> lastDataCheckAt = const Value.absent(),
                Value<int?> lastDataCheckIssues = const Value.absent(),
                Value<bool> backupEncryptionEnabled = const Value.absent(),
                Value<bool> backupModeChosen = const Value.absent(),
                Value<bool> lockPromptDismissed = const Value.absent(),
                Value<int> auditRetentionMonths = const Value.absent(),
                Value<String?> lastAuditPurgeMonth = const Value.absent(),
              }) => SettingsCompanion.insert(
                id: id,
                name: name,
                phone: phone,
                address: address,
                defaultInterestRate: defaultInterestRate,
                defaultItemCategory: defaultItemCategory,
                lastBackupAt: lastBackupAt,
                dataRevision: dataRevision,
                backedUpRevision: backedUpRevision,
                lastBackupError: lastBackupError,
                autoBackupEnabled: autoBackupEnabled,
                restoreToken: restoreToken,
                lastDataBackupFile: lastDataBackupFile,
                deviceTag: deviceTag,
                backupFolder: backupFolder,
                appLockEnabled: appLockEnabled,
                lockTimeoutMinutes: lockTimeoutMinutes,
                notificationDetail: notificationDetail,
                dbSuspect: dbSuspect,
                lastDataCheckAt: lastDataCheckAt,
                lastDataCheckIssues: lastDataCheckIssues,
                backupEncryptionEnabled: backupEncryptionEnabled,
                backupModeChosen: backupModeChosen,
                lockPromptDismissed: lockPromptDismissed,
                auditRetentionMonths: auditRetentionMonths,
                lastAuditPurgeMonth: lastAuditPurgeMonth,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, Setting>(table),
                  BaseReferences<_$AppDatabase, $SettingsTable, Setting>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SettingsTable,
      Setting,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (Setting, BaseReferences<_$AppDatabase, $SettingsTable, Setting>),
      Setting,
      PrefetchHooks Function()
    >;
typedef $$ItemRatesTableCreateCompanionBuilder =
    ItemRatesCompanion Function({
      required String id,
      required String itemCategory,
      required Money ratePerUnit,
      required DateOnly effectiveDate,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$ItemRatesTableUpdateCompanionBuilder =
    ItemRatesCompanion Function({
      Value<String> id,
      Value<String> itemCategory,
      Value<Money> ratePerUnit,
      Value<DateOnly> effectiveDate,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ItemRatesTableFilterComposer
    extends Composer<_$AppDatabase, $ItemRatesTable> {
  $$ItemRatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemCategory => $composableBuilder(
    column: $table.itemCategory,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Money, Money, int> get ratePerUnit =>
      $composableBuilder(
        column: $table.ratePerUnit,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateOnly, DateOnly, String>
  get effectiveDate => $composableBuilder(
    column: $table.effectiveDate,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ItemRatesTableOrderingComposer
    extends Composer<_$AppDatabase, $ItemRatesTable> {
  $$ItemRatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemCategory => $composableBuilder(
    column: $table.itemCategory,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ratePerUnit => $composableBuilder(
    column: $table.ratePerUnit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get effectiveDate => $composableBuilder(
    column: $table.effectiveDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ItemRatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ItemRatesTable> {
  $$ItemRatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get itemCategory => $composableBuilder(
    column: $table.itemCategory,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<Money, int> get ratePerUnit =>
      $composableBuilder(
        column: $table.ratePerUnit,
        builder: (column) => column,
      );

  GeneratedColumnWithTypeConverter<DateOnly, String> get effectiveDate =>
      $composableBuilder(
        column: $table.effectiveDate,
        builder: (column) => column,
      );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ItemRatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ItemRatesTable,
          ItemRate,
          $$ItemRatesTableFilterComposer,
          $$ItemRatesTableOrderingComposer,
          $$ItemRatesTableAnnotationComposer,
          $$ItemRatesTableCreateCompanionBuilder,
          $$ItemRatesTableUpdateCompanionBuilder,
          (ItemRate, BaseReferences<_$AppDatabase, $ItemRatesTable, ItemRate>),
          ItemRate,
          PrefetchHooks Function()
        > {
  $$ItemRatesTableTableManager(_$AppDatabase db, $ItemRatesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ItemRatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ItemRatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ItemRatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> itemCategory = const Value.absent(),
                Value<Money> ratePerUnit = const Value.absent(),
                Value<DateOnly> effectiveDate = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ItemRatesCompanion(
                id: id,
                itemCategory: itemCategory,
                ratePerUnit: ratePerUnit,
                effectiveDate: effectiveDate,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String itemCategory,
                required Money ratePerUnit,
                required DateOnly effectiveDate,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ItemRatesCompanion.insert(
                id: id,
                itemCategory: itemCategory,
                ratePerUnit: ratePerUnit,
                effectiveDate: effectiveDate,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ItemRatesTable, ItemRate>(table),
                  BaseReferences<_$AppDatabase, $ItemRatesTable, ItemRate>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ItemRatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ItemRatesTable,
      ItemRate,
      $$ItemRatesTableFilterComposer,
      $$ItemRatesTableOrderingComposer,
      $$ItemRatesTableAnnotationComposer,
      $$ItemRatesTableCreateCompanionBuilder,
      $$ItemRatesTableUpdateCompanionBuilder,
      (ItemRate, BaseReferences<_$AppDatabase, $ItemRatesTable, ItemRate>),
      ItemRate,
      PrefetchHooks Function()
    >;
typedef $$RetiredIdsTableCreateCompanionBuilder =
    RetiredIdsCompanion Function({
      required IdKind kind,
      required String displayId,
      required int retiredAt,
      Value<int> rowid,
    });
typedef $$RetiredIdsTableUpdateCompanionBuilder =
    RetiredIdsCompanion Function({
      Value<IdKind> kind,
      Value<String> displayId,
      Value<int> retiredAt,
      Value<int> rowid,
    });

class $$RetiredIdsTableFilterComposer
    extends Composer<_$AppDatabase, $RetiredIdsTable> {
  $$RetiredIdsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<IdKind, IdKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get displayId => $composableBuilder(
    column: $table.displayId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retiredAt => $composableBuilder(
    column: $table.retiredAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RetiredIdsTableOrderingComposer
    extends Composer<_$AppDatabase, $RetiredIdsTable> {
  $$RetiredIdsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayId => $composableBuilder(
    column: $table.displayId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retiredAt => $composableBuilder(
    column: $table.retiredAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RetiredIdsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RetiredIdsTable> {
  $$RetiredIdsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<IdKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get displayId =>
      $composableBuilder(column: $table.displayId, builder: (column) => column);

  GeneratedColumn<int> get retiredAt =>
      $composableBuilder(column: $table.retiredAt, builder: (column) => column);
}

class $$RetiredIdsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RetiredIdsTable,
          RetiredId,
          $$RetiredIdsTableFilterComposer,
          $$RetiredIdsTableOrderingComposer,
          $$RetiredIdsTableAnnotationComposer,
          $$RetiredIdsTableCreateCompanionBuilder,
          $$RetiredIdsTableUpdateCompanionBuilder,
          (
            RetiredId,
            BaseReferences<_$AppDatabase, $RetiredIdsTable, RetiredId>,
          ),
          RetiredId,
          PrefetchHooks Function()
        > {
  $$RetiredIdsTableTableManager(_$AppDatabase db, $RetiredIdsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RetiredIdsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RetiredIdsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RetiredIdsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<IdKind> kind = const Value.absent(),
                Value<String> displayId = const Value.absent(),
                Value<int> retiredAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RetiredIdsCompanion(
                kind: kind,
                displayId: displayId,
                retiredAt: retiredAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required IdKind kind,
                required String displayId,
                required int retiredAt,
                Value<int> rowid = const Value.absent(),
              }) => RetiredIdsCompanion.insert(
                kind: kind,
                displayId: displayId,
                retiredAt: retiredAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RetiredIdsTable, RetiredId>(table),
                  BaseReferences<_$AppDatabase, $RetiredIdsTable, RetiredId>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RetiredIdsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RetiredIdsTable,
      RetiredId,
      $$RetiredIdsTableFilterComposer,
      $$RetiredIdsTableOrderingComposer,
      $$RetiredIdsTableAnnotationComposer,
      $$RetiredIdsTableCreateCompanionBuilder,
      $$RetiredIdsTableUpdateCompanionBuilder,
      (RetiredId, BaseReferences<_$AppDatabase, $RetiredIdsTable, RetiredId>),
      RetiredId,
      PrefetchHooks Function()
    >;
typedef $$RecordAuditTableCreateCompanionBuilder =
    RecordAuditCompanion Function({
      required String id,
      required AuditEntityKind entityKind,
      required String entityId,
      required String recordDisplayId,
      required AuditAction action,
      required int changedAt,
      Value<String?> oldValue,
      Value<String?> newValue,
      Value<String?> prevHash,
      Value<String> hash,
      Value<int> rowid,
    });
typedef $$RecordAuditTableUpdateCompanionBuilder =
    RecordAuditCompanion Function({
      Value<String> id,
      Value<AuditEntityKind> entityKind,
      Value<String> entityId,
      Value<String> recordDisplayId,
      Value<AuditAction> action,
      Value<int> changedAt,
      Value<String?> oldValue,
      Value<String?> newValue,
      Value<String?> prevHash,
      Value<String> hash,
      Value<int> rowid,
    });

class $$RecordAuditTableFilterComposer
    extends Composer<_$AppDatabase, $RecordAuditTable> {
  $$RecordAuditTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<AuditEntityKind, AuditEntityKind, String>
  get entityKind => $composableBuilder(
    column: $table.entityKind,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recordDisplayId => $composableBuilder(
    column: $table.recordDisplayId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<AuditAction, AuditAction, String> get action =>
      $composableBuilder(
        column: $table.action,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get oldValue => $composableBuilder(
    column: $table.oldValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get newValue => $composableBuilder(
    column: $table.newValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get prevHash => $composableBuilder(
    column: $table.prevHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hash => $composableBuilder(
    column: $table.hash,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecordAuditTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordAuditTable> {
  $$RecordAuditTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityKind => $composableBuilder(
    column: $table.entityKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recordDisplayId => $composableBuilder(
    column: $table.recordDisplayId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get oldValue => $composableBuilder(
    column: $table.oldValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get newValue => $composableBuilder(
    column: $table.newValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get prevHash => $composableBuilder(
    column: $table.prevHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hash => $composableBuilder(
    column: $table.hash,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecordAuditTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordAuditTable> {
  $$RecordAuditTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<AuditEntityKind, String> get entityKind =>
      $composableBuilder(
        column: $table.entityKind,
        builder: (column) => column,
      );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get recordDisplayId => $composableBuilder(
    column: $table.recordDisplayId,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<AuditAction, String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<int> get changedAt =>
      $composableBuilder(column: $table.changedAt, builder: (column) => column);

  GeneratedColumn<String> get oldValue =>
      $composableBuilder(column: $table.oldValue, builder: (column) => column);

  GeneratedColumn<String> get newValue =>
      $composableBuilder(column: $table.newValue, builder: (column) => column);

  GeneratedColumn<String> get prevHash =>
      $composableBuilder(column: $table.prevHash, builder: (column) => column);

  GeneratedColumn<String> get hash =>
      $composableBuilder(column: $table.hash, builder: (column) => column);
}

class $$RecordAuditTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordAuditTable,
          RecordAuditData,
          $$RecordAuditTableFilterComposer,
          $$RecordAuditTableOrderingComposer,
          $$RecordAuditTableAnnotationComposer,
          $$RecordAuditTableCreateCompanionBuilder,
          $$RecordAuditTableUpdateCompanionBuilder,
          (
            RecordAuditData,
            BaseReferences<_$AppDatabase, $RecordAuditTable, RecordAuditData>,
          ),
          RecordAuditData,
          PrefetchHooks Function()
        > {
  $$RecordAuditTableTableManager(_$AppDatabase db, $RecordAuditTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordAuditTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordAuditTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordAuditTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<AuditEntityKind> entityKind = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> recordDisplayId = const Value.absent(),
                Value<AuditAction> action = const Value.absent(),
                Value<int> changedAt = const Value.absent(),
                Value<String?> oldValue = const Value.absent(),
                Value<String?> newValue = const Value.absent(),
                Value<String?> prevHash = const Value.absent(),
                Value<String> hash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordAuditCompanion(
                id: id,
                entityKind: entityKind,
                entityId: entityId,
                recordDisplayId: recordDisplayId,
                action: action,
                changedAt: changedAt,
                oldValue: oldValue,
                newValue: newValue,
                prevHash: prevHash,
                hash: hash,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required AuditEntityKind entityKind,
                required String entityId,
                required String recordDisplayId,
                required AuditAction action,
                required int changedAt,
                Value<String?> oldValue = const Value.absent(),
                Value<String?> newValue = const Value.absent(),
                Value<String?> prevHash = const Value.absent(),
                Value<String> hash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordAuditCompanion.insert(
                id: id,
                entityKind: entityKind,
                entityId: entityId,
                recordDisplayId: recordDisplayId,
                action: action,
                changedAt: changedAt,
                oldValue: oldValue,
                newValue: newValue,
                prevHash: prevHash,
                hash: hash,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordAuditTable, RecordAuditData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RecordAuditTable,
                    RecordAuditData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecordAuditTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordAuditTable,
      RecordAuditData,
      $$RecordAuditTableFilterComposer,
      $$RecordAuditTableOrderingComposer,
      $$RecordAuditTableAnnotationComposer,
      $$RecordAuditTableCreateCompanionBuilder,
      $$RecordAuditTableUpdateCompanionBuilder,
      (
        RecordAuditData,
        BaseReferences<_$AppDatabase, $RecordAuditTable, RecordAuditData>,
      ),
      RecordAuditData,
      PrefetchHooks Function()
    >;
typedef $$PhotoBackupStateTableCreateCompanionBuilder =
    PhotoBackupStateCompanion Function({
      required String file,
      required int copiedAt,
      Value<int> rowid,
    });
typedef $$PhotoBackupStateTableUpdateCompanionBuilder =
    PhotoBackupStateCompanion Function({
      Value<String> file,
      Value<int> copiedAt,
      Value<int> rowid,
    });

class $$PhotoBackupStateTableFilterComposer
    extends Composer<_$AppDatabase, $PhotoBackupStateTable> {
  $$PhotoBackupStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get file => $composableBuilder(
    column: $table.file,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get copiedAt => $composableBuilder(
    column: $table.copiedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PhotoBackupStateTableOrderingComposer
    extends Composer<_$AppDatabase, $PhotoBackupStateTable> {
  $$PhotoBackupStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get file => $composableBuilder(
    column: $table.file,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get copiedAt => $composableBuilder(
    column: $table.copiedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PhotoBackupStateTableAnnotationComposer
    extends Composer<_$AppDatabase, $PhotoBackupStateTable> {
  $$PhotoBackupStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get file =>
      $composableBuilder(column: $table.file, builder: (column) => column);

  GeneratedColumn<int> get copiedAt =>
      $composableBuilder(column: $table.copiedAt, builder: (column) => column);
}

class $$PhotoBackupStateTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PhotoBackupStateTable,
          PhotoBackupStateData,
          $$PhotoBackupStateTableFilterComposer,
          $$PhotoBackupStateTableOrderingComposer,
          $$PhotoBackupStateTableAnnotationComposer,
          $$PhotoBackupStateTableCreateCompanionBuilder,
          $$PhotoBackupStateTableUpdateCompanionBuilder,
          (
            PhotoBackupStateData,
            BaseReferences<
              _$AppDatabase,
              $PhotoBackupStateTable,
              PhotoBackupStateData
            >,
          ),
          PhotoBackupStateData,
          PrefetchHooks Function()
        > {
  $$PhotoBackupStateTableTableManager(
    _$AppDatabase db,
    $PhotoBackupStateTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PhotoBackupStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PhotoBackupStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PhotoBackupStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> file = const Value.absent(),
                Value<int> copiedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PhotoBackupStateCompanion(
                file: file,
                copiedAt: copiedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String file,
                required int copiedAt,
                Value<int> rowid = const Value.absent(),
              }) => PhotoBackupStateCompanion.insert(
                file: file,
                copiedAt: copiedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PhotoBackupStateTable, PhotoBackupStateData>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $PhotoBackupStateTable,
                    PhotoBackupStateData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PhotoBackupStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PhotoBackupStateTable,
      PhotoBackupStateData,
      $$PhotoBackupStateTableFilterComposer,
      $$PhotoBackupStateTableOrderingComposer,
      $$PhotoBackupStateTableAnnotationComposer,
      $$PhotoBackupStateTableCreateCompanionBuilder,
      $$PhotoBackupStateTableUpdateCompanionBuilder,
      (
        PhotoBackupStateData,
        BaseReferences<
          _$AppDatabase,
          $PhotoBackupStateTable,
          PhotoBackupStateData
        >,
      ),
      PhotoBackupStateData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$BorrowersTableTableManager get borrowers =>
      $$BorrowersTableTableManager(_db, _db.borrowers);
  $$LendersTableTableManager get lenders =>
      $$LendersTableTableManager(_db, _db.lenders);
  $$RecordsTableTableManager get records =>
      $$RecordsTableTableManager(_db, _db.records);
  $$LedgerItemsTableTableManager get ledgerItems =>
      $$LedgerItemsTableTableManager(_db, _db.ledgerItems);
  $$ItemImagesTableTableManager get itemImages =>
      $$ItemImagesTableTableManager(_db, _db.itemImages);
  $$PaymentsTableTableManager get payments =>
      $$PaymentsTableTableManager(_db, _db.payments);
  $$AdvancesTableTableManager get advances =>
      $$AdvancesTableTableManager(_db, _db.advances);
  $$SettingsTableTableManager get settings =>
      $$SettingsTableTableManager(_db, _db.settings);
  $$ItemRatesTableTableManager get itemRates =>
      $$ItemRatesTableTableManager(_db, _db.itemRates);
  $$RetiredIdsTableTableManager get retiredIds =>
      $$RetiredIdsTableTableManager(_db, _db.retiredIds);
  $$RecordAuditTableTableManager get recordAudit =>
      $$RecordAuditTableTableManager(_db, _db.recordAudit);
  $$PhotoBackupStateTableTableManager get photoBackupState =>
      $$PhotoBackupStateTableTableManager(_db, _db.photoBackupState);
}
