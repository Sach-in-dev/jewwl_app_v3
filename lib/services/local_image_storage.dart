import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Resizes and saves product photos locally on the device so SQLite only stores
/// lightweight file paths instead of huge base64 strings.
class LocalImageStorage {
  static int _seq = 0;

  /// Compresses raw image bytes to a JPEG (max 900x900, quality 75) in an isolate.
  static Uint8List? shrinkToJpeg(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return null;
    var picture = img.bakeOrientation(decoded);
    if (picture.width > 900 || picture.height > 900) {
      picture = picture.width >= picture.height
          ? img.copyResize(picture, width: 900)
          : img.copyResize(picture, height: 900);
    }
    return Uint8List.fromList(img.encodeJpg(picture, quality: 75));
  }

  /// Compresses and persists [rawBytes] into the app's local `varso_photos` folder
  /// on mobile/desktop (returning the file path), or a `data:image/jpeg;base64,...`
  /// URI on Web or environments without `path_provider`.
  static Future<String?> savePhoto(Uint8List rawBytes, {String prefix = 'prod'}) async {
    final jpeg = await compute(shrinkToJpeg, rawBytes);
    if (jpeg == null) return null;

    if (!kIsWeb) {
      try {
        final docs = await getApplicationDocumentsDirectory();
        final dir = Directory(p.join(docs.path, 'varso_photos'));
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        _seq++;
        final filename = '${prefix}_${DateTime.now().millisecondsSinceEpoch}_$_seq.jpg';
        final file = File(p.join(dir.path, filename));
        await file.writeAsBytes(jpeg, flush: true);
        return file.path;
      } catch (e) {
        debugPrint('Local file save fallback to data URI: $e');
      }
    }

    return 'data:image/jpeg;base64,${base64Encode(jpeg)}';
  }
}
