import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../models/media_item.dart';
import '../services/media_library.dart';
import '../theme.dart';
import '../widgets/media_thumb.dart';
import '../widgets/soft_background.dart';
import 'media_viewer_screen.dart';

enum GalleryFilter {
  all('Semua'),
  photo('Foto Aja'),
  video('Video Aja');

  const GalleryFilter(this.label);

  final String label;
}

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final MediaLibrary _library = MediaLibrary.instance;
  GalleryFilter _filter = GalleryFilter.all;

  @override
  void initState() {
    super.initState();
    _library.refresh();
  }

  List<MediaItem> get _filtered {
    if (_filter == GalleryFilter.photo) return _library.photos();
    if (_filter == GalleryFilter.video) return _library.videos();
    return _library.items;
  }

  @override
  Widget build(BuildContext context) {
    return SoftBackground(
      child: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: _library,
          builder: (BuildContext context, Widget? _) {
            final List<MediaItem> items = _filtered;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Row(
                    children: <Widget>[
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Galeri',
                              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.ink),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Foto & video hasil rekaman kamu',
                              style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _library.refresh(),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.line),
                          ),
                          child: const Icon(Icons.refresh_rounded, size: 20, color: AppColors.ink),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: <Widget>[
                      for (final GalleryFilter filter in GalleryFilter.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _FilterPill(
                            label: '${filter.label} • ${_count(filter)}',
                            active: _filter == filter,
                            onTap: () => setState(() => _filter = filter),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: _library.loading && items.isEmpty
                      ? const Center(child: CircularProgressIndicator(color: AppColors.blue))
                      : items.isEmpty
                          ? _buildEmpty()
                          : RefreshIndicator(
                              color: AppColors.blue,
                              onRefresh: _library.refresh,
                              child: GridView.builder(
                                padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 0.92,
                                ),
                                itemCount: items.length,
                                itemBuilder: (BuildContext context, int index) {
                                  return _GalleryTile(
                                    item: items[index],
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (BuildContext _) => MediaViewerScreen(item: items[index]),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  int _count(GalleryFilter filter) {
    if (filter == GalleryFilter.photo) return _library.photos().length;
    if (filter == GalleryFilter.video) return _library.videos().length;
    return _library.items.length;
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 110,
              height: 110,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
              child: const Icon(Icons.photo_library_rounded, size: 46, color: AppColors.blue),
            ),
            const SizedBox(height: 16),
            const Text(
              'Galeri masih kosong',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
            const SizedBox(height: 6),
            const Text(
              'Hasil foto, video, rekam layar & game\nakan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.inkSoft, height: 1.5),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 200,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.videocam_rounded),
                label: const Text('Mulai Rekam'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.blue : Colors.white,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: active ? AppColors.blue : AppColors.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : AppColors.inkSoft,
          ),
        ),
      ),
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({required this.item, required this.onTap});

  final MediaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const <BoxShadow>[
            BoxShadow(color: Color(0x142196F3), blurRadius: 16, offset: Offset(0, 6)),
          ],
        ),
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    MediaThumb(item: item),
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: (item.isVideo ? AppColors.blue : AppColors.mintInk).withOpacity(0.9),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          item.typeLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    if (item.isVideo)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.55),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            formatDuration(item.duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${formatDateShort(item.modified)} • ${formatTime(item.modified)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 9, color: AppColors.inkSoft),
                    ),
                  ),
                  Text(
                    formatBytes(item.sizeBytes),
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
