import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../core/ui/app_text.dart';
import '../../../core/ui/app_ui.dart';

/// Confirmation dialog requiring an exact typed word (`DELETE` or `RESET`)
/// before executing destructive actions (§Step 10).
Future<bool> showTypedConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String requiredWord,
  required String confirmLabel,
  Key? confirmButtonKey,
  Key? inputFieldKey,
}) async {
  final result = await showAppDialog<bool>(
    context: context,
    builder: (dialogCtx) => _TypedConfirmDialog(
      title: title,
      message: message,
      requiredWord: requiredWord,
      confirmLabel: confirmLabel,
      confirmButtonKey: confirmButtonKey,
      inputFieldKey: inputFieldKey,
    ),
  );
  return result == true;
}

class _TypedConfirmDialog extends StatefulWidget {
  final String title;
  final String message;
  final String requiredWord;
  final String confirmLabel;
  final Key? confirmButtonKey;
  final Key? inputFieldKey;

  const _TypedConfirmDialog({
    required this.title,
    required this.message,
    required this.requiredWord,
    required this.confirmLabel,
    this.confirmButtonKey,
    this.inputFieldKey,
  });

  @override
  State<_TypedConfirmDialog> createState() => _TypedConfirmDialogState();
}

class _TypedConfirmDialogState extends State<_TypedConfirmDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = _controller.text.trim() == widget.requiredWord;
    return ShadDialog.alert(
      title: Text(widget.title),
      actions: [
        ShadButton.ghost(
          onPressed: () => closeAppModal<bool>(context, false),
          child: const Text(AppText.actionCancel),
        ),
        ShadButton.destructive(
          key: widget.confirmButtonKey ?? const Key('typed_confirm_button'),
          enabled: matches,
          onPressed: () => closeAppModal<bool>(context, true),
          child: Text(widget.confirmLabel),
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.message),
            const Gap(AppTokens.space16),
            AppFormField(
              label: 'Type ${widget.requiredWord} to confirm',
              child: ShadInput(
                key: widget.inputFieldKey ?? const Key('typed_confirm_input'),
                controller: _controller,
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
