import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import '../clock/clock.dart';
import '../domain/date_only.dart';
import '../format/format.dart';
import 'app_text.dart';
import 'app_ui.dart';

/// Formatter that auto-masks pure digits to DD/MM/YYYY or preserves user-entered separators.
class DateMaskTextInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    // If user is explicitly typing separators, allow standard date characters up to 10 chars
    if (text.contains('/') || text.contains('-')) {
      if (text.length > 10) {
        return oldValue;
      }
      return newValue;
    }

    // Pure digits: auto-insert '/' after 2nd and 4th digits
    String digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 8) {
      digits = digits.substring(0, 8);
    }

    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i == 2 || i == 4) {
        buffer.write('/');
      }
      buffer.write(digits[i]);
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Helper that expands and validates date input on blur (FIX-DATEINPUT-1).
///
/// Accepts:
/// - D/M/YY, D/M/YYYY, D-M-YY, D-M-YYYY
/// - Rejects mixed '/' and '-'
/// - Expands 2-digit years to 2000–2099
/// - Validates calendar date (e.g. day <= daysInMonth)
/// - Validates minDate and maxDate
DateOnly? parseAndValidateDateString(
  String raw, {
  DateOnly? minDate,
  DateOnly? maxDate,
  DateOnly? today,
  String? Function(DateOnly min)? beforeMinErrorBuilder,
  String? Function(DateOnly max)? afterMaxErrorBuilder,
  required void Function(String? error) onError,
}) {
  final s = raw.trim();
  if (s.isEmpty) {
    onError(null);
    return null;
  }

  // Reject mixed / and -
  if (s.contains('/') && s.contains('-')) {
    onError(AppText.errorInvalidDate);
    return null;
  }

  final separator = s.contains('/') ? '/' : (s.contains('-') ? '-' : null);
  if (separator == null) {
    onError(AppText.errorInvalidDate);
    return null;
  }

  final parts = s.split(separator);
  if (parts.length != 3) {
    onError(AppText.errorInvalidDate);
    return null;
  }

  final d = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  int? y = int.tryParse(parts[2]);

  if (d == null || m == null || y == null) {
    onError(AppText.errorInvalidDate);
    return null;
  }

  // 2-digit years become 2000–2099
  if (parts[2].length <= 2) {
    y = 2000 + y;
  }

  if (m < 1 || m > 12) {
    onError(AppText.errorInvalidDate);
    return null;
  }

  // Days in month validation
  final daysInTargetMonth = DateTime(y, m + 1, 0).day;
  if (d < 1 || d > daysInTargetMonth) {
    onError(AppText.errorInvalidDate);
    return null;
  }

  final parsed = DateOnly(y, m, d);

  if (today != null && parsed.isAfter(today)) {
    onError(AppText.errorFutureDate);
    return null;
  }

  if (maxDate != null && parsed.isAfter(maxDate)) {
    if (today != null && maxDate == today) {
      onError(AppText.errorFutureDate);
    } else {
      onError(
        afterMaxErrorBuilder != null
            ? afterMaxErrorBuilder(maxDate)
            : AppText.errorDateAfter(formatDate(maxDate)),
      );
    }
    return null;
  }

  if (minDate != null && parsed.isBefore(minDate)) {
    onError(
      beforeMinErrorBuilder != null
          ? beforeMinErrorBuilder(minDate)
          : AppText.errorDateBefore(formatDate(minDate)),
    );
    return null;
  }

  onError(null);
  return parsed;
}

/// §1.7 Date input field component (v1-37 FIX-DATEINPUT-1).
///
/// Features:
/// - Masked entry on mobile and desktop
/// - Unfocused display shows human-formatted date (e.g. "20 September 2026")
/// - Expands D/M/YY to full DateOnly on blur
/// - Calendar picker dialog integration
/// - Validation for minDate, maxDate, invalid dates
class DateInputField extends StatefulWidget {
  final DateOnly? value;
  final DateOnly? minDate;
  final DateOnly? maxDate;
  final DateOnly? todayForFutureCheck;
  final ValueChanged<DateOnly?>? onChanged;
  final ValueChanged<String?>? onValidationError;
  final String? Function(DateOnly min)? beforeMinErrorBuilder;
  final String? Function(DateOnly max)? afterMaxErrorBuilder;
  final String? label;
  final FocusNode? focusNode;
  final String? errorText;
  final String? helperText;
  final bool enabled;
  final bool enforceRangeErrors;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  const DateInputField({
    super.key,
    this.value,
    this.minDate,
    this.maxDate,
    this.todayForFutureCheck,
    this.onChanged,
    this.onValidationError,
    this.beforeMinErrorBuilder,
    this.afterMaxErrorBuilder,
    this.label,
    this.focusNode,
    this.errorText,
    this.helperText,
    this.enabled = true,
    this.enforceRangeErrors = true,
    this.textInputAction,
    this.onSubmitted,
  });

  @override
  State<DateInputField> createState() => DateInputFieldState();
}

class DateInputFieldState extends State<DateInputField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _internalFocusNode = false;
  String? _internalError;
  bool _isFocused = false;
  DateOnly? _currentDate;
  bool _syncingController = false;

  @override
  void initState() {
    super.initState();
    _currentDate = widget.value;
    if (widget.focusNode != null) {
      _focusNode = widget.focusNode!;
    } else {
      _focusNode = FocusNode();
      _internalFocusNode = true;
    }
    _focusNode.addListener(_handleFocusChange);
    _controller = TextEditingController(text: _formatDisplayDate(widget.value, focused: false));
  }

  @override
  void didUpdateWidget(DateInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _currentDate = widget.value;
      if (!_isFocused) {
        _syncingController = true;
        try {
          _controller.text = _formatDisplayDate(widget.value, focused: false);
        } finally {
          _syncingController = false;
        }
        _internalError = null;
      }
    }
    if (!widget.enabled && oldWidget.enabled) {
      _internalError = null;
    }
    if (widget.minDate != oldWidget.minDate ||
        widget.maxDate != oldWidget.maxDate ||
        widget.todayForFutureCheck != oldWidget.todayForFutureCheck) {
      if (!_isFocused && _controller.text.trim().isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_isFocused && _controller.text.trim().isNotEmpty) {
            _runValidation(formatIfValid: true, notifyValueOnValid: false);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    if (_internalFocusNode) {
      _focusNode.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  String _formatDisplayDate(DateOnly? date, {required bool focused}) {
    if (date == null) return '';
    if (focused) {
      final dd = date.day.toString().padLeft(2, '0');
      final mm = date.month.toString().padLeft(2, '0');
      final yyyy = date.year.toString().padLeft(4, '0');
      return '$dd/$mm/$yyyy';
    } else {
      return formatDate(date);
    }
  }

  DateOnly? _effectiveToday() {
    if (widget.todayForFutureCheck != null) return widget.todayForFutureCheck;
    if (widget.afterMaxErrorBuilder == null) return widget.maxDate;
    return null;
  }

  bool validateNow() {
    if (!widget.enabled) {
      _internalError = null;
      return true;
    }
    return _runValidation(formatIfValid: !_isFocused, notifyValueOnValid: true);
  }

  bool _runValidation({
    required bool formatIfValid,
    required bool notifyValueOnValid,
  }) {
    final displayed = _controller.text;
    // When unfocused and showing the already-formatted date label ("20 September 2026"),
    // validate the underlying date string instead of rejecting missing "/" separators.
    final rawForParse = (!_isFocused &&
            _currentDate != null &&
            displayed == _formatDisplayDate(_currentDate, focused: false))
        ? _formatDisplayDate(_currentDate, focused: true)
        : displayed;

    String? latestError;
    final parsed = parseAndValidateDateString(
      rawForParse,
      minDate: widget.enforceRangeErrors ? widget.minDate : null,
      maxDate: widget.enforceRangeErrors ? widget.maxDate : null,
      today: widget.enforceRangeErrors ? _effectiveToday() : null,
      beforeMinErrorBuilder:
          widget.enforceRangeErrors ? widget.beforeMinErrorBuilder : null,
      afterMaxErrorBuilder:
          widget.enforceRangeErrors ? widget.afterMaxErrorBuilder : null,
      onError: (err) {
        latestError = err;
        if (mounted) {
          setState(() {
            _internalError = err;
          });
        } else {
          _internalError = err;
        }
      },
    );

    widget.onValidationError?.call(latestError);

    if (parsed != null) {
      _currentDate = parsed;
      if (formatIfValid) {
        _controller.text = _formatDisplayDate(parsed, focused: false);
      }
      if (notifyValueOnValid) {
        widget.onChanged?.call(parsed);
      }
      return true;
    } else if (displayed.trim().isEmpty) {
      _currentDate = null;
      if (notifyValueOnValid) {
        widget.onChanged?.call(null);
      }
      return true;
    }
    return false;
  }

  void _handleFocusChange() {
    setState(() {
      _isFocused = _focusNode.hasFocus;
    });

    if (_isFocused) {
      // Switched to focused: format as DD/MM/YYYY and clear stale blur error
      if (_internalError != null) {
        setState(() {
          _internalError = null;
        });
      }
      widget.onValidationError?.call(null);
      final effectiveDate = _currentDate ?? widget.value;
      if (effectiveDate != null) {
        _controller.text = _formatDisplayDate(effectiveDate, focused: true);
        _controller.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _controller.text.length,
        );
      }
    } else {
      // Switched to unfocused (blur): parse, expand, validate, and format
      _runValidation(formatIfValid: true, notifyValueOnValid: true);
    }
  }

  Future<void> _openDatePicker() async {
    final now = Clock.now();
    final initial = widget.value?.toLocalMidnight() ?? now;
    final first = widget.minDate?.toLocalMidnight() ?? DateTime(1900);
    final last = widget.maxDate?.toLocalMidnight() ?? DateTime(2100);

    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial.isBefore(first) ? first : (initial.isAfter(last) ? last : initial),
      firstDate: first,
      lastDate: last,
    );

    if (picked != null) {
      final dateOnly = DateOnly.fromDateTime(picked);
      _currentDate = dateOnly;
      _controller.text = _formatDisplayDate(dateOnly, focused: false);
      setState(() {
        _internalError = null;
      });
      widget.onValidationError?.call(null);
      widget.onChanged?.call(dateOnly);
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayedError = widget.errorText ?? _internalError;

    return AppFormField(
      label: widget.label,
      helperText: widget.helperText,
      errorText: displayedError,
      child: ShadInput(
        controller: _controller,
        focusNode: _focusNode,
        enabled: widget.enabled,
        placeholder: const Text('DD/MM/YYYY'),
        keyboardType: TextInputType.datetime,
        textInputAction: widget.textInputAction,
        onSubmitted: widget.onSubmitted,
        onChanged: (_) {
          if (_syncingController) return;
          if (_internalError != null) {
            setState(() {
              _internalError = null;
            });
          }
          widget.onValidationError?.call(null);
        },
        inputFormatters: _isFocused
            ? [
                FilteringTextInputFormatter.allow(RegExp(r'[\d/\-]')),
                DateMaskTextInputFormatter(),
              ]
            : null,
        trailing: ExcludeFocus(
          child: ShadIconButton.ghost(
            width: 32,
            height: 32,
            padding: EdgeInsets.zero,
            icon: const Icon(AppIcons.calendar, size: AppTokens.iconSizeSmall),
            onPressed: widget.enabled ? _openDatePicker : null,
          ),
        ),
      ),
    );
  }
}
