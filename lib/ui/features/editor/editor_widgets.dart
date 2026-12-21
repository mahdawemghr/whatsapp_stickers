import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../domain/models/sticker_edit.dart';
import '../../../l10n/app_localizations.dart';
import '../../core/theme.dart';
import 'sticker_painting.dart';

/// One tool in the row along the bottom of the editor.
class ToolTab extends StatelessWidget {
  const ToolTab({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final color = selected ? palette.ink : palette.slate;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: Radii.control,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: Motion.small,
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? palette.ink.withValues(alpha: 0.1)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, size: 22, color: color),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A labelled square button for one-tap actions such as rotate or flip.
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: active ? palette.ink : palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.control,
            side: BorderSide(color: active ? palette.ink : palette.line),
          ),
          child: InkWell(
            onTap: onTap,
            customBorder: const RoundedRectangleBorder(
              borderRadius: Radii.control,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 22,
                    color: active ? palette.surface : palette.ink,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: active ? palette.surface : palette.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A slider with an icon at each end and a value read out loud.
class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.readout,
    this.leading,
    this.trailing,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final String readout;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = Palette.of(context);
    return Row(
      children: [
        SizedBox(width: 64, child: Text(label, style: text.labelLarge)),
        ?leading,
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            semanticFormatterCallback: (_) => '$label $readout',
            onChanged: onChanged,
          ),
        ),
        ?trailing,
        SizedBox(
          width: 48,
          child: Text(
            readout,
            textAlign: TextAlign.end,
            style: text.labelMedium?.copyWith(
              color: palette.slate,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class ColorDot extends StatelessWidget {
  const ColorDot({
    super.key,
    required this.color,
    required this.selected,
    required this.ring,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final Color ring;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox.square(
          dimension: minTapTarget,
          child: Center(
            child: AnimatedContainer(
              duration: Motion.press,
              width: selected ? 34 : 28,
              height: selected ? 34 : 28,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? ring : ring.withValues(alpha: 0.25),
                  width: selected ? 3 : 1.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EditorNote extends StatelessWidget {
  const EditorNote({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Space.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: palette.slate),
          ),
          const SizedBox(width: Space.s),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.slate),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws the sticker as it will come out.
class StickerPainter extends CustomPainter {
  StickerPainter({
    required this.picture,
    required this.framing,
    required this.caption,
    required this.border,
    required this.cutout,
    required this.version,
  });

  final ui.Image? picture;
  final Framing framing;
  final Caption caption;
  final bool border;
  final bool cutout;

  /// Changes whenever the cut-out is touched up.
  final int version;

  @override
  void paint(Canvas canvas, Size size) => paintSticker(
    canvas,
    size.shortestSide,
    picture: picture,
    framing: framing,
    caption: caption,
    border: border,
    cutout: cutout,
  );

  @override
  bool shouldRepaint(StickerPainter old) =>
      old.picture != picture ||
      old.framing != framing ||
      old.caption != caption ||
      old.border != border ||
      old.cutout != cutout ||
      old.version != version;
}

/// Thirds grid shown while cropping, so lining things up is easy.
class GridPainter extends CustomPainter {
  const GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    final shade = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..strokeWidth = 3;
    for (final f in [1 / 3, 2 / 3]) {
      for (final paint in [shade, line]) {
        canvas
          ..drawLine(
            Offset(size.width * f, 0),
            Offset(size.width * f, size.height),
            paint,
          )
          ..drawLine(
            Offset(0, size.height * f),
            Offset(size.width, size.height * f),
            paint,
          );
      }
    }
  }

  @override
  bool shouldRepaint(GridPainter old) => false;
}

/// A frame around the caption while the Text tool is open, so it is clear
/// what dragging will move.
class CaptionFramePainter extends CustomPainter {
  const CaptionFramePainter(this.caption, this.color);

  final Caption caption;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (caption.isEmpty) return;
    final side = size.shortestSide;
    final box = captionSize(caption, side);
    canvas
      ..save()
      ..translate(caption.center.dx * side, caption.center.dy * side)
      ..rotate(caption.angle);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: box.width + 20,
      height: box.height + 12,
    );
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.black.withValues(alpha: 0.2),
    );
    // Dashes, so the frame never reads as part of the sticker.
    final path = Path()..addRRect(rrect);
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 12) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + 7, metric.length)),
          dash,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CaptionFramePainter old) =>
      old.caption != caption || old.color != color;
}

/// Shows what is see-through while touching up a cut-out.
class Checkerboard extends StatelessWidget {
  const Checkerboard({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _CheckerPainter());
}

class _CheckerPainter extends CustomPainter {
  const _CheckerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final grey = Paint()..color = const Color(0xFFE3E5EE);
    const cell = 16.0;
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = (y % 2); x * cell < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), grey);
      }
    }
  }

  @override
  bool shouldRepaint(_CheckerPainter old) => false;
}

/// The sticker as it will sit in a WhatsApp chat, after a message bubble.
class ChatPreview extends StatelessWidget {
  const ChatPreview({super.key, required this.png});

  final Uint8List png;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final wall = dark ? const Color(0xFF0B141A) : const Color(0xFFEFE7DE);
    final bubble = dark ? const Color(0xFF005C4B) : const Color(0xFFD9FDD3);
    final ink = dark ? Colors.white : const Color(0xFF111B21);
    return ColoredBox(
      color: wall,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.l,
            Space.l,
            Space.l,
            Space.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  l.chatPreview,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: ink),
                ),
              ),
              const SizedBox(height: Space.l),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: bubble,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    l.chatSample,
                    style: TextStyle(color: ink, fontSize: 15),
                  ),
                ),
              ),
              const SizedBox(height: Space.s),
              // WhatsApp shows stickers about 160 dp wide, with no bubble.
              Image.memory(png, width: 160, height: 160),
            ],
          ),
        ),
      ),
    );
  }
}
