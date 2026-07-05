import 'dart:math';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../common/supabase_service.dart';

// ─────────────────────────────────────────────
//  Sensory-Friendly Bubble Model
// ─────────────────────────────────────────────
class _Bubble {
  double x, y, vx, vy, radius, opacity;
  Color color;
  bool isPopped = false;
  bool isPopping = false;
  double popProgress = 0.0;

  _Bubble({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.opacity,
    required this.color,
  });
}

// ─────────────────────────────────────────────
//  Interactive Bubble Overlay (FIXED)
// ─────────────────────────────────────────────
class _BubbleOverlay extends StatefulWidget {
  final VoidCallback onDone;
  const _BubbleOverlay({required this.onDone});

  @override
  State<_BubbleOverlay> createState() => _BubbleOverlayState();
}

class _BubbleOverlayState extends State<_BubbleOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  final List<_Bubble> _bubbles = [];
  final _rng = Random();
  late Size _screenSize;

  static const _pastelColors = [
    Color(0x99A8E6CF),
    Color(0x99DCEDC1),
    Color(0x99FFD3B6),
    Color(0x99FFAAA6),
    Color(0x99A8DADC),
    Color(0x99E8AEB7),
  ];

  @override
  void initState() {
    super.initState();
    _spawnBubbles();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )
      ..addListener(_tick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onDone();
      })
      ..forward();
  }

  void _spawnBubbles() {
    for (int i = 0; i < 28; i++) {
      _bubbles.add(_Bubble(
        x: _rng.nextDouble(),
        y: 1.0 + _rng.nextDouble() * 0.4,
        vx: (_rng.nextDouble() - 0.5) * 0.003,
        vy: -0.0015 - _rng.nextDouble() * 0.0025,
        radius: 18 + _rng.nextDouble() * 24,
        opacity: 0.6 + _rng.nextDouble() * 0.3,
        color: _pastelColors[_rng.nextInt(_pastelColors.length)],
      ));
    }
  }

  void _tick() {
    if (!mounted) return;
    setState(() {
      for (final b in _bubbles) {
        if (b.isPopped) continue;

        if (b.isPopping) {
          b.popProgress += 0.035;
          if (b.popProgress >= 1.0) {
            b.isPopped = true;
            b.isPopping = false;
          }
          continue;
        }

        // Float
        b.x += b.vx;
        b.y += b.vy;
        b.vx += sin(DateTime.now().millisecond / 200) * 0.0001;
        if (b.y < -0.1) {
          b.y = 1.05;
          b.x = _rng.nextDouble();
        }
      }
    });
  }

  void _handleTap(TapUpDetails details) {
    final tapPos = details.localPosition;
    for (final b in _bubbles) {
      if (b.isPopped || b.isPopping) continue;
      final bx = b.x * _screenSize.width;
      final by = b.y * _screenSize.height;
      final distance = sqrt(pow(tapPos.dx - bx, 2) + pow(tapPos.dy - by, 2));
      if (distance <= b.radius + 14) {
        setState(() {
          b.isPopping = true;
          b.popProgress = 0.0;
        });
        break;
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _screenSize = MediaQuery.of(context).size;

    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _handleTap,
        child: Container(
          color: Colors.transparent,
          child: CustomPaint(
            painter: _BubblePainter(_bubbles, _screenSize),
            size: _screenSize,
          ),
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  final List<_Bubble> bubbles;
  final Size size;

  _BubblePainter(this.bubbles, this.size);

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final w = size.width;
    final h = size.height;

    for (final b in bubbles) {
      if (b.isPopped) continue;

      final center = Offset(b.x * w, b.y * h);
      double radius = b.radius;
      double opacity = b.opacity;

      // Pop transform
      if (b.isPopping) {
        final p = b.popProgress;
        final eased = 1 - pow(1 - p, 2);
        radius = b.radius * (1 + eased * 1.5);
        opacity = b.opacity * (1 - p * 0.95);
      }

      // Body
      final bodyPaint = Paint()
        ..color = b.color.withValues(alpha: opacity)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, radius, bodyPaint);

      // Shine
      if (!b.isPopping || b.popProgress < 0.6) {
        final shinePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.4 * (1 - b.popProgress))
          ..style = PaintingStyle.fill;
        canvas.drawCircle(
          Offset(center.dx - radius * 0.35, center.dy - radius * 0.35),
          radius * 0.2,
          shinePaint,
        );
      }

      // Border
      final borderPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.5 * (1 - b.popProgress))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * (1 - b.popProgress * 0.6);
      canvas.drawCircle(center, radius, borderPaint);

      // Pop sparkle
      if (b.isPopping && b.popProgress > 0.15) {
        final p = b.popProgress;
        final sparkleSize = 4 + p * 10;
        final sparkleAlpha = (1 - p) * 0.8;
        final sparklePaint = Paint()
          ..color = Colors.white.withValues(alpha: sparkleAlpha)
          ..style = PaintingStyle.fill;

        final star = Path();
        final outer = sparkleSize;
        final inner = sparkleSize * 0.4;
        for (int i = 0; i < 10; i++) {
          final angle = (i * pi / 5) - pi / 2 + p * 0.5;
          final r = i.isEven ? outer : inner;
          final dx = center.dx + cos(angle) * r;
          final dy = center.dy + sin(angle) * r;
          if (i == 0) star.moveTo(dx, dy);
          else star.lineTo(dx, dy);
        }
        star.close();
        canvas.drawPath(star, sparklePaint);
      }
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) => true;
}

// ─────────────────────────────────────────────
//  Animated tree painter
// ─────────────────────────────────────────────
class _TreePainter extends CustomPainter {
  final int stage;
  final double sway;
  final double growProgress;
  final Animation<double> animation;

  _TreePainter({
    required this.stage,
    required this.sway,
    required this.growProgress,
    required this.animation,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.92;
    final swayAngle = sway * 0.04;
    canvas.save();
    canvas.translate(cx, cy);

    switch (stage) {
      case 0:
        _drawSeed(canvas, growProgress);
        break;
      case 1:
        _drawSprout(canvas, swayAngle, growProgress);
        break;
      case 2:
        _drawSapling(canvas, swayAngle, growProgress);
        break;
      case 3:
        _drawTree(canvas, swayAngle, growProgress, size.height);
        break;
      case 4:
        _drawBigTree(canvas, swayAngle, growProgress, size.height);
        break;
      default:
        _drawChampion(canvas, swayAngle, growProgress, size.height);
    }
    canvas.restore();
  }

  void _drawSeed(Canvas canvas, double gp) {
    final p = Paint()..color = const Color(0xFF8B6914);
    canvas.drawOval(
      Rect.fromCenter(
          center: const Offset(0, -10), width: 28 * gp, height: 20 * gp),
      p,
    );
    final sp = Paint()
      ..color = const Color(0xFF4DB896)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(0, -20 * gp)
      ..lineTo(0, -28 * gp)
      ..quadraticBezierTo(8 * gp, -34 * gp, 6 * gp, -38 * gp);
    canvas.drawPath(path, sp);
  }

  void _drawSprout(Canvas canvas, double sway, double gp) {
    final trunkH = 45.0 * gp;
    final trunkP = Paint()
      ..color = const Color(0xFF8B6914)
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(0, 0), Offset(sway * 10, -trunkH), trunkP);
    _drawLeaf(canvas, Offset(sway * 10, -trunkH), -15, 20 * gp,
        const Color(0xFF4DB896));
    _drawLeaf(canvas, Offset(sway * 10, -trunkH), 15, 18 * gp,
        const Color(0xFF3A9E82));
  }

  void _drawSapling(Canvas canvas, double sway, double gp) {
    final trunkH = 70.0 * gp;
    _drawTrunk(canvas, trunkH, 7, sway);
    final leafP = Paint()..color = const Color(0xFF4DB896);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(sway * 15, -trunkH - 20 * gp),
        width: 50 * gp,
        height: 40 * gp,
      ),
      leafP,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(sway * 15 - 18 * gp, -trunkH - 10 * gp),
        width: 32 * gp,
        height: 28 * gp,
      ),
      leafP..color = const Color(0xFF3A9E82),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(sway * 15 + 18 * gp, -trunkH - 8 * gp),
        width: 32 * gp,
        height: 28 * gp,
      ),
      leafP..color = const Color(0xFF5AC9A0),
    );
  }

  void _drawTree(Canvas canvas, double sway, double gp, double h) {
    final trunkH = h * 0.5 * gp;
    _drawTrunk(canvas, trunkH, 10, sway);
    _drawCanopy(canvas, Offset(sway * 20, -trunkH), 70 * gp, 3, gp);
  }

  void _drawBigTree(Canvas canvas, double sway, double gp, double h) {
    final trunkH = h * 0.55 * gp;
    _drawTrunk(canvas, trunkH, 14, sway);
    _drawCanopy(canvas, Offset(sway * 25, -trunkH), 90 * gp, 4, gp);
    final fruitP = Paint()..color = const Color(0xFFE07070);
    for (int i = 0; i < 6; i++) {
      final angle = i * pi / 3;
      canvas.drawCircle(
        Offset(sway * 25 + cos(angle) * 55 * gp,
            -trunkH + sin(angle) * 30 * gp),
        5 * gp,
        fruitP,
      );
    }
  }

  void _drawChampion(Canvas canvas, double sway, double gp, double h) {
    final trunkH = h * 0.58 * gp;
    _drawTrunk(canvas, trunkH, 16, sway);
    _drawCanopy(canvas, Offset(sway * 28, -trunkH), 100 * gp, 5, gp);
    final starP = Paint()..color = const Color(0xFFD4982E);
    _drawStar(canvas, Offset(sway * 28, -trunkH - 110 * gp), 14 * gp, starP);
    final fruitP = Paint()..color = const Color(0xFFE07070);
    for (int i = 0; i < 8; i++) {
      final angle = i * pi / 4;
      canvas.drawCircle(
        Offset(sway * 28 + cos(angle) * 68 * gp,
            -trunkH + sin(angle) * 38 * gp),
        6 * gp,
        fruitP,
      );
    }
  }

  void _drawTrunk(Canvas canvas, double h, double w, double sway) {
    final p = Paint()
      ..color = const Color(0xFF8B6914)
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(-w, 0)
      ..quadraticBezierTo(
          sway * h * 0.3, -h * 0.5, sway * h * 0.4 - w * 0.5, -h)
      ..lineTo(sway * h * 0.4 + w * 0.5, -h)
      ..quadraticBezierTo(sway * h * 0.3 + w, -h * 0.5, w, 0)
      ..close();
    canvas.drawPath(path, p);
  }

  void _drawCanopy(
      Canvas canvas, Offset center, double r, int layers, double gp) {
    final colors = [
      const Color(0xFF3A9E82),
      const Color(0xFF4DB896),
      const Color(0xFF5AC9A0),
      const Color(0xFF2C8FA0),
      const Color(0xFF68D9A4),
    ];
    for (int i = 0; i < layers; i++) {
      final p = Paint()..color = colors[i % colors.length];
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            center.dx + (i % 2 == 0 ? -r * 0.15 : r * 0.15),
            center.dy - i * r * 0.25,
          ),
          width: r * (1.4 - i * 0.1),
          height: r * (0.9 - i * 0.06),
        ),
        p,
      );
    }
  }

  void _drawLeaf(Canvas canvas, Offset pos, double angleDeg, double size,
      Color color) {
    final p = Paint()..color = color;
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(angleDeg * pi / 180);
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(size * 0.5, -size * 0.5, 0, -size)
      ..quadraticBezierTo(-size * 0.5, -size * 0.5, 0, 0)
      ..close();
    canvas.drawPath(path, p);
    canvas.restore();
  }

  void _drawStar(Canvas canvas, Offset center, double r, Paint p) {
    final path = Path();
    for (int i = 0; i < 10; i++) {
      final angle = (i * pi / 5) - pi / 2;
      final radius = i.isEven ? r : r * 0.4;
      final x = center.dx + cos(angle) * radius;
      final y = center.dy + sin(angle) * radius;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_TreePainter old) =>
      old.stage != stage ||
          old.sway != sway ||
          old.growProgress != growProgress;
}

// ─────────────────────────────────────────────
//  Animated tree widget
// ─────────────────────────────────────────────
class _AnimatedTree extends StatefulWidget {
  final int stage;
  final bool leveledUp;
  const _AnimatedTree({required this.stage, required this.leveledUp});

  @override
  State<_AnimatedTree> createState() => _AnimatedTreeState();
}

class _AnimatedTreeState extends State<_AnimatedTree>
    with TickerProviderStateMixin {
  late AnimationController _swayCtrl;
  late AnimationController _growCtrl;
  late Animation<double> _sway;
  late Animation<double> _grow;

  @override
  void initState() {
    super.initState();
    _swayCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _sway = Tween<double>(begin: -1, end: 1)
        .chain(CurveTween(curve: Curves.easeInOut))
        .animate(_swayCtrl);

    _growCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _grow = Tween<double>(begin: 0.85, end: 1.0)
        .chain(CurveTween(curve: Curves.elasticOut))
        .animate(_growCtrl);

    if (widget.leveledUp) {
      _growCtrl.forward();
    } else {
      _growCtrl.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(_AnimatedTree old) {
    super.didUpdateWidget(old);
    if (widget.leveledUp && !old.leveledUp) {
      _growCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _swayCtrl.dispose();
    _growCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_swayCtrl, _growCtrl]),
      builder: (context, _) {
        return CustomPaint(
          painter: _TreePainter(
            stage: widget.stage,
            sway: _sway.value,
            growProgress: _grow.value,
            animation: _swayCtrl,
          ),
          size: Size.infinite,
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
//  Animated score counter
// ─────────────────────────────────────────────
class _AnimatedScore extends StatefulWidget {
  final int value;
  final Color color;
  final String label;
  const _AnimatedScore(
      {required this.value, required this.color, required this.label});

  @override
  State<_AnimatedScore> createState() => _AnimatedScoreState();
}

class _AnimatedScoreState extends State<_AnimatedScore>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  int _displayed = 0;
  bool _popping = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _anim = Tween<double>(begin: 0, end: widget.value.toDouble())
        .chain(CurveTween(curve: Curves.easeOut))
        .animate(_ctrl)
      ..addListener(() {
        setState(() => _displayed = _anim.value.round());
      });
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(_AnimatedScore old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      final from = _displayed.toDouble();
      _anim = Tween<double>(begin: from, end: widget.value.toDouble())
          .chain(CurveTween(curve: Curves.easeOut))
          .animate(_ctrl)
        ..addListener(() {
          setState(() => _displayed = _anim.value.round());
        });
      _ctrl.forward(from: 0);
      setState(() => _popping = true);
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) setState(() => _popping = false);
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _popping ? 1.18 : 1.0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: Column(
        children: [
          Text(
            '$_displayed',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: widget.color,
            ),
          ),
          Text(
            widget.label,
            style: const TextStyle(color: Color(0xFF5E8F9A), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Level-up overlay
// ─────────────────────────────────────────────
class _LevelUpOverlay extends StatefulWidget {
  final String label;
  final VoidCallback onDone;
  const _LevelUpOverlay({required this.label, required this.onDone});

  @override
  State<_LevelUpOverlay> createState() => _LevelUpOverlayState();
}

class _LevelUpOverlayState extends State<_LevelUpOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;
  late Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2800));
    _scale = Tween<double>(begin: 0.3, end: 1.0)
        .chain(CurveTween(curve: Curves.elasticOut))
        .animate(
        CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.5)));
    _fade = Tween<double>(begin: 1.0, end: 0.0).animate(
        CurvedAnimation(parent: _ctrl, curve: const Interval(0.7, 1.0)));
    _ctrl.forward().then((_) => widget.onDone());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Opacity(
        opacity: _fade.value,
        child: Container(
          color: Colors.black45,
          child: Center(
            child: ScaleTransition(
              scale: _scale,
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x334DB896),
                        blurRadius: 30,
                        offset: Offset(0, 10))
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🎉', style: TextStyle(fontSize: 52)),
                    const SizedBox(height: 12),
                    const Text(
                      'Tree leveled up!',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0D4A56)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.label,
                      style: const TextStyle(
                          color: Color(0xFF4DB896),
                          fontSize: 16,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Glow progress bar
// ─────────────────────────────────────────────
class _GlowProgressBar extends StatefulWidget {
  final double value;
  final Color color;
  final double height;
  const _GlowProgressBar(
      {required this.value, required this.color, this.height = 10});

  @override
  State<_GlowProgressBar> createState() => _GlowProgressBarState();
}

class _GlowProgressBarState extends State<_GlowProgressBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _glow;
  late Animation<double> _progress;
  double _prevValue = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1000));
    _glow = Tween<double>(begin: 0, end: 1)
        .chain(CurveTween(curve: Curves.easeInOut))
        .animate(_ctrl);
    _progress = Tween<double>(begin: 0, end: widget.value)
        .chain(CurveTween(curve: Curves.easeOut))
        .animate(_ctrl);
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(_GlowProgressBar old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _prevValue = old.value;
      _progress = Tween<double>(begin: _prevValue, end: widget.value)
          .chain(CurveTween(curve: Curves.easeOut))
          .animate(_ctrl);
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: const Color(0xFFF0F7F5),
            borderRadius: BorderRadius.circular(widget.height),
          ),
          child: Stack(
            children: [
              FractionallySizedBox(
                widthFactor: _progress.value.clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.height),
                    color: widget.color,
                    boxShadow: [
                      BoxShadow(
                        color: widget.color.withValues(alpha: 0.5 * _glow.value),
                        blurRadius: 8 * _glow.value,
                        spreadRadius: 1,
                      )
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
//  Stat Card
// ─────────────────────────────────────────────
Widget _statCard(
    {required String label, required int value, required Color color}) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: 15 / 255),
          blurRadius: 10,
          offset: const Offset(0, 4),
        )
      ],
    ),
    child: Column(
      children: [
        _AnimatedScore(value: value, color: color, label: label),
      ],
    ),
  );
}

// ─────────────────────────────────────────────
//  Main Screen
// ─────────────────────────────────────────────
class TrackProgressScreen extends StatefulWidget {
  final String studentId;
  const TrackProgressScreen({super.key, required this.studentId});

  @override
  State<TrackProgressScreen> createState() => _TrackProgressScreenState();
}

class _TrackProgressScreenState extends State<TrackProgressScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Map<int, double> _moduleScores = {};
  Map<int, String> _moduleNames = {};
  int _totalPoints = 0;
  int _todayPoints = 0;
  int _streakDays = 0;
  bool _loading = true;

  bool _showBubbles = false;
  bool _showLevelUp = false;

  static int _lastSeenTotalPoints = -1;
  static int _lastSeenTreeStage = -1;

  int _prevTreeStage = -1;
  int _prevTotalPoints = -1;

  Map<int, List<FlSpot>> _moduleChartData = {};
  Map<int, List<DateTime>> _moduleChartDates = {};
  final List<Color> _chartColors = [
    const Color(0xFF2C8FA0),
    const Color(0xFF4DB896),
    const Color(0xFFD4982E),
    const Color(0xFFE57373),
    const Color(0xFF9575CD),
  ];

  static const List<String> _treeLabels = [
    'Seed', 'Sprout', 'Sapling', 'Tree', 'Big Tree', 'Champion!'
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _prevTotalPoints = _lastSeenTotalPoints;
    _prevTreeStage = _lastSeenTreeStage;
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    final allProgress = await SupabaseService().getAllProgressRecords(widget.studentId);
    final modules = await SupabaseService().getAllModules();
    final namesMap = <int, String>{};
    for (var m in modules) {
      namesMap[m['id'] as int] = m['name'] as String;
    }

    int total = 0;
    int todayPts = 0;
    final activeDays = <String>{};

    final now = DateTime.now();
    final todayLocal = DateTime(now.year, now.month, now.day);

    for (var p in allProgress) {
      final score = p['score'] as int;
      final dateStr = p['date'] as String?;
      if (dateStr != null) {
        final recordLocal = DateTime.parse(dateStr).toLocal();
        final recordDay = DateTime(recordLocal.year, recordLocal.month, recordLocal.day);
        final dateKey = '${recordDay.year}-${recordDay.month}-${recordDay.day}';
        activeDays.add(dateKey);
        if (recordDay == todayLocal) {
          todayPts += score;
        }
      }
      total += score;
    }

    final latestScores = await SupabaseService().getModuleAvgScores(widget.studentId);

    int streak = 0;
    DateTime check = todayLocal;
    final todayKey = '${todayLocal.year}-${todayLocal.month}-${todayLocal.day}';
    if (!activeDays.contains(todayKey)) {
      check = check.subtract(const Duration(days: 1));
    }
    while (activeDays.contains('${check.year}-${check.month}-${check.day}')) {
      streak++;
      check = check.subtract(const Duration(days: 1));
    }

    int newStage;
    if (total >= 800) {
      newStage = 5;
    } else if (total >= 500) {
      newStage = 4;
    } else if (total >= 300) {
      newStage = 3;
    } else if (total >= 150) {
      newStage = 2;
    } else if (total >= 50) {
      newStage = 1;
    } else {
      newStage = 0;
    }

    final chartData = <int, List<FlSpot>>{};
    final chartDates = <int, List<DateTime>>{};
    final quizOnly = allProgress.where((p) => (p['score'] as int) != 10).toList();
    quizOnly.sort((a, b) => (a['date'] as String).compareTo(b['date'] as String));
    for (var p in quizOnly) {
      final modId = p['module_id'] as int;
      final score = (p['score'] as int).toDouble();
      final date = DateTime.parse(p['date'] as String).toLocal();
      chartData.putIfAbsent(modId, () => []);
      chartDates.putIfAbsent(modId, () => []);
      final idx = chartData[modId]!.length.toDouble();
      chartData[modId]!.add(FlSpot(idx, score));
      chartDates[modId]!.add(date);
    }

    if (!mounted) return;

    final gainedNewPoints = _prevTotalPoints != -1 && total > _prevTotalPoints;
    final leveledUp = _prevTreeStage != -1 && newStage > _prevTreeStage;

    setState(() {
      _moduleScores = latestScores;
      _moduleNames = namesMap;
      _totalPoints = total;
      _todayPoints = todayPts;
      _streakDays = streak;
      _moduleChartData = chartData;
      _moduleChartDates = chartDates;
      _loading = false;
      _prevTreeStage = newStage;
      _prevTotalPoints = total;
      if (gainedNewPoints) _showBubbles = true;
      if (leveledUp) _showLevelUp = true;
    });

    _lastSeenTotalPoints = total;
    _lastSeenTreeStage = newStage;
  }

  int get _treeStage {
    if (_totalPoints >= 800) return 5;
    if (_totalPoints >= 500) return 4;
    if (_totalPoints >= 300) return 3;
    if (_totalPoints >= 150) return 2;
    if (_totalPoints >= 50) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text(
          'My Progress',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        backgroundColor: const Color(0xFF4DB896),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [Tab(text: 'Overview'), Tab(text: 'My Tree')],
        ),
      ),
      body: Stack(
        children: [
          _loading
              ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF4DB896)))
              : TabBarView(
            controller: _tabController,
            children: [_buildOverview(), _buildTree()],
          ),
          // ✅ FIXED: overlay now uses Positioned.fill internally
          if (_showBubbles)
            _BubbleOverlay(
              onDone: () => setState(() => _showBubbles = false),
            ),
          if (_showLevelUp)
            _LevelUpOverlay(
              label: _treeLabels[_treeStage],
              onDone: () => setState(() => _showLevelUp = false),
            ),
        ],
      ),
    );
  }

  Widget _buildOverview() {
    return RefreshIndicator(
      color: const Color(0xFF4DB896),
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: _statCard(
                  label: 'Total Points',
                  value: _totalPoints,
                  color: const Color(0xFF2C8FA0),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _statCard(
                  label: 'Today',
                  value: _todayPoints,
                  color: const Color(0xFF4DB896),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _statCard(
                  label: 'Streak',
                  value: _streakDays,
                  color: const Color(0xFFD4982E),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4DB896).withValues(alpha: 25 / 255),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(
                        _treeLabels[_treeStage],
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF4DB896),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tree Stage',
                        style:
                        TextStyle(color: Color(0xFF5E8F9A), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          const Text(
            'Score per module',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0D4A56)),
          ),
          const SizedBox(height: 12),
          if (_moduleScores.isEmpty)
            const Center(
              child: Text(
                'No progress yet — start learning!',
                style: TextStyle(color: Color(0xFF5E8F9A)),
              ),
            )
          else
            ..._moduleScores.entries.map((e) {
              final bool good = e.value >= 60;
              final name = _moduleNames[e.key] ?? 'Module ${e.key}';
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2C8FA0).withValues(alpha: 10 / 255),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    )
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0D4A56)),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: good
                                ? const Color(0xFF4DB896)
                                .withValues(alpha: 30 / 255)
                                : const Color(0xFFD4982E)
                                .withValues(alpha: 30 / 255),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            '${e.value.toInt()}%',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: good
                                  ? const Color(0xFF3A9E82)
                                  : const Color(0xFFB8832A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _GlowProgressBar(
                      value: (e.value / 100).clamp(0.0, 1.0),
                      color: good
                          ? const Color(0xFF4DB896)
                          : const Color(0xFFD4982E),
                      height: 8,
                    ),
                  ],
                ),
              );
            }),

          if (_moduleChartData.isNotEmpty) ...[
            const SizedBox(height: 24),
            _buildStudentChart(),
          ],
        ],
      ),
    );
  }

  Widget _buildStudentChart() {
    final moduleIds = _moduleChartData.keys.toList();
    final maxAttempts = _moduleChartData.values
        .map((s) => s.length)
        .fold(0, (a, b) => a > b ? a : b);
    final maxX = (maxAttempts - 1).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('📈', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            const Text(
              'My Quiz Journey',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0D4A56)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'See how much you\'ve improved!',
          style: TextStyle(fontSize: 12, color: Color(0xFF5E8F9A)),
        ),
        const SizedBox(height: 10),

        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: moduleIds.asMap().entries.map((entry) {
            final modId = entry.value;
            final color = _chartColors[entry.key % _chartColors.length];
            final name = _moduleNames[modId] ?? 'Module $modId';
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: color.withAlpha(30),
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: color.withAlpha(80)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                      width: 8,
                      height: 8,
                      decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text(name,
                      style: TextStyle(
                          fontSize: 11,
                          color: color,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),

        Container(
          height: 200,
          padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: const Color(0xFF4DB896).withAlpha(20),
                  blurRadius: 12,
                  offset: const Offset(0, 4))
            ],
          ),
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: 100,
              minX: 0,
              maxX: maxX < 1 ? 1 : maxX,
              gridData: FlGridData(
                show: true,
                horizontalInterval: 25,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: const Color(0xFF4DB896).withAlpha(25),
                  strokeWidth: 1,
                ),
                drawVerticalLine: false,
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 25,
                    reservedSize: 36,
                    getTitlesWidget: (val, _) {
                      if (val == 0) return const Text('0%', style: TextStyle(fontSize: 9, color: Color(0xFF5E8F9A)));
                      if (val == 25) return const Text('25%', style: TextStyle(fontSize: 9, color: Color(0xFF5E8F9A)));
                      if (val == 50) return const Text('50%', style: TextStyle(fontSize: 9, color: Color(0xFF5E8F9A)));
                      if (val == 75) return const Text('75%', style: TextStyle(fontSize: 9, color: Color(0xFF5E8F9A)));
                      if (val == 100) return const Text('100%', style: TextStyle(fontSize: 9, color: Color(0xFF4DB896), fontWeight: FontWeight.bold));
                      return const Text('');
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      for (var modId in moduleIds) {
                        final dates = _moduleChartDates[modId]!;
                        if (idx < dates.length) {
                          final d = dates[idx];
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('${d.day}/${d.month}',
                                style: const TextStyle(
                                    fontSize: 9,
                                    color: Color(0xFF5E8F9A))),
                          );
                        }
                      }
                      return const Text('');
                    },
                  ),
                ),
                rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false)),
              ),
              lineBarsData: moduleIds.asMap().entries.map((entry) {
                final modId = entry.value;
                final color = _chartColors[entry.key % _chartColors.length];
                final spots = _moduleChartData[modId]!;
                final isSingle = spots.length == 1;
                final renderSpots = isSingle
                    ? [spots.first, FlSpot(maxX < 1 ? 1 : maxX, spots.first.y)]
                    : spots;

                return LineChartBarData(
                  spots: renderSpots,
                  isCurved: spots.length > 2,
                  color: color,
                  barWidth: isSingle ? 2 : 3,
                  dashArray: isSingle ? [6, 4] : null,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, _, __, ___) {
                      if (isSingle && spot.x != 0) {
                        return FlDotCirclePainter(
                          radius: 0,
                          color: Colors.transparent,
                          strokeWidth: 0,
                          strokeColor: Colors.transparent,
                        );
                      }
                      return FlDotCirclePainter(
                        radius: isSingle ? 6 : 5,
                        color: color,
                        strokeWidth: 2.5,
                        strokeColor: Colors.white,
                      );
                    },
                  ),
                  belowBarData: BarAreaData(
                    show: !isSingle,
                    color: color.withAlpha(25),
                  ),
                );
              }).toList(),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipItems: (spots) => spots.map((s) {
                    final emoji = s.y >= 80 ? '🌟' : s.y >= 60 ? '👍' : '💪';
                    return LineTooltipItem(
                      '$emoji ${s.y.toInt()}%',
                      const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildChartMotivation(),
      ],
    );
  }

  Widget _buildChartMotivation() {
    bool anyImproving = false;
    bool anyMastered = false;
    for (var entry in _moduleChartData.entries) {
      final spots = entry.value;
      if (spots.length >= 2 && spots.last.y > spots.first.y) anyImproving = true;
      if (_moduleScores[entry.key] != null && _moduleScores[entry.key]! >= 70) anyMastered = true;
    }

    String msg;
    String emoji;
    if (anyMastered) {
      msg = 'You mastered a module! Amazing work!';
      emoji = '🏆';
    } else if (anyImproving) {
      msg = 'You are getting better! Keep going!';
      emoji = '📈';
    } else {
      msg = 'Every quiz makes you smarter!';
      emoji = '🌱';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF4DB896).withAlpha(20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF4DB896).withAlpha(50)),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(msg,
                style: const TextStyle(
                    color: Color(0xFF3A9E82),
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildTree() {
    const dailyTarget = 50;
    final dailyProgress = (_todayPoints / dailyTarget).clamp(0.0, 1.0);
    final todayDone = _todayPoints >= dailyTarget;

    return RefreshIndicator(
      color: const Color(0xFF4DB896),
      onRefresh: _loadAll,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF4DB896).withValues(alpha: 30 / 255),
                      blurRadius: 20,
                      offset: const Offset(0, 8))
                ],
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 260,
                    child: _AnimatedTree(
                      stage: _treeStage,
                      leveledUp: _showLevelUp,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _treeLabels[_treeStage],
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0D4A56),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$_streakDays day streak 🔥',
                    style:
                    const TextStyle(color: Color(0xFF5E8F9A), fontSize: 14),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Today\'s Goal',
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0D4A56))),
                      Text('$_todayPoints / $dailyTarget pts',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: todayDone
                                  ? const Color(0xFF4DB896)
                                  : const Color(0xFF2C8FA0))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _GlowProgressBar(
                    value: dailyProgress,
                    color: todayDone
                        ? const Color(0xFF4DB896)
                        : const Color(0xFF2C8FA0),
                    height: 12,
                  ),
                  if (todayDone) ...[
                    const SizedBox(height: 14),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_box,
                            color: Color(0xFF4DB896), size: 18),
                        SizedBox(width: 6),
                        Text('Goal complete! Your tree grew today!',
                            style: TextStyle(
                                color: Color(0xFF4DB896),
                                fontWeight: FontWeight.bold,
                                fontSize: 13)),
                      ],
                    )
                  ]
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF4DB896),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'How to grow your tree 🌳',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  _buildInfoRow('📖 Read flashcards', '+10 pts per card'),
                  const SizedBox(height: 12),
                  _buildInfoRow('📝 Complete a quiz', '+score% pts'),
                  const SizedBox(height: 12),
                  _buildInfoRow('🎯 Daily goal: 50 pts', 'tree grows 1 stage'),
                  const SizedBox(height: 12),
                  _buildInfoRow('🔥 Keep your streak!', 'come back every day'),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String title, String badgeText) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(
            badgeText,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600),
          ),
        )
      ],
    );
  }
}