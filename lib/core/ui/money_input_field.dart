import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/money.dart';
import '../format/format.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Formatter allowing numbers with at most 2 decimal places (Step 1 Gate).
/// Typing `154.327` leaves `154.32`.
class TwoDecimalTextInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    if (RegExp(r'^\d*(\.\d{0,2})?$').hasMatch(text)) {
      return newValue;
    }
    return oldValue;
  }
}

/// Form input for [Money] in `core/ui`, built on [AppTextField] (Step 1, D57, D82).
/// Accepts digits and one decimal point, refuses a 3rd decimal digit, yields `Money?`.
class MoneyInputField extends StatefulWidget {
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
    this.isLastField = false,
    @Deprecated('Use isLastField + AppFormScope (D82)') this.textInputAction,
    @Deprecated('Use AppFormScope (D82)') this.onSubmitted,
  });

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
  final bool isLastField;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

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
        (widget.value != null ? formatMoneyForInput(widget.value!) : '');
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
          _controller.text =
              widget.value != null ? formatMoneyForInput(widget.value!) : '';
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
    widget.onChanged?.call(parseMoney(text));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveLast = widget.isLastField ||
        widget.textInputAction == TextInputAction.done ||
        widget.textInputAction == TextInputAction.go ||
        widget.textInputAction == TextInputAction.send;

    Widget field = AppTextField(
      controller: _controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      hintText: widget.hintText,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      isLastField: effectiveLast,
      inputFormatters: widget.allowUnformattedDecimalValidation
          ? [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))]
          : [
              FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
              TwoDecimalTextInputFormatter(),
            ],
      leading: Text(
        AppText.currencySymbol,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      onChanged: _handleChange,
    );

    if (widget.onSubmitted != null) {
      field = AppFormScope(
        onSubmit: () => widget.onSubmitted!(_controller.text),
        enablePopScope: false,
        child: field,
      );
    }

    return AppFormField(
      label: widget.label,
      errorText: widget.errorText,
      child: field,
    );
  }
}
