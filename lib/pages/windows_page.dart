import 'package:flutter/material.dart';
import 'package:vce1_sakuraview/pages/gallery_home.dart';

class WindowImageGridPage extends StatelessWidget {
  const WindowImageGridPage({super.key});

  // Use logical pixels on scaled laptop displays and leave room for the taskbar.
  static const minimumSize = Size(560, 420);
  static Size initialSize(Size screen) {
    const preferred = Size(1240, 820);
    if (screen.isEmpty || !screen.isFinite) return preferred;
    return Size(
      (screen.width - 48).clamp(minimumSize.width, preferred.width).toDouble(),
      (screen.height - 80)
          .clamp(minimumSize.height, preferred.height)
          .toDouble(),
    );
  }

  @override
  Widget build(BuildContext context) => const GalleryHome(desktop: true);
}
