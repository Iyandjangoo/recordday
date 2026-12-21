import 'package:flutter/material.dart';

import '../theme.dart';

/// Tombol rekam besar dengan cincin merah seperti desain referensi.
class BigRecordButton extends StatelessWidget {
  const BigRecordButton({super.key, required this.onTap, this.size = 138});

  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Mulai rekam',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: size + 58,
          height: size + 58,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                width: size + 58,
                height: size + 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0x1FFF0000), width: 10),
                ),
              ),
              Container(
                width: size + 26,
                height: size + 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: const <BoxShadow>[
                    BoxShadow(color: Color(0x55FF0000), blurRadius: 28, spreadRadius: 2),
                  ],
                ),
              ),
              Container(
                width: size,
                height: size,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[Color(0xFFFF5252), AppColors.recRed, Color(0xFFD50000)],
                  ),
                ),
                child: Center(
                  child: Container(
                    width: size * 0.44,
                    height: size * 0.44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: const Color(0x22FF0000), width: 3),
                    ),
                    child: Center(
                      child: Container(
                        width: size * 0.2,
                        height: size * 0.2,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.recRed,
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
    );
  }
}

/// Titik merah kecil untuk label "MULAI REKAM".
class RedDot extends StatelessWidget {
  const RedDot({super.key, this.size = 5});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.recRed),
    );
  }
}
