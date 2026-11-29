import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../clock/clock.dart';
import '../data/providers/repository_providers.dart';
import '../security/app_lock_controller.dart';
import '../security/pin_hasher.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Top-level security gate rendered above the navigator when App Lock is engaged
/// (§Step 10, D21). Hides all underlying screens from view and interaction until
/// unlocked by PIN, Biometrics / Windows Hello, or Forgot-PIN Reset app.
class AppLockGate extends ConsumerStatefulWidget {
  final Widget child;

  const AppLockGate({
    super.key,
    required this.child,
  });

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  final TextEditingController _pinController = TextEditingController();
  Timer? _countdownTimer;
  String? _errorText;
  bool _obscurePin = true;
  bool _busy = false;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pinController.dispose();
    super.dispose();
  }

  void _syncCountdownTimer(AppLockState lockState) {
    final remaining = lockState.remainingLockoutSeconds(Clock.nowUtcEpoch());
    if (lockState.isLocked && remaining > 0) {
      _countdownTimer ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) {
          if (!mounted) return;
          final cur = ref.read(appLockControllerProvider);
          if (cur.remainingLockoutSeconds(Clock.nowUtcEpoch()) <= 0) {
            _countdownTimer?.cancel();
            _countdownTimer = null;
          }
          setState(() {});
        },
      );
    } else {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    }
  }

  Future<void> _submitPin() async {
    if (_busy) return;
    final pin = _pinController.text.trim();
    if (!PinHasher.isValidPinFormat(pin)) {
      setState(() => _errorText = AppText.appLockPinLengthError);
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final res =
          await ref.read(appLockControllerProvider.notifier).verifyAndUnlock(pin);
      if (!mounted) return;
      if (res.success) {
        _pinController.clear();
        setState(() => _errorText = null);
      } else {
        setState(() => _errorText = res.errorMessage ?? 'Incorrect PIN.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _unlockBiometric() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final ok = await ref
          .read(appLockControllerProvider.notifier)
          .unlockWithBiometric();
      if (mounted && !ok) {
        setState(() => _errorText = 'Biometric unlock was cancelled or failed.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmForgotPinReset() async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (_) => const _ForgotPinResetDialog(),
    );

    if (confirmed == true && mounted) {
      await ref.read(settingsRepositoryProvider).resetApp();
      _pinController.clear();
      if (mounted) {
        setState(() => _errorText = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockState = ref.watch(appLockControllerProvider);
    _syncCountdownTimer(lockState);

    if (!lockState.isLocked) {
      return widget.child;
    }

    final remainingSec =
        lockState.remainingLockoutSeconds(Clock.nowUtcEpoch());
    final isLockedOut = remainingSec > 0;
    final theme = ShadTheme.of(context);

    return Stack(
      children: [
        Visibility(
          visible: false,
          maintainState: true,
          child: widget.child,
        ),
        Positioned.fill(
          child: HeroControllerScope.none(
            child: Navigator(
              onDidRemovePage: (_) {},
              pages: [
                MaterialPage<void>(
                  child: Scaffold(
                    key: const Key('app_lock_gate_screen'),
                    backgroundColor: theme.colorScheme.background,
                    body: SafeArea(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppTokens.space24),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 400),
                            child: ShadCard(
                              backgroundColor: theme.colorScheme.card,
                              padding: const EdgeInsets.all(AppTokens.space24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Center(
                                    child: AppIconBadge(
                                      icon: AppIcons.lock,
                                      size: 48,
                                    ),
                                  ),
                                  const Gap(AppTokens.space12),
                                  Text(
                                    AppText.appName,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.h3.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Gap(AppTokens.space4),
                                  Text(
                                    'Enter your PIN to unlock',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.muted,
                                  ),
                                  const Gap(AppTokens.space24),
                                  AppFormField(
                                    label: 'PIN (4–8 digits)',
                                    errorText: !isLockedOut ? _errorText : null,
                                    child: ShadInput(
                                      key: const Key('lock_gate_pin_field'),
                                      controller: _pinController,
                                      enabled: !_busy && !isLockedOut,
                                      obscureText: _obscurePin,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(8),
                                      ],
                                      trailing: ExcludeFocus(
                                        child: ShadIconButton.ghost(
                                          width: 32,
                                          height: 32,
                                          padding: EdgeInsets.zero,
                                          onPressed: () {
                                            setState(
                                              () => _obscurePin = !_obscurePin,
                                            );
                                          },
                                          icon: Icon(
                                            _obscurePin
                                                ? AppIcons.visibility
                                                : AppIcons.visibilityOff,
                                            size: AppTokens.iconSizeSmall,
                                          ),
                                        ),
                                      ),
                                      onSubmitted: (_) => _submitPin(),
                                    ),
                                  ),
                                  if (isLockedOut) ...[
                                    const Gap(AppTokens.space12),
                                    Container(
                                      key: const Key(
                                        'lock_gate_lockout_banner',
                                      ),
                                      padding: const EdgeInsets.all(
                                        AppTokens.space12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTokens.semanticRedContainer,
                                        borderRadius: BorderRadius.circular(
                                          AppTokens.radius8,
                                        ),
                                        border: Border.all(
                                          color: AppTokens.semanticRed,
                                        ),
                                      ),
                                      child: Text(
                                        'Too many wrong attempts. Try again in $remainingSec s.',
                                        style: theme.textTheme.small.copyWith(
                                          color: AppTokens.semanticRed,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const Gap(AppTokens.space16),
                                  ShadButton(
                                    key: const Key('lock_gate_unlock_button'),
                                    enabled: !(_busy || isLockedOut),
                                    onPressed: _submitPin,
                                    child: const Text('Unlock'),
                                  ),
                                  if (lockState.biometricAvailable) ...[
                                    const Gap(AppTokens.space8),
                                    ShadButton.outline(
                                      key: const Key(
                                        'lock_gate_biometric_button',
                                      ),
                                      enabled: !_busy,
                                      onPressed: _unlockBiometric,
                                      leading: const Icon(
                                        AppIcons.fingerprint,
                                        size: AppTokens.iconSizeSmall,
                                      ),
                                      child: const Flexible(
                                        child: Text(
                                          'Unlock with Biometrics / Hello',
                                          softWrap: true,
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const Gap(AppTokens.space12),
                                  ShadButton.ghost(
                                    key: const Key(
                                      'lock_gate_forgot_pin_reset',
                                    ),
                                    enabled: !_busy,
                                    onPressed: _confirmForgotPinReset,
                                    child: const Flexible(
                                      child: Text(
                                        'Forgot PIN? Reset app',
                                        softWrap: true,
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ForgotPinResetDialog extends StatefulWidget {
  const _ForgotPinResetDialog();

  @override
  State<_ForgotPinResetDialog> createState() => _ForgotPinResetDialogState();
}

class _ForgotPinResetDialogState extends State<_ForgotPinResetDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = _ctrl.text.trim() == 'RESET';
    return ShadDialog.alert(
      title: const Text(AppText.resetAppTitle),
      actions: [
        ShadButton.ghost(
          onPressed: () => closeAppModal<bool>(context, false),
          child: const Text(AppText.actionCancel),
        ),
        ShadButton.destructive(
          key: const Key('lock_gate_reset_confirm_button'),
          enabled: matches,
          onPressed: () => closeAppModal<bool>(context, true),
          child: const Text(AppText.resetAppTitle),
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(AppText.resetAppConfirmMessage),
            const Gap(AppTokens.space12),
            AppFormField(
              label: 'Type RESET to confirm',
              child: ShadInput(
                key: const Key('lock_gate_reset_confirm_field'),
                controller: _ctrl,
                autofocus: true,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
