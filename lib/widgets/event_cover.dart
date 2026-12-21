import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

class EventCover extends StatelessWidget {
  const EventCover({super.key, required this.url, this.height = 168});

  final String url;
  final double height;

  @override
  Widget build(BuildContext context) {
    // A photo picked on the phone is stored as a data URL.
    if (url.startsWith('data:image')) {
      final bytes = _decode(url);
      if (bytes == null) return _placeholder();
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
        alignment: Alignment.center,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: height,
      alignment: Alignment.center,
      errorBuilder: (_, _, _) => _placeholder(),
    );
  }

  static Uint8List? _decode(String dataUrl) {
    try {
      return base64Decode(dataUrl.substring(dataUrl.indexOf(',') + 1));
    } catch (_) {
      return null;
    }
  }

  Widget _placeholder() {
    return const ColoredBox(
      color: AppColors.cover,
      child: Icon(
        Icons.photo_camera_outlined,
        color: AppColors.tagGreenText,
      ),
    );
  }
}
