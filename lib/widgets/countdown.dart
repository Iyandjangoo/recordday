import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Hitung mundur 3-2-1 sebelum mulai merekam.
Future<void> runCountdown(BuildContext context, {int from = 3}) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Hitung mundur',
    barrierColor: Colors.black.withOpacity(0.55),
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
    ) {
      return CountdownDialog(from: from);
    },
  );
}

class CountdownDialog extends StatefulWidget {
  const CountdownDialog({super.key, this.from = 3});

  final int from;

  @override
  State<CountdownDialog> createState() => _CountdownDialogState();
}

class _CountdownDialogState extends State<CountdownDialog> {
  int _value = 3;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _value = widget.from;
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_value <= 1) {
        timer.cancel();
        Navigator.of(context).pop();
      } else {
        setState(() => _value -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (Widget child, Animation<double> animation) {
              return ScaleTransition(scale: animation, child: child);
            },
            child: Container(
              key: ValueKey<int>(_value),
              width: 132,
              height: 132,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: <BoxShadow>[
                  BoxShadow(color: AppColors.blue.withOpacity(0.35), blurRadius: 40),
                ],
              ),
              child: Center(
                child: Text(
                  '$_value',
                  style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: AppColors.blue),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Bersiap merekam...',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
