import 'package:flutter/services.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../engine/ledger_engine.dart';
import '../format/format.dart';
import 'app_ui.dart';

/// Formatter that allows numbers with at most 2 decimal places (§1.7).
///
/// Typing `154.327` leaves `154.32`.
class TwoDecimalTextInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;

    final regex = RegExp(r'^\d*(\.\d{0,2})?$');
    if (regex.hasMatch(text)) {
      return newValue;
    }
    return oldValue;
  }
}

/// §1.7 MoneyInputField: Form input for Money in core/ui.
///
/// Accepts digits and one decimal point, refuses a third decimal digit, yields `Money?`.
class MoneyInputField extends StatefulWidget {
  final Money? value;
  final String? rawValueText;
  final ValueChanged<Money?>? onChanged;
  final ValueChanged<String>? onRawChanged;
  final String? label;
  final String? hintText;
  final String? errorText;
  final bool enabled;
  final bool allowUnformattedDecimalValidation;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  const MoneyInputField({
    super.key,
    this.value,
    this.rawValueText,
    this.onChanged,
    this.onRawChanged,
    this.label,
    this.hintText,
    this.errorText,
    this.enabled = true,
    this.allowUnformattedDecimalValidation = false,
    this.focusNode,
    this.textInputAction,
    this.onSubmitted,
  });

  @override
  State<MoneyInputField> createState() => _MoneyInputFieldState();
}

class _MoneyInputFieldState extends State<MoneyInputField> {
  late final TextEditingController _controller;
  bool _syncingController = false;

  @override
  void initState() {
    super.initState();
    final initialText = widget.rawValueText ??
        (widget.value != null
            ? paiseToExportNum(widget.value!.paise).toString()
            : '');
    _controller = TextEditingController(text: initialText);
  }

  @override
  void didUpdateWidget(MoneyInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncingController = true;
    try {
      if (widget.rawValueText != null) {
        if (widget.rawValueText != oldWidget.rawValueText &&
            widget.rawValueText != _controller.text) {
          _controller.text = widget.rawValueText!;
        }
        return;
      }
      if (widget.value != oldWidget.value) {
        final currentMoney = parseMoney(_controller.text);
        if (currentMoney != widget.value) {
          final newText = widget.value != null
              ? paiseToExportNum(widget.value!.paise).toString()
              : '';
          _controller.text = newText;
        }
      }
    } finally {
      _syncingController = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleChange(String text) {
    if (_syncingController) return;
    widget.onRawChanged?.call(text);
    final parsed = parseMoney(text);
    widget.onChanged?.call(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppFormField(
      label: widget.label,
      errorText: widget.errorText,
      child: TextField(
        controller: _controller,
        focusNode: widget.focusNode,
        enabled: widget.enabled,
        hintText: widget.hintText,
        skipInputFeatureFocusTraversal: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: widget.textInputAction,
        onSubmitted: widget.onSubmitted,
        inputFormatters: widget.allowUnformattedDecimalValidation
            ? [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))]
            : [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                TwoDecimalTextInputFormatter(),
              ],
        features: [
          InputFeature.leading(
            skipFocusTraversal: true,
            Text(
              '₹',
              style: theme.typography.small.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          ),
        ],
        onChanged: _handleChange,
      ),
    );
  }
}
