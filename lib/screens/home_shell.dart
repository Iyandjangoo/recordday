import 'package:flutter/material.dart';

import '../core/capture_mode.dart';
import '../core/settings.dart';
import '../services/media_library.dart';
import '../theme.dart';
import '../widgets/countdown.dart';
import '../widgets/permission_dialog.dart';
import 'camera_screen.dart';
import 'gallery_screen.dart';
import 'game_record_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'screen_record_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _selectTab(int index) {
    setState(() => _index = index);
    if (index == 1 || index == 2) {
      MediaLibrary.instance.refresh();
    }
  }

  Future<void> _openMode(BuildContext context, CaptureMode mode) async {
    AppSettings.instance.setLastMode(mode);
    final bool allowed = await ensureAppPermissions(context, needCamera: mode.isCamera);
    if (!allowed || !context.mounted) return;

    if (mode.isCamera) {
      await runCountdown(context);
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (BuildContext _) => CameraScreen(mode: mode)),
      );
    } else if (mode == CaptureMode.screen) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (BuildContext _) => const ScreenRecordScreen(autoStart: true)),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (BuildContext _) => const GameRecordScreen(autoStart: true)),
      );
    }
    MediaLibrary.instance.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = <Widget>[
      HomeScreen(
        onOpenMode: _openMode,
        onOpenGallery: () => _selectTab(1),
        onOpenSettings: () => _selectTab(3),
      ),
      const GalleryScreen(),
      const HistoryScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: RecordDayNavBar(index: _index, onTap: _selectTab),
    );
  }
}

class RecordDayNavBar extends StatelessWidget {
  const RecordDayNavBar({super.key, required this.index, required this.onTap});

  final int index;
  final ValueChanged<int> onTap;

  static const List<({String label, IconData icon})> _items = <({String label, IconData icon})>[
    (label: 'Beranda', icon: Icons.home_rounded),
    (label: 'Galeri', icon: Icons.photo_library_rounded),
    (label: 'Riwayat', icon: Icons.history_rounded),
    (label: 'Pengaturan', icon: Icons.settings_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const <BoxShadow>[
            BoxShadow(color: Color(0x1A1565C0), blurRadius: 24, offset: Offset(0, 8)),
          ],
        ),
        child: Row(
          children: <Widget>[
            for (int i = 0; i < _items.length; i++)
              Expanded(
                child: _NavItem(
                  label: _items[i].label,
                  icon: _items[i].icon,
                  active: index == i,
                  onTap: () => onTap(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = active ? AppColors.blue : AppColors.inkSoft;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              decoration: BoxDecoration(
                color: active ? AppColors.sky : Colors.transparent,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Icon(icon, size: 21, color: color),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
