import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'theme.dart';

/// Lightweight minimalist Jarvis concentric arc core.
/// Uses a single AnimationController and automatically pauses when hidden.
class JarvisOrb extends StatefulWidget {
  const JarvisOrb({
    super.key,
    this.size = 96,
    this.color = VillageColors.fast,
    this.isActive = false,
    this.isSwitching = false,
  });

  final double size;
  final Color color;
  final bool isActive;
  final bool isSwitching;

  @override
  State<JarvisOrb> createState() => _JarvisOrbState();
}

class _JarvisOrbState extends State<JarvisOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: _durationFor(widget.isActive, widget.isSwitching),
    )..repeat();
  }

  Duration _durationFor(bool active, bool switching) {
    if (switching) return const Duration(milliseconds: 1800);
    if (active) return const Duration(milliseconds: 3400);
    return const Duration(milliseconds: 14000);
  }

  @override
  void didUpdateWidget(covariant JarvisOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive ||
        oldWidget.isSwitching != widget.isSwitching) {
      _ctrl.duration = _durationFor(widget.isActive, widget.isSwitching);
      if (!_ctrl.isAnimating) _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, _) => CustomPaint(
            painter: _JarvisOrbPainter(
              progress: _ctrl.value,
              color: widget.color,
              isActive: widget.isActive,
              isSwitching: widget.isSwitching,
            ),
          ),
        ),
      ),
    );
  }
}

class _JarvisOrbPainter extends CustomPainter {
  const _JarvisOrbPainter({
    required this.progress,
    required this.color,
    required this.isActive,
    required this.isSwitching,
  });

  final double progress;
  final Color color;
  final bool isActive;
  final bool isSwitching;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;
    final compact = size.shortestSide < 34;
    final angle = progress * math.pi * 2;
    final pulse = 0.5 + 0.5 * math.sin(angle * (isActive ? 2 : 1));

    // Soft core aura
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: isActive ? 0.30 : 0.16),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: r));
    canvas.drawCircle(center, r, auraPaint);

    // Outer subtle track
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = compact ? 1.0 : 1.1
      ..color = color.withValues(alpha: 0.18);
    canvas.drawCircle(center, r * 0.88, trackPaint);

    // Segmented outer arc ring (rotates clockwise)
    final outerArcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = compact ? 1.7 : 2.1
      ..color = color.withValues(alpha: isActive ? 0.92 : 0.65);
    final outerRect = Rect.fromCircle(center: center, radius: r * 0.88);
    final sweep1 = isSwitching ? 1.9 : 1.4;
    canvas.drawArc(outerRect, angle, sweep1, false, outerArcPaint);
    canvas.drawArc(outerRect, angle + math.pi, sweep1 * 0.65, false, outerArcPaint);

    if (!compact) {
      // Micro HUD degree ticks
      final tickPaint = Paint()
        ..strokeWidth = 1.0
        ..color = VillageColors.muted.withValues(alpha: 0.32);
      for (var i = 0; i < 24; i++) {
        final a = (i / 24) * math.pi * 2;
        final major = i % 6 == 0;
        final inner = r * (major ? 0.72 : 0.76);
        final outer = r * 0.80;
        canvas.drawLine(
          Offset(center.dx + math.cos(a) * inner, center.dy + math.sin(a) * inner),
          Offset(center.dx + math.cos(a) * outer, center.dy + math.sin(a) * outer),
          tickPaint,
        );
      }

      // Counter-rotating inner precision ring
      final innerColor = isSwitching ? VillageColors.wheel : color;
      final innerArcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6
        ..color = innerColor.withValues(alpha: 0.78);
      final innerRect = Rect.fromCircle(center: center, radius: r * 0.60);
      canvas.drawArc(innerRect, -angle * 1.4, 2.2, false, innerArcPaint);
      canvas.drawArc(innerRect, -angle * 1.4 + 3.4, 1.1, false, innerArcPaint);

      // Subtle inner ring hairline
      canvas.drawCircle(
        center,
        r * 0.42,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = color.withValues(alpha: 0.25 + pulse * 0.2),
      );
    }

    // Glowing breathing core
    final coreR = r * (compact ? 0.26 : (0.18 + pulse * 0.05));
    canvas.drawCircle(
      center,
      coreR,
      Paint()..color = color.withValues(alpha: 0.85 + pulse * 0.15),
    );
    canvas.drawCircle(
      center,
      coreR * 0.48,
      Paint()..color = Colors.white.withValues(alpha: isActive ? 0.92 : 0.65),
    );
  }

  @override
  bool shouldRepaint(covariant _JarvisOrbPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.isActive != isActive ||
      oldDelegate.isSwitching != isSwitching;
}
