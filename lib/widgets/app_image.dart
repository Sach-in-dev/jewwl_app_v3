import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../services/catalog_store.dart';

final Map<String, Uint8List> _decoded = {};

/// `product:<id>` means "the cover photo of that product". The cart uses it so
/// it does not keep a second copy of an uploaded photo.
String _resolve(String url) {
  if (!url.startsWith('product:')) return url;
  return CatalogStore.instance.byId(url.substring(8))?.primaryImage ?? '';
}

bool _isNetworkUrl(String src) =>
    src.startsWith('http://') || src.startsWith('https://');

Uint8List _bytes(String url) =>
    _decoded.putIfAbsent(url, () => UriData.parse(url).contentAsBytes());

String _localPath(String src) =>
    src.startsWith('file://') ? Uri.parse(src).toFilePath() : src;

ImageProvider appImageProvider(String url) {
  final src = _resolve(url);
  if (src.startsWith('data:')) return MemoryImage(_bytes(src));
  if (!_isNetworkUrl(src) && !kIsWeb && src.isNotEmpty) {
    return FileImage(File(_localPath(src)));
  }
  if (kIsWeb) {
    return NetworkImage(src, webHtmlElementStrategy: WebHtmlElementStrategy.fallback);
  }
  return CachedNetworkImageProvider(src);
}

/// Shows a photo whether it came from the internet, local phone storage, or data URI.
class AppImage extends StatelessWidget {
  const AppImage(this.url, {super.key, this.width, this.height, this.fit = BoxFit.cover});

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final src = _resolve(url);
    if (src.isEmpty) return _placeholder();
    if (src.startsWith('data:')) {
      return Image.memory(_bytes(src),
          width: width, height: height, fit: fit, errorBuilder: (_, e, s) => _placeholder());
    }
    if (!_isNetworkUrl(src) && !kIsWeb) {
      return Image.file(
        File(_localPath(src)),
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, e, s) => _placeholder(),
      );
    }
    if (kIsWeb) {
      return Image.network(
        src,
        width: width,
        height: height,
        fit: fit,
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : _placeholder(loading: true),
        errorBuilder: (_, e, s) => _placeholder(),
      );
    }
    return CachedNetworkImage(
      imageUrl: src,
      width: width,
      height: height,
      fit: fit,
      placeholder: (_, u) => _placeholder(loading: true),
      errorWidget: (_, u, e) => _placeholder(),
    );
  }

  Widget _placeholder({bool loading = false}) => Container(
        width: width,
        height: height,
        color: AppTheme.paleGold.withValues(alpha: 0.4),
        alignment: Alignment.center,
        child: loading
            ? const SizedBox(
                width: 22, height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryGold))
            : const Icon(Icons.diamond_outlined, color: AppTheme.primaryGold, size: 28),
      );
}
