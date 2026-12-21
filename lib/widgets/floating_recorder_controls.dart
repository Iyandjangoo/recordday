import 'package:flutter/material.dart';

import '../theme.dart';

/// Panel kontrol melayang saat merekam.
/// Bisa digeser, dan dikuncupkan menjadi bubble kecil (tap bubble untuk buka lagi).
/// Harus diletakkan di dalam Stack.
class FloatingRecorderControls extends StatefulWidget {
  const FloatingRecorderControls({
    super.key,
    required this.paused,
    required this.onPauseResume,
    required this.onStop,
    this.onScribble,
  });

  final bool paused;
  final VoidCallback onPauseResume;
  final VoidCallback onStop;
  final VoidCallback? onScribble;

  @override
  State<FloatingRecorderControls> createState() => _FloatingRecorderControlsState();
}

class _FloatingRecorderControlsState extends State<FloatingRecorderControls> {
  bool _expanded = true;
  Offset? _offset;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_offset == null) {
      final Size size = MediaQuery.of(context).size;
      _offset = Offset(size.width - 96, size.height * 0.42);
    }
  }

  void _drag(DragUpdateDetails details) {
    final Size size = MediaQuery.of(context).size;
    final Offset current = _offset ?? Offset.zero;
    setState(() {
      _offset = Offset(
        (current.dx + details.delta.dx).clamp(8.0, size.width - 96).toDouble(),
        (current.dy + details.delta.dy).clamp(80.0, size.height - 300).toDouble(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final Offset offset = _offset ?? Offset.zero;
    return Positioned(
      left: offset.dx,
      top: offset.dy,
      child: GestureDetector(
        onPanUpdate: _drag,
        child: _expanded ? _buildPanel() : _buildBubble(),
      ),
    );
  }

  Widget _buildBubble() {
    return GestureDetector(
      onTap: () => setState(() => _expanded = true),
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.line),
          boxShadow: const <BoxShadow>[
            BoxShadow(color: Color(0x331565C0), blurRadius: 18, offset: Offset(0, 6)),
          ],
        ),
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.recRed.withOpacity(0.12),
                ),
              ),
              Icon(
                widget.paused ? Icons.play_arrow_rounded : Icons.fiber_manual_record_rounded,
                color: AppColors.recRed,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPanel() {
    return Container(
      width: 78,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.line),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x331565C0), blurRadius: 22, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          GestureDetector(
            onTap: () => setState(() => _expanded = false),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Column(
                children: <Widget>[
                  Container(
                    width: 30,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Icon(Icons.keyboard_arrow_up_rounded, size: 14, color: AppColors.inkSoft),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          _PanelAction(
            icon: widget.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            label: widget.paused ? 'Lanjut' : 'Jeda',
            onTap: widget.onPauseResume,
          ),
          const SizedBox(height: 8),
          _PanelAction(
            icon: Icons.stop_rounded,
            label: 'Stop',
            color: AppColors.recRed,
            onTap: widget.onStop,
          ),
          if (widget.onScribble != null) ...<Widget>[
            const SizedBox(height: 8),
            _PanelAction(
              icon: Icons.brush_rounded,
              label: 'Corat',
              color: AppColors.blue,
              onTap: widget.onScribble!,
            ),
          ],
        ],
      ),
    );
  }
}

class _PanelAction extends StatelessWidget {
  const _PanelAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.ink,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: AppColors.inkSoft),
          ),
        ],
      ),
    );
  }
}
