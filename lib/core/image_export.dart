import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

/// Render widget (RepaintBoundary) menjadi file PNG.
Future<String?> exportWidgetToPng(GlobalKey key, {double pixelRatio = 3}) async {
  final BuildContext? context = key.currentContext;
  if (context == null) return null;
  final RenderObject? object = context.findRenderObject();
  if (object is! RenderRepaintBoundary) return null;
  try {
    final ui.Image image = await object.toImage(pixelRatio: pixelRatio);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) return null;
    final Directory dir = await getTemporaryDirectory();
    final File file = File('${dir.path}/recordday_export_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(data.buffer.asUint8List());
    return file.path;
  } catch (_) {
    return null;
  }
}
