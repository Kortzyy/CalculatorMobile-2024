import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

export 'lucide_paths.dart';

/// A Lucide icon drawn as a 2px stroke in [color], like the web app's sprite.
class LucideIcon extends StatelessWidget {
  const LucideIcon(this.paths, {super.key, this.size = 20, this.color, this.strokeWidth = 2});

  /// The SVG elements of the icon, from [LucidePaths].
  final String paths;
  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final c = color ?? DefaultTextStyle.of(context).style.color ?? const Color(0xFFFFFFFF);
    final svg =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" '
        'stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round">$paths</svg>';
    return ExcludeSemantics(
      child: SvgPicture.string(svg, width: size, height: size, colorFilter: ColorFilter.mode(c, BlendMode.srcIn)),
    );
  }
}
