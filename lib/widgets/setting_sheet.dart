import 'package:flutter/material.dart';

import '../theme.dart';

class SheetOption<T> {
  const SheetOption({required this.value, required this.label, this.description});

  final T value;
  final String label;
  final String? description;
}

Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<SheetOption<T>> options,
  required T selected,
}) {
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 8),
              for (final SheetOption<T> option in options)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(option.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: option.description == null ? null : Text(option.description!),
                  trailing: option.value == selected
                      ? const Icon(Icons.check_circle_rounded, color: AppColors.blue)
                      : const Icon(Icons.circle_outlined, color: AppColors.line),
                  onTap: () => Navigator.of(ctx).pop(option.value),
                ),
            ],
          ),
        ),
      );
    },
  );
}

Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Ya, lanjutkan',
  String cancelLabel = 'Batal',
}) async {
  final bool? result = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(message, style: Theme.of(ctx).textTheme.bodyMedium),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(confirmLabel),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(cancelLabel),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}
