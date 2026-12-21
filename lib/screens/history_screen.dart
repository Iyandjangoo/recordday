import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../models/media_item.dart';
import '../services/media_library.dart';
import '../theme.dart';
import '../widgets/soft_background.dart';
import 'media_viewer_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  @override
  void initState() {
    super.initState();
    MediaLibrary.instance.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return SoftBackground(
      child: SafeArea(
        bottom: false,
        child: AnimatedBuilder(
          animation: MediaLibrary.instance,
          builder: (BuildContext context, Widget? _) {
            final List<MediaItem> items = MediaLibrary.instance.items;
            final Map<String, List<MediaItem>> groups = <String, List<MediaItem>>{};
            for (final MediaItem item in items) {
              groups.putIfAbsent(formatDayLabel(item.modified), () => <MediaItem>[]).add(item);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 10, 20, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Riwayat',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.ink),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Semua rekaman & foto kamu',
                        style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Container(
                                width: 100,
                                height: 100,
                                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                                child: const Icon(Icons.history_rounded, size: 42, color: AppColors.blue),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Belum ada riwayat',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Rekaman pertama kamu akan muncul di sini.',
                                style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                              ),
                            ],
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
                          children: <Widget>[
                            for (final MapEntry<String, List<MediaItem>> group in groups.entries) ...<Widget>[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                                child: Text(
                                  group.key,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.inkSoft,
                                  ),
                                ),
                              ),
                              for (final MediaItem item in group.value) _HistoryTile(item: item),
                            ],
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final Color color = item.isVideo ? AppColors.blue : AppColors.mintInk;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (BuildContext _) => MediaViewerScreen(item: item)),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    item.isVideo ? Icons.videocam_rounded : Icons.photo_rounded,
                    color: color,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        <String>[
                          item.typeLabel,
                          if (item.isVideo) formatDuration(item.duration),
                          formatBytes(item.sizeBytes),
                          formatTime(item.modified),
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10, color: AppColors.inkSoft),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.inkSoft, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
