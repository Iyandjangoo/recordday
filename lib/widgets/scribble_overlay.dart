import 'package:flutter/material.dart';

import '../core/image_export.dart';
import '../services/media_library.dart';
import '../theme.dart';

/// Papan corat-coret. Karena rekaman layar menangkap seluruh layar,
/// goresan di sini ikut terekam. Bisa juga disimpan sebagai gambar.
class ScribbleOverlay extends StatefulWidget {
  const ScribbleOverlay({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  State<ScribbleOverlay> createState() => _ScribbleOverlayState();
}

class _Stroke {
  _Stroke({required this.color, required this.width});

  final Color color;
  final double width;
  final List<Offset?> points = <Offset?>[];
}

class _ScribbleOverlayState extends State<ScribbleOverlay> {
  final List<_Stroke> _strokes = <_Stroke>[];
  final GlobalKey _canvasKey = GlobalKey();
  Color _color = AppColors.recRed;
  double _width = 5;
  bool _saving = false;

  static const List<Color> _palette = <Color>[
    AppColors.recRed,
    AppColors.blue,
    Color(0xFFFFB300),
    Color(0xFF2ECC71),
    Color(0xFF8B6BFF),
    Color(0xFF000000),
  ];

  void _startStroke(Offset point) {
    setState(() {
      final _Stroke stroke = _Stroke(color: _color, width: _width);
      stroke.points.add(point);
      _strokes.add(stroke);
    });
  }

  void _extendStroke(Offset point) {
    if (_strokes.isEmpty) return;
    setState(() => _strokes.last.points.add(point));
  }

  void _endStroke() {
    if (_strokes.isEmpty) return;
    setState(() => _strokes.last.points.add(null));
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final String? path = await exportWidgetToPng(_canvasKey, pixelRatio: 2);
    if (path != null) {
      await MediaLibrary.instance.importFile(path, isVideo: false);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (path != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Corat-coret disimpan ke galeri')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Material(
        color: Colors.white,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.brush_rounded, color: AppColors.blue),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Corat-coret',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.ink),
                      ),
                    ),
                    IconButton(
                      onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.clear()),
                      icon: const Icon(Icons.delete_sweep_rounded),
                      tooltip: 'Bersihkan',
                    ),
                    IconButton(
                      onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast()),
                      icon: const Icon(Icons.undo_rounded),
                      tooltip: 'Undo',
                    ),
                    IconButton(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.download_rounded, color: AppColors.blue),
                      tooltip: 'Simpan',
                    ),
                    IconButton(
                      onPressed: widget.onClose,
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Tutup',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ClipRect(
                  child: GestureDetector(
                    onPanStart: (DragStartDetails details) => _startStroke(details.localPosition),
                    onPanUpdate: (DragUpdateDetails details) => _extendStroke(details.localPosition),
                    onPanEnd: (DragEndDetails details) => _endStroke(),
                    child: RepaintBoundary(
                      key: _canvasKey,
                      child: Container(
                        color: Colors.white,
                        child: CustomPaint(
                          painter: _ScribblePainter(_strokes),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
                child: Row(
                  children: <Widget>[
                    for (final Color color in _palette)
                      GestureDetector(
                        onTap: () => setState(() => _color = color),
                        child: Container(
                          margin: const EdgeInsets.only(right: 10),
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _color == color ? AppColors.ink : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    for (final double width in <double>[3, 5, 9])
                      GestureDetector(
                        onTap: () => setState(() => _width = width),
                        child: Container(
                          margin: const EdgeInsets.only(left: 8),
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: _width == width ? AppColors.sky : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.line),
                          ),
                          child: Center(
                            child: Container(
                              width: width + 4,
                              height: width + 4,
                              decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.ink),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScribblePainter extends CustomPainter {
  _ScribblePainter(this.strokes);

  final List<_Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final _Stroke stroke in strokes) {
      final Paint paint = Paint()
        ..color = stroke.color
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final Path path = Path();
      bool started = false;
      for (final Offset? point in stroke.points) {
        if (point == null) {
          started = false;
          continue;
        }
        if (!started) {
          path.moveTo(point.dx, point.dy);
          started = true;
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScribblePainter oldDelegate) => true;
}
