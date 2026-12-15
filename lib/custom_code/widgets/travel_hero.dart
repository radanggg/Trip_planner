// Automatic FlutterFlow imports
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/custom_code/widgets/index.dart'; // Imports other custom widgets
import '/flutter_flow/custom_functions.dart'; // Imports custom functions
import 'package:flutter/material.dart' hide RepeatMode;
// Begin custom widget code
// DO NOT REMOVE OR MODIFY THE CODE ABOVE!

import 'dart:async';
import 'dart:math' as math;

/// Animated banner carousel: a plane flying past clouds, a cruise ship on
/// waves and a bus on a moving road.
///
/// Slides change every 5 seconds.
class TravelHero extends StatefulWidget {
  const TravelHero({
    super.key,
    this.width,
    this.height,
  });

  final double? width;
  final double? height;

  @override
  State<TravelHero> createState() => _TravelHeroState();
}

class _ThSlide {
  const _ThSlide(this.kind, this.tag, this.title, this.subtitle, this.colors);
  final int kind; // 0 plane, 1 cruise, 2 bus
  final String tag;
  final String title;
  final String subtitle;
  final List<Color> colors;
}

const List<_ThSlide> _thSlides = [
  _ThSlide(
      0,
      'BY PLANE',
      'Fly further, together',
      'Flights, stays and shared costs in one plan',
      [Color(0xFF2563EB), Color(0xFF7C3AED)]),
  _ThSlide(
      1,
      'BY CRUISE',
      'Set sail with your crew',
      'Ports, cabins and packing lists for everyone',
      [Color(0xFF0891B2), Color(0xFF0F766E)]),
  _ThSlide(
      2,
      'BY BUS',
      'Hit the road on a budget',
      'Road trips with fair, simple cost splits',
      [Color(0xFFF59E0B), Color(0xFFE11D48)]),
];

class _TravelHeroState extends State<TravelHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim =
      AnimationController(vsync: this, duration: const Duration(seconds: 6))
        ..repeat();
  final PageController _pages = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pages.hasClients) return;
      final next = (_page + 1) % _thSlides.length;
      _pages.animateToPage(next,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    _pages.dispose();
    super.dispose();
  }

  Widget _cloud(double x, double y, double size, double opacity) {
    return Positioned(
      left: x,
      top: y,
      child: Icon(Icons.cloud_rounded,
          size: size, color: Colors.white.withOpacity(opacity)),
    );
  }

  List<Widget> _planeScene(double t, double w, double h) {
    final out = <Widget>[];
    final clouds = [
      [0.10, 0.18, 46.0, 0.30, 0.35],
      [0.55, 0.08, 34.0, 0.22, 0.55],
      [0.80, 0.42, 58.0, 0.25, 0.25],
      [0.30, 0.62, 40.0, 0.18, 0.45],
    ];
    for (final c in clouds) {
      final speed = c[4];
      final x = ((c[0] - t * speed) % 1.2 + 1.2) % 1.2 * (w + 60) - 60;
      out.add(_cloud(x, c[1] * h, c[2], c[3]));
    }
    final p = t;
    double px(double q) => -70 + (w + 140) * q;
    double py(double q) => h * 0.66 - math.sin(q * math.pi) * h * 0.30;
    for (var k = 1; k <= 7; k++) {
      final q = p - k * 0.025;
      if (q < 0) continue;
      out.add(Positioned(
        left: px(q) + 18,
        top: py(q) + 20,
        child: Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.55 - k * 0.06),
            shape: BoxShape.circle,
          ),
        ),
      ));
    }
    final slope = -math.cos(p * math.pi) * 0.35;
    out.add(Positioned(
      left: px(p),
      top: py(p),
      child: Transform.rotate(
        angle: math.pi / 2 + slope,
        child: const Icon(Icons.flight_rounded, size: 46, color: Colors.white),
      ),
    ));
    return out;
  }

  List<Widget> _cruiseScene(double t, double w, double h) {
    final phase = t * 2 * math.pi;
    return [
      Positioned(
        right: 24,
        top: 18,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFDE68A).withOpacity(0.9),
            boxShadow: [
              BoxShadow(
                  color: const Color(0xFFFDE68A).withOpacity(0.5),
                  blurRadius: 24,
                  spreadRadius: 4),
            ],
          ),
        ),
      ),
      Positioned.fill(
        child: CustomPaint(
            painter: _ThWavePainter(
                phase, Colors.white.withOpacity(0.18), h * 0.74, 6)),
      ),
      Positioned(
        left: w * 0.58 + math.sin(phase) * 14,
        top: h * 0.74 - 48 + math.sin(phase * 2) * 3,
        child: Transform.rotate(
          angle: math.sin(phase * 2) * 0.05,
          child: const Icon(Icons.directions_boat_filled_rounded,
              size: 56, color: Colors.white),
        ),
      ),
      Positioned.fill(
        child: CustomPaint(
            painter: _ThWavePainter(
                phase + 1.6, Colors.white.withOpacity(0.28), h * 0.82, 5)),
      ),
    ];
  }

  List<Widget> _busScene(double t, double w, double h) {
    final bounce = (math.sin(t * 2 * math.pi * 6)).abs() * 3;
    return [
      Positioned(
        left: -w * 0.15,
        bottom: -h * 0.55,
        child: Container(
          width: w * 0.8,
          height: h * 0.9,
          decoration: BoxDecoration(
              shape: BoxShape.circle, color: Colors.white.withOpacity(0.10)),
        ),
      ),
      Positioned(
        right: -w * 0.2,
        bottom: -h * 0.6,
        child: Container(
          width: w * 0.9,
          height: h * 0.95,
          decoration: BoxDecoration(
              shape: BoxShape.circle, color: Colors.white.withOpacity(0.08)),
        ),
      ),
      Positioned(
        right: 30,
        top: 16 + math.sin(t * 2 * math.pi) * 4,
        child: Icon(Icons.location_on_rounded,
            size: 30, color: Colors.white.withOpacity(0.85)),
      ),
      Positioned.fill(child: CustomPaint(painter: _ThRoadPainter(t))),
      Positioned(
        left: w * 0.56,
        bottom: 20 + bounce,
        child: const Icon(Icons.directions_bus_filled_rounded,
            size: 54, color: Colors.white),
      ),
    ];
  }

  Widget _slide(_ThSlide s) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: s.colors,
        ),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        return AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final t = _anim.value;
            final scene = s.kind == 0
                ? _planeScene(t, w, h)
                : s.kind == 1
                    ? _cruiseScene(t, w, h)
                    : _busScene(t, w, h);
            final icon = s.kind == 0
                ? Icons.flight_takeoff_rounded
                : s.kind == 1
                    ? Icons.sailing_rounded
                    : Icons.directions_bus_rounded;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                ...scene,
                Positioned(
                  left: 18,
                  top: 16,
                  right: w * 0.36,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(icon, size: 13, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(s.tag,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w700)),
                        ]),
                      ),
                      const SizedBox(height: 10),
                      Text(s.title,
                          maxLines: 2,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              height: 1.15,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(s.subtitle,
                          maxLines: 2,
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.85),
                              fontSize: 12,
                              height: 1.3)),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height ?? 170,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            PageView.builder(
              controller: _pages,
              itemCount: _thSlides.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => _slide(_thSlides[i]),
            ),
            Positioned(
              left: 18,
              bottom: 12,
              child: Row(
                children: List.generate(_thSlides.length, (i) {
                  final on = i == _page;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.only(right: 6),
                    width: on ? 20 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(on ? 0.95 : 0.45),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThWavePainter extends CustomPainter {
  _ThWavePainter(this.phase, this.color, this.baseline, this.amp);
  final double phase;
  final Color color;
  final double baseline;
  final double amp;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, size.height);
    for (double x = 0; x <= size.width + 6; x += 6) {
      path.lineTo(
          x, baseline + math.sin(x / size.width * 4 * math.pi + phase) * amp);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ThWavePainter old) =>
      old.phase != phase || old.baseline != baseline;
}

class _ThRoadPainter extends CustomPainter {
  _ThRoadPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    const roadH = 26.0;
    final top = size.height - roadH;
    canvas.drawRect(Rect.fromLTWH(0, top, size.width, roadH),
        Paint()..color = Colors.black.withOpacity(0.22));
    const dash = 18.0;
    const gap = 14.0;
    final shift = (t * 8 * (dash + gap)) % (dash + gap);
    final paint = Paint()..color = Colors.white.withOpacity(0.75);
    for (double x = -shift; x < size.width; x += dash + gap) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x, top + roadH / 2 - 1.5, dash, 3),
              const Radius.circular(2)),
          paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ThRoadPainter old) => old.t != t;
}
