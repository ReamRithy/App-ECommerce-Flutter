import 'dart:convert';
import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Displays a circular customer profile image from either a base64 `data:image/...`
/// URI stored in Firestore or a remote `https://` URL, falling back cleanly.
class ProfileAvatarImage extends StatelessWidget {
  final String avatar;
  final double size;
  final Widget fallback;

  const ProfileAvatarImage({
    super.key,
    required this.avatar,
    required this.size,
    required this.fallback,
  });

  // Small bounded RAM cache so base64 decoding never repeats across rebuilds.
  static final Map<String, Uint8List> _decodedCache = <String, Uint8List>{};

  Uint8List? _decodeDataUri(String uri) {
    final cached = _decodedCache[uri];
    if (cached != null) return cached;
    if (!uri.contains('base64,')) return null;
    try {
      final bytes = base64Decode(uri.split('base64,').last.trim());
      if (_decodedCache.length >= 16) {
        _decodedCache.remove(_decodedCache.keys.first);
      }
      _decodedCache[uri] = bytes;
      return bytes;
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = avatar.trim();
    if (trimmed.isEmpty) return fallback;

    if (trimmed.startsWith('data:image')) {
      final bytes = _decodeDataUri(trimmed);
      if (bytes == null) return fallback;
      return Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final cachePx = (size * 2.5).round();
      return CachedNetworkImage(
        imageUrl: trimmed,
        width: size,
        height: size,
        fit: BoxFit.cover,
        memCacheWidth: cachePx,
        memCacheHeight: cachePx,
        placeholder: (_, _) => fallback,
        errorWidget: (_, _, _) => fallback,
      );
    }

    return fallback;
  }
}
