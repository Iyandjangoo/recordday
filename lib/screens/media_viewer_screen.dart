import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/formatters.dart';
import '../models/media_item.dart';
import '../services/media_library.dart';
import '../theme.dart';
import '../widgets/video_preview.dart';
import 'editor_screen.dart';

class MediaViewerScreen extends StatelessWidget {
  const MediaViewerScreen({super.key, required this.item});

  final MediaItem item;

  Future<void> _share(BuildContext context) async {
    try {
      await Share.shareXFiles(<XFile>[XFile(item.path)], text: 'Hasil rekaman RecordDay');
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak bisa membagikan file ini')),
        );
      }
    }
  }

  Future<void> _delete(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('Hapus file?', style: TextStyle(fontWeight: FontWeight.w800)),
          content: Text('${item.fileName} akan dihapus dari galeri RecordDay.'),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.recRed),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    await MediaLibrary.instance.delete(item);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
        ),
        title: Text(
          item.typeLabel,
          style: const TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w800, color: Colors.white70),
        ),
        centerTitle: true,
        actions: <Widget>[
          IconButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (BuildContext _) => EditorScreen(item: item)),
              );
            },
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Edit',
          ),
          IconButton(
            onPressed: () => _share(context),
            icon: const Icon(Icons.share_rounded),
            tooltip: 'Bagikan',
          ),
          IconButton(
            onPressed: () => _delete(context),
            icon: const Icon(Icons.delete_outline_rounded),
            tooltip: 'Hapus',
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: Center(
                child: item.isVideo
                    ? VideoPreview(path: item.path, autoPlay: true)
                    : InteractiveViewer(
                        minScale: 1,
                        maxScale: 4,
                        child: Image.file(File(item.path), fit: BoxFit.contain),
                      ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 15, 20, 20),
              decoration: const BoxDecoration(
                color: Color(0xFF101820),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: <Widget>[
                      _meta(item.typeLabel),
                      if (item.isVideo) _meta(formatDuration(item.duration)),
                      _meta(formatBytes(item.sizeBytes)),
                      _meta('${formatDateShort(item.modified)} • ${formatTime(item.modified)}'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _share(context),
                          icon: const Icon(Icons.share_rounded, size: 18),
                          label: const Text('Bagikan'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24),
                          ),
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (BuildContext _) => EditorScreen(item: item),
                              ),
                            );
                          },
                          icon: const Icon(Icons.content_cut_rounded, size: 18),
                          label: const Text('Edit'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _meta(String text) {
    return Text(
      text,
      style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w600),
    );
  }
}
