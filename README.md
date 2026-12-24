# money_lending

Offline jewellery-collateral moneylending ledger targeting **Android** and **Windows** (`com.moneylending`).

---

## Core Features

- **Borrower Lending & Lender Borrowing:** Track money lent against jewellery collateral (`Gold`, `Silver`, and custom categories) and money borrowed from individual or institution lenders, including linked deals and pledged-item custody checks.
- **Additional Advances & Half-Month Accrual Engine:** Integer-paise calculations (`Money` extension type, zero floating-point math in domain/data/engine) in `lib/core/engine/ledger_engine.dart`, layered opening + advance math, exact payment/refund allocation, and display-only calendar `(months, days)` + charged half-month periods.
- **Live Collateral Valuation & Reports:** Default and custom per-gram market rates, keyset-paged Ledger (`50` rows/page), party summaries, Overview, Accrual Monthly/Profit, Overdue, Borrower, and Lender reports.
- **PDF Statements & Settlement Receipts:** Multi-page PDF exports (`pdf` package + `dart:ui` Devanagari rasterizer) with Noto Sans / Noto Sans Devanagari bundled fonts.
- **Encrypted & Simple Backups:** Streaming `.mlbak` (`MLB1` v1 chunked AES-256-GCM + gzip, recovery code, multi-key `keyinfo.mlkey`) and Simple JSON backup modes with `yyyy-MM` monthly photo shards and `PhotoBackupLedger`.
- **Security & Data Integrity:** SQLCipher encrypted SQLite database (`db.key` in secure storage), PBKDF2-HMAC-SHA256 PIN App Lock + biometrics / Windows Hello, SHA-256 hash-chained `record_audit` log with retention purging, release-always Android `FLAG_SECURE`, and `DataCheckService`.
- **Notifications & Responsive Shell:** Daily overdue notifications (Android `AndroidAlarmManager` / Windows startup & resume checks), compact `< 600 dp` bottom nav dock + bottom sheets, `>= 600 dp` centered dialogs, and `>= 840 dp` two-pane adaptive list-detail + sidebar rail.

---

## Toolchain & Lint Note

```text
Flutter 3.50.4 • channel stable • https://github.com/flutter/flutter.git
Framework • revision fd84ba6db8 (2026-12-18)
Engine • hash 6aa67838bbe1e919781ec2a6ce134be17d726f7e
Tools • Dart 3.14.4 • DevTools 2.61.0
```

- `pubspec.yaml` requires Dart SDK `^3.12.2`.
- `riverpod_lint` and `custom_lint` are omitted to avoid analyzer plugin conflicts with `freezed`, `drift_dev`, and `json_serializable`; static enforcement uses [`analysis_options.yaml`](analysis_options.yaml) (`very_good_analysis`) alongside the 14 architectural rules in [`test/architecture/master_architecture_test.dart`](test/architecture/master_architecture_test.dart).

---

## Project Structure

```text
lib/
├── app/         # Bootstrap, GoRouter routes/shell, platform wiring, entry callbacks
├── core/
│   ├── clock/         # Authoritative Clock & midnight/drift todayProvider
│   ├── data/          # Drift SQLCipher database, repositories, audit hash chain, backups
│   ├── domain/        # Immutable pure-Dart models, enums, Money, DateOnly, exceptions
│   ├── engine/        # Single pure-Dart calculation engine (ledger_engine.dart)
│   ├── format/        # Currency (Indian grouping), DateOnly, and unit formatters
│   ├── media/         # Header-only validation & sharded JPEG photo store/pipeline
│   ├── navigation/    # AppRoute definitions & adaptive openDetail / openPush helpers
│   ├── notifications/ # Daily overdue notification check runner
│   ├── pdf/           # PDF view models, Noto font loader, Devanagari rasterizer
│   ├── platform/      # Abstract platform service interfaces & Riverpod providers
│   ├── security/      # PBKDF2 PinHasher & AppLockController
│   └── ui/            # Shared AppTheme, AppTokens, AppText, AppIcons, adaptive UI widgets
├── features/    # dashboard, ledger, borrowers, lenders, record_entry, records, reports, settings
└── platform/    # Platform-specific implementations (android/, windows/, shared/)
```

### Enforced Architectural Rules

Verified automatically by [`test/architecture/master_architecture_test.dart`](test/architecture/master_architecture_test.dart):
1. `DateTime.now()` is restricted to `lib/core/clock/`.
2. All calculation logic lives solely in `lib/core/engine/ledger_engine.dart` (importing only `dart:core`, `dart:math`, and `core/domain`).
3. No `double` in `core/domain/`, `core/data/`, or `core/engine/` (outside explicit allow-listed conversions).
4. Pure UI boundaries: UI files never import repositories, `ledger_engine.dart`, or hardcode user-facing copy, layout breakpoints, or raw `TextField`/`TextFormField` widgets (`AppText`, `AppTokens`, `AppIcons`, and `AppTextField`/`AppFormScope` are enforced).
5. Strict platform isolation (`platform/windows/` never imports Android-only plugins; `lib/core/` and `lib/features/` never import `platform/android/` or `platform/windows/`).
6. Database SQLite encryption uses Dart Native Assets (`hooks.user_defines.sqlite3.source: sqlcipher` in [`pubspec.yaml`](pubspec.yaml)); `sqlite3_flutter_libs` and `sqlcipher_flutter_libs` are never added.

---

## Development & Build Commands

Run all commands from the project root:

### Setup & Code Generation
```powershell
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

### Analysis & Tests
```powershell
# Static analyzer (treat infos as non-fatal)
flutter analyze --no-fatal-infos lib test

# Architecture invariants (all 14 rules)
flutter test --no-pub test/architecture/master_architecture_test.dart

# Full test suite
flutter test --no-pub
```

### Android Builds
```powershell
# Fastest release APK for modern 64-bit Android phones (arm64-v8a)
flutter build apk --release --target-platform android-arm64

# Universal release APK (all ABIs)
flutter build apk --release

# Per-ABI split APKs
flutter build apk --release --split-per-abi

# Play Store App Bundle (AAB)
flutter build appbundle --release

# Debug APK (screenshots allowed; release enables FLAG_SECURE)
flutter build apk --debug
```
- **Release Signing:** Configured in [`android/app/build.gradle.kts`](android/app/build.gradle.kts) to read `android/key.properties` when present, falling back to debug signing when absent.
- **Run / Install on Device:**
  ```powershell
  flutter devices
  flutter run -d <device_id>
  adb install -r build\app\outputs\flutter-apk\app-release.apk
  ```

### Windows Build
```powershell
flutter build windows --release
```

---

## Platform Behavior Notes

- **Android:**
  - `FLAG_SECURE` is enabled in release builds inside [`MainActivity.kt`](android/app/src/main/kotlin/com/moneylending/MainActivity.kt).
  - Impeller is disabled (`io.flutter.embedding.android.EnableImpeller = false`) in [`AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml).
  - SAF backup folder picker validates `Documents` / `Documents/MoneyLending` access via [`MainActivity.kt`](android/app/src/main/kotlin/com/moneylending/MainActivity.kt).
- **Windows:**
  - Single-instance named mutex (`Local\com.moneylending.SingleInstanceMutex`) in [`windows/runner/main.cpp`](windows/runner/main.cpp) focuses the existing window instead of opening a second database writer.
  - Window minimum size (`800x480`) and close-time backup hook run in [`lib/platform/windows/`](lib/platform/windows).
