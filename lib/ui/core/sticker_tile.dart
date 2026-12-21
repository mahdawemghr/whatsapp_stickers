import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import 'theme.dart';

/// A small, stable tilt for [id], so a sticker keeps the same angle across
/// rebuilds and launches. Within ±[maxDegrees].
double tiltFor(String id, {double maxDegrees = 6}) {
  final hash = id.codeUnits.fold<int>(17, (h, c) => (h * 31 + c) & 0x7fffffff);
  final unit = (hash % 1000) / 999 * 2 - 1; // -1..1
  return unit * maxDegrees * math.pi / 180;
}

/// A sticker as it looks once peeled: a white edge that follows the
/// sticker's own outline and a soft shadow under it. The edge is a dilation
/// of the image's alpha, so cut-outs get a real die-cut border.
///
/// Animated WebP files play; the three layers share one decoded stream, so
/// they stay in step.
class DieCutSticker extends StatelessWidget {
  const DieCutSticker({
    super.key,
    required this.file,
    this.angle = 0,
    this.semanticLabel,
  });

  final File file;
  final double angle;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.maxWidth;
            final edge = (side * 0.035).clamp(2.0, 10.0);
            final pixels = (side * MediaQuery.devicePixelRatioOf(context))
                .round();
            final image = ResizeImage(
              FileImage(file),
              width: pixels,
              height: pixels,
            );

            Widget layer({Color? tint}) => Image(
              image: image,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              color: tint,
              colorBlendMode: tint == null ? null : BlendMode.srcIn,
              excludeFromSemantics: tint != null,
              semanticLabel: tint == null ? semanticLabel : null,
              errorBuilder: (context, _, _) => tint != null
                  ? const SizedBox.shrink()
                  : Icon(
                      LucideIcons.imageOff,
                      color: Palette.of(context).slate,
                    ),
            );

            return Transform.rotate(
              angle: angle,
              child: Padding(
                padding: EdgeInsets.all(edge * 1.6),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Transform.translate(
                      offset: Offset(0, edge * 0.9),
                      child: ImageFiltered(
                        imageFilter: ui.ImageFilter.compose(
                          outer: ui.ImageFilter.blur(
                            sigmaX: edge,
                            sigmaY: edge,
                          ),
                          inner: ui.ImageFilter.dilate(
                            radiusX: edge,
                            radiusY: edge,
                          ),
                        ),
                        child: layer(tint: const Color(0x2E14163A)),
                      ),
                    ),
                    ImageFiltered(
                      imageFilter: ui.ImageFilter.dilate(
                        radiusX: edge,
                        radiusY: edge,
                      ),
                      child: layer(tint: Colors.white),
                    ),
                    layer(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// An empty place on a sheet, waiting for a sticker.
class DashedSlot extends StatelessWidget {
  const DashedSlot({super.key, required this.color, this.child});

  final Color color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: _DashedCirclePainter(color),
        child: Center(child: child),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  _DashedCirclePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = (size.shortestSide * 0.025).clamp(1.5, 2.5);
    final rect = (Offset.zero & size).deflate(size.shortestSide * 0.1);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    const dashes = 22;
    const sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter old) => old.color != color;
}

/// The signature moment: a new sticker is slapped onto the sheet. It drops
/// in a little large and turned, squashes past its size, settles, and the
/// phone gives a light tick. Plays once, only when [enabled], and never when
/// the system asks for less motion.
class Slap extends StatefulWidget {
  const Slap({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<Slap> createState() => _SlapState();
}

class _SlapState extends State<Slap> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.slap,
  );
  late final _land = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutBack,
  );
  late final _fade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.25, curve: Curves.easeOut),
  );
  bool _plays = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_plays || _controller.isCompleted || _controller.isAnimating) return;
    _plays = widget.enabled && !MediaQuery.disableAnimationsOf(context);
    if (_plays) {
      _controller.forward();
      HapticFeedback.lightImpact();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_plays) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _land.value;
        return Opacity(
          opacity: _fade.value,
          child: Transform.rotate(
            angle: (1 - t) * 14 * math.pi / 180,
            child: Transform.scale(scale: 1.3 - 0.3 * t, child: child),
          ),
        );
      },
    );
  }
}

/// Shrinks slightly while pressed, so a tap feels physical.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: widget.onTap == null ? null : (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      child: AnimatedScale(
        scale: _down && !still ? 0.94 : 1,
        duration: Motion.press,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// The page-sized colour sheet that a pack card grows into. Shared by the
/// packs list and the pack screen so the Hero flight has the same shape at
/// both ends; the flight straightens the card's tilt and corners.
class SheetBackdrop extends StatelessWidget {
  const SheetBackdrop({
    super.key,
    required this.packId,
    required this.color,
    this.angle = 0,
    this.radius = 28,
    this.shadow = false,
  });

  final String packId;
  final Color color;
  final double angle;
  final double radius;
  final bool shadow;

  static Object tag(String packId) => 'sheet-$packId';

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: tag(packId),
      flightShuttleBuilder: (context, animation, direction, from, to) {
        // The route animation runs 0→1 on push and 1→0 on pop, so its value
        // is always "how far toward the pack screen".
        final push = direction == HeroFlightDirection.push;
        final card = ((push ? from : to).widget as Hero).child as _SheetShape;
        final page = ((push ? to : from).widget as Hero).child as _SheetShape;
        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final p = Curves.easeOutCubic.transform(animation.value);
            return _SheetShape(
              color: color,
              angle: ui.lerpDouble(card.angle, page.angle, p)!,
              radius: ui.lerpDouble(card.radius, page.radius, p)!,
              shadow: false,
            );
          },
        );
      },
      child: _SheetShape(
        color: color,
        angle: angle,
        radius: radius,
        shadow: shadow,
      ),
    );
  }
}

class _SheetShape extends StatelessWidget {
  const _SheetShape({
    required this.color,
    required this.angle,
    required this.radius,
    required this.shadow,
  });

  final Color color;
  final double angle;
  final double radius;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: shadow
              ? const [
                  BoxShadow(
                    color: Color(0x2214163A),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}

/// Keeps content readable on tablets and wide windows.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child});

  static const max = 600.0;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // Side padding, not Center: it keeps the incoming height constraints,
    // so scroll views inside still fill the screen.
    builder: (context, constraints) {
      final side = ((constraints.maxWidth - max) / 2).clamp(
        0.0,
        double.infinity,
      );
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: child,
      );
    },
  );
}

/// A small "In WhatsApp" tag in the sheet's ink, shown on a pack WhatsApp has.
class InWhatsAppBadge extends StatelessWidget {
  const InWhatsAppBadge({super.key, required this.sheet});

  final SheetColor sheet;

  @override
  Widget build(BuildContext context) {
    final label = sheet.ink.computeLuminance() > 0.5
        ? const Color(0xFF14163A)
        : sheet.fill;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: sheet.ink,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(6, 3, 10, 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.check, size: 13, color: label),
            const SizedBox(width: 4),
            Text(
              L10n.of(context).addedBadge,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: label,
                fontSize: 12,
                fontVariations: weight(700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
