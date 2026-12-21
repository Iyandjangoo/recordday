import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

/// Filter kamera RecordDay. Matriks warna 4x5 standar ColorFilter.
enum FilterPreset {
  normal('Normal', <double>[
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0,
  ]),
  cinematic('Cinematic', <double>[
    1.10, 0, 0, 0, 8,
    0, 1.02, 0, 0, 4,
    0, 0, 0.92, 0, 14,
    0, 0, 0, 1, 0,
  ]),
  beauty('Beauty', <double>[
    1.08, 0.04, 0.04, 0, 12,
    0.03, 1.05, 0.03, 0, 8,
    0.03, 0.03, 1.06, 0, 8,
    0, 0, 0, 1, 0,
  ]),
  mono('Hitam Putih', <double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  const FilterPreset(this.label, this.matrix);

  final String label;
  final List<double> matrix;

  ui.ColorFilter get colorFilter => ui.ColorFilter.matrix(matrix);
}

/// Terapkan filter dan/atau crop rasio ke file gambar.
/// Mengembalikan path file baru, atau path asli bila tidak ada perubahan.
Future<String?> processImage(
  String inputPath, {
  FilterPreset filter = FilterPreset.normal,
  double? aspectRatio,
}) async {
  if (filter == FilterPreset.normal && aspectRatio == null) return inputPath;
  try {
    final Uint8List bytes = await File(inputPath).readAsBytes();
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    final ui.FrameInfo frame = await codec.getNextFrame();
    final ui.Image image = frame.image;

    final double width = image.width.toDouble();
    final double height = image.height.toDouble();
    ui.Rect source = ui.Rect.fromLTWH(0, 0, width, height);

    if (aspectRatio != null && aspectRatio > 0) {
      final double current = width / height;
      if (current > aspectRatio) {
        final double newWidth = height * aspectRatio;
        source = ui.Rect.fromLTWH((width - newWidth) / 2, 0, newWidth, height);
      } else {
        final double newHeight = width / aspectRatio;
        source = ui.Rect.fromLTWH(0, (height - newHeight) / 2, width, newHeight);
      }
    }

    final int outWidth = source.width.round().clamp(1, image.width).toInt();
    final int outHeight = source.height.round().clamp(1, image.height).toInt();

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(recorder);
    final ui.Paint paint = ui.Paint()..colorFilter = ui.ColorFilter.matrix(filter.matrix);
    canvas.drawImageRect(
      image,
      source,
      ui.Rect.fromLTWH(0, 0, outWidth.toDouble(), outHeight.toDouble()),
      paint,
    );
    final ui.Picture picture = recorder.endRecording();
    final ui.Image output = await picture.toImage(outWidth, outHeight);
    final ByteData? data = await output.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    output.dispose();
    if (data == null) return null;

    final Directory dir = await getTemporaryDirectory();
    final File file = File('${dir.path}/recordday_img_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(data.buffer.asUint8List());
    return file.path;
  } catch (_) {
    return null;
  }
}
