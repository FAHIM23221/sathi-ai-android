import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';

class SathiOrb extends StatefulWidget {
  const SathiOrb({
    super.key,
    required this.mood,
    required this.accentColor,
    required this.soundLevel,
    this.isActive = false,
    this.size = 180,
    this.onTap,
  });

  final AssistantMood mood;
  final Color accentColor;
  final double soundLevel;
  final bool isActive;
  final double size;
  final VoidCallback? onTap;

  @override
  State<SathiOrb> createState() => _SathiOrbState();
}

class _SathiOrbState extends State<SathiOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moodColor = widget.mood.colorForAccent(widget.accentColor);

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _OrbPainter(
                phase: _controller.value * 2 * math.pi,
                color: moodColor,
                secondaryColor: widget.accentColor,
                soundLevel: widget.soundLevel,
                isActive: widget.isActive,
                isThinking: widget.mood == AssistantMood.thinking,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter({
    required this.phase,
    required this.color,
    required this.secondaryColor,
    required this.soundLevel,
    required this.isActive,
    required this.isThinking,
  });

  final double phase;
  final Color color;
  final Color secondaryColor;
  final double soundLevel;
  final bool isActive;
  final bool isThinking;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width * 0.28;
    final breath = math.sin(phase) * 0.05;
    final energy = (isActive ? 0.14 : 0.0) + (soundLevel.clamp(0.0, 1.0) * 0.18);
    final coreRadius = baseRadius * (1 + breath + energy * 0.5);

    // Outer ambient nebula glow
    final outerGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: isActive ? 0.34 : 0.22),
          secondaryColor.withValues(alpha: 0.08),
          Colors.transparent,
        ],
        stops: const [0.15, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: size.width * 0.5));
    canvas.drawCircle(center, size.width * 0.5, outerGlow);

    // Pulsing waveform halo ring
    final wavePath = Path();
    const segments = 96;
    final waveBase = baseRadius * 1.38;
    for (int i = 0; i <= segments; i++) {
      final angle = (i / segments) * 2 * math.pi;
      final ripple = math.sin(angle * 6 + phase * (isActive ? 3 : 1)) * (2.5 + energy * 24) +
          math.cos(angle * 4 - phase * 2) * (1.8 + energy * 14);
      final r = waveBase + ripple;
      final x = center.dx + math.cos(angle) * r;
      final y = center.dy + math.sin(angle) * r;
      if (i == 0) {
        wavePath.moveTo(x, y);
      } else {
        wavePath.lineTo(x, y);
      }
    }
    wavePath.close();
    canvas.drawPath(
      wavePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 2.4 : 1.5
        ..color = color.withValues(alpha: isActive ? 0.85 : 0.45),
    );

    // Orbiting energy arc
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.65);
    final arcRect = Rect.fromCircle(center: center, radius: baseRadius * 1.62);
    canvas.drawArc(arcRect, phase * (isThinking ? 2.5 : 1), math.pi * 0.42, false, arcPaint);
    canvas.drawArc(arcRect, phase * (isThinking ? 2.5 : 1) + math.pi, math.pi * 0.28, false, arcPaint);

    // Floating particle nodes around the avatar
    final particlePaint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 16; i++) {
      final speed = (i.isEven ? 1 : -1) * (0.35 + (i % 4) * 0.1);
      final angle = (i / 16) * 2 * math.pi + phase * speed;
      final orbit = baseRadius * (1.52 + (i % 3) * 0.14) + math.sin(phase * 2 + i) * 4;
      final pos = Offset(
        center.dx + math.cos(angle) * orbit,
        center.dy + math.sin(angle) * orbit,
      );
      particlePaint.color = color.withValues(alpha: 0.25 + (i % 3) * 0.22);
      canvas.drawCircle(pos, 1.5 + (i % 3) * 0.9, particlePaint);
    }

    // Core glowing sphere
    final coreShader = RadialGradient(
      center: const Alignment(-0.32, -0.32),
      radius: 1.05,
      colors: [
        Colors.white.withValues(alpha: 0.95),
        color.withValues(alpha: 0.95),
        secondaryColor.withValues(alpha: 0.85),
        const Color(0xFF0A1024).withValues(alpha: 0.95),
      ],
      stops: const [0.0, 0.28, 0.68, 1.0],
    ).createShader(Rect.fromCircle(center: center, radius: coreRadius));
    canvas.drawCircle(center, coreRadius, Paint()..shader = coreShader);

    // Subtle expressive eyes / waveform core (Stonic-like presence)
    final facePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.fill;

    if (isActive) {
      // Dynamic equalizer bars inside core
      const barCount = 5;
      final totalW = coreRadius * 0.92;
      final spacing = totalW / (barCount - 1);
      for (int i = 0; i < barCount; i++) {
        final bx = center.dx - totalW / 2 + i * spacing;
        final amp = 0.25 +
            0.55 *
                ((math.sin(phase * 4 + i * 1.1) + 1) / 2) *
                (0.45 + soundLevel.clamp(0.0, 1.0));
        final bh = coreRadius * amp;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(bx, center.dy), width: 4.5, height: math.max(8, bh)),
            const Radius.circular(4),
          ),
          facePaint,
        );
      }
    } else {
      // Calm blinking presence eyes
      final blinkPhase = math.sin(phase * 0.5);
      final eyeHeight = blinkPhase > 0.96 ? 2.0 : coreRadius * 0.19;
      final eyeOffset = coreRadius * 0.26;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx - eyeOffset, center.dy - coreRadius * 0.04),
            width: coreRadius * 0.12,
            height: eyeHeight,
          ),
          const Radius.circular(8),
        ),
        facePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx + eyeOffset, center.dy - coreRadius * 0.04),
            width: coreRadius * 0.12,
            height: eyeHeight,
          ),
          const Radius.circular(8),
        ),
        facePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.color != color ||
        oldDelegate.soundLevel != soundLevel ||
        oldDelegate.isActive != isActive ||
        oldDelegate.isThinking != isThinking;
  }
}
