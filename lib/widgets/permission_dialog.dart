import 'package:flutter/material.dart';

import '../core/permissions.dart';
import '../theme.dart';

Future<bool?> showPermissionIntro(BuildContext context) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext ctx) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.sky,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.shield_moon_rounded, color: AppColors.blue),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text('Izinkan RecordDay', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            ),
          ],
        ),
        content: const Text(
          'Izinkan RecordDay mengakses Kamera, Mikrofon, Foto & Video, Rekam Layar?',
          style: TextStyle(height: 1.45),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        actions: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Nanti'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Izinkan'),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

Future<void> showPermissionDeniedDialog(BuildContext context) async {
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Izin Ditolak', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        content: const Text(
          'RecordDay butuh izin Kamera dan Mikrofon untuk merekam. Kamu bisa mengizinkannya lewat Pengaturan aplikasi.',
          style: TextStyle(height: 1.45),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Nanti')),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              AppPermissions.openSettings();
            },
            child: const Text('Buka Pengaturan'),
          ),
        ],
      );
    },
  );
}

/// Minta izin, tampilkan dialog penjelasan bila ditolak.
/// [needCamera] true untuk mode Foto/Video.
Future<bool> ensureAppPermissions(BuildContext context, {bool needCamera = true}) async {
  final AppPermissionStatus status = await AppPermissions.requestAll();
  final bool ok = needCamera ? status.canRecord : status.canScreenRecord;
  if (ok) return true;
  await showPermissionDeniedDialog(context);
  return false;
}
