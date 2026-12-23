import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../clock/clock.dart';
import '../security/app_lock_controller.dart';
import '../security/pin_hasher.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Top-level security gate rendered above the navigator when App Lock is engaged
/// (Step 10, D21, D82, D91). Hides all underlying screens from view and interaction
/// until unlocked by PIN, Biometrics / Windows Hello, or Forgot-PIN Reset app.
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
        AppTokens.durationOneSecond,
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
    final curState = ref.read(appLockControllerProvider);
    if (curState.remainingLockoutSeconds(Clock.nowUtcEpoch()) > 0) return;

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
        setState(() => _errorText = res.errorMessage ?? AppText.errorIncorrectPin);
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
        setState(() => _errorText = AppText.errorBiometricFailed);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirmForgotPinReset(BuildContext dialogParentContext) async {
    if (_busy) return;
    final confirmed = await showTypedConfirmDialog(
      dialogParentContext,
      title: AppText.resetAppTitle,
      message: AppText.resetAppConfirmMessage,
      requiredWord: 'RESET',
      confirmLabel: AppText.resetAppTitle,
      inputFieldKey: const Key('lock_gate_reset_confirm_field'),
      confirmButtonKey: const Key('lock_gate_reset_confirm_button'),
      useRootNavigator: false,
    );

    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await ref.read(appLockControllerProvider.notifier).resetAppFromLockGate();
      _pinController.clear();
    } on Object catch (e) {
      if (mounted) {
        setState(() => _errorText = AppText.formatResetAppFailed(e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(
      appLockControllerProvider.select(
        (s) => (
          s.isLocked,
          s.lockoutUntilUtcMs,
          s.failedAttempts,
          s.biometricAvailable,
        ),
      ),
    );
    final lockState = ref.read(appLockControllerProvider);
    _syncCountdownTimer(lockState);

    final remainingSec =
        lockState.remainingLockoutSeconds(Clock.nowUtcEpoch());
    final isLockedOut = remainingSec > 0;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.appColors;
    const cardMaxWidth = LayoutBreakpoints.listPaneWidth + AppTokens.space24;
    const logoSize = AppTokens.space48 + AppTokens.space16;

    return Stack(
      children: [
        Visibility(
          visible: !lockState.isLocked,
          maintainState: true,
          child: widget.child,
        ),
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !lockState.isLocked,
            child: AnimatedSwitcher(
              duration: AppTokens.durationFast,
              switchInCurve: AppTokens.easeExpressive,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.98, end: 1.0).animate(animation),
                  child: child,
                ),
              ),
              child: !lockState.isLocked
                  ? const SizedBox.shrink(key: ValueKey('app_lock_unlocked'))
                  : HeroControllerScope.none(
                      key: const ValueKey('app_lock_locked'),
                      child: Navigator(
              onDidRemovePage: (_) {},
              pages: [
                MaterialPage<void>(
                  child: Scaffold(
                    key: const Key('app_lock_gate_screen'),
                    backgroundColor: colors.surface,
                    body: AppCanvasBackdrop(
                      child: SafeArea(
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(AppTokens.space24),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: cardMaxWidth,
                              ),
                              child: AppFormScope(
                                onSubmit: _submitPin,
                                enablePopScope: false,
                                child: AppGlassCard(
                                  padding: const EdgeInsets.all(
                                    AppTokens.space24,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const Center(
                                        child: AppBrandLogo(
                                          key: Key('app_lock_brand_logo'),
                                          size: logoSize,
                                        ),
                                      ),
                                      const Gap(AppTokens.space12),
                                      Text(
                                        AppText.appName,
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.headlineSmall,
                                      ),
                                      const Gap(AppTokens.space4),
                                      Text(
                                        AppText.lockGateSubtitle,
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                      const Gap(AppTokens.space24),
                                      AppFormField(
                                        label: AppText.lockGatePinLabel,
                                        errorText:
                                            !isLockedOut ? _errorText : null,
                                        child: AppTextField(
                                          key: const Key('lock_gate_pin_field'),
                                          controller: _pinController,
                                          enabled: !_busy && !isLockedOut,
                                          obscureText: _obscurePin,
                                          isLastField: true,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                            LengthLimitingTextInputFormatter(8),
                                          ],
                                          trailing: ExcludeFocus(
                                            child: AppIconButton.ghost(
                                              width: AppTokens.space32,
                                              height: AppTokens.space32,
                                              padding: EdgeInsets.zero,
                                              onPressed: () {
                                                setState(
                                                  () =>
                                                      _obscurePin = !_obscurePin,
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
                                            color: semantic.redContainer,
                                            borderRadius: BorderRadius.circular(
                                              AppTokens.radius8,
                                            ),
                                          ),
                                          child: Text(
                                            AppText.formatPinLockoutRetry(
                                              remainingSec,
                                            ),
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(color: semantic.red),
                                          ),
                                        ),
                                      ],
                                      const Gap(AppTokens.space16),
                                      AppButton(
                                        key: const Key(
                                          'lock_gate_unlock_button',
                                        ),
                                        enabled: !(_busy || isLockedOut),
                                        onPressed: _submitPin,
                                        child: const Text(AppText.actionUnlock),
                                      ),
                                      if (lockState.biometricAvailable) ...[
                                        const Gap(AppTokens.space8),
                                        AppButton.outline(
                                          key: const Key(
                                            'lock_gate_biometric_button',
                                          ),
                                          enabled: !_busy,
                                          onPressed: _unlockBiometric,
                                          leading: const Icon(
                                            AppIcons.fingerprint,
                                            size: AppTokens.iconSizeSmall,
                                          ),
                                          child: const Text(
                                            AppText.actionUnlockBiometric,
                                            softWrap: true,
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ],
                                      const Gap(AppTokens.space12),
                                      Builder(
                                        builder: (dialogParentContext) =>
                                            AppButton.ghost(
                                          key: const Key(
                                            'lock_gate_forgot_pin_reset',
                                          ),
                                          enabled: !_busy,
                                          onPressed: () =>
                                              _confirmForgotPinReset(
                                            dialogParentContext,
                                          ),
                                          child: const Text(
                                            AppText.actionForgotPinReset,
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
                  ),
                ),
              ],
            ),
          ),
          ),
        ),
        ),
      ],
    );
  }
}
