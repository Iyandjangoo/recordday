import 'package:flutter/material.dart';

/// Latar belakang lembut khas RecordDay: gradasi biru muda + blob.
class SoftBackground extends StatelessWidget {
  const SoftBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFE9F3FF), Color(0xFFF8FBFF), Color(0xFFEDF5FF)],
        ),
      ),
      child: Stack(
        children: <Widget>[
          const Positioned(top: -70, right: -50, child: _Blob(size: 190, color: Color(0x332196F3))),
          const Positioned(top: 180, left: -80, child: _Blob(size: 170, color: Color(0x1A1565C0))),
          const Positioned(bottom: 140, right: -60, child: _Blob(size: 150, color: Color(0x1F64B5F6))),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[color, color.withOpacity(0)],
        ),
      ),
    );
  }
}
