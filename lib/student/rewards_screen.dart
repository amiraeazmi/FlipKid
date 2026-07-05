import 'dart:math';
import 'package:flutter/material.dart';
import '../common/supabase_service.dart';

// ─────────────────────────────────────────────
//  Interactive Bubble Model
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
//  Interactive Bubble Overlay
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
    Color(0x99C7CEEA),
    Color(0x99FFE5D9),
  ];

  @override
  void initState() {
    super.initState();
    _spawnBubbles();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )
      ..addListener(_tick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          widget.onDone();
        }
      })
      ..forward();
  }

  void _spawnBubbles() {
    for (int i = 0; i < 20; i++) {
      _bubbles.add(_Bubble(
        x: _rng.nextDouble(),
        y: 1.0 + _rng.nextDouble() * 0.5,
        vx: (_rng.nextDouble() - 0.5) * 0.003,
        vy: -0.0015 - _rng.nextDouble() * 0.003,
        radius: 18 + _rng.nextDouble() * 28,
        opacity: 0.5 + _rng.nextDouble() * 0.4,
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

      if (b.isPopping) {
        final p = b.popProgress;
        final eased = 1 - pow(1 - p, 2);
        radius = b.radius * (1 + eased * 1.5);
        opacity = b.opacity * (1 - p * 0.95);
      }

      final bodyPaint = Paint()
        ..color = b.color.withOpacity(opacity)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, radius, bodyPaint);

      if (!b.isPopping || b.popProgress < 0.6) {
        final shinePaint = Paint()
          ..color = Colors.white.withOpacity(0.4 * (1 - b.popProgress))
          ..style = PaintingStyle.fill;
        canvas.drawCircle(
          Offset(center.dx - radius * 0.35, center.dy - radius * 0.35),
          radius * 0.2,
          shinePaint,
        );
      }

      final borderPaint = Paint()
        ..color = Colors.white.withOpacity(0.5 * (1 - b.popProgress))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * (1 - b.popProgress * 0.6);
      canvas.drawCircle(center, radius, borderPaint);

      if (b.isPopping && b.popProgress > 0.15) {
        final p = b.popProgress;
        final sparkleSize = 4 + p * 10;
        final sparkleAlpha = (1 - p) * 0.8;
        final sparklePaint = Paint()
          ..color = Colors.white.withOpacity(sparkleAlpha)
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
//  Simple Floating Petals
// ─────────────────────────────────────────────
class _FloatingPetalsOverlay extends StatefulWidget {
  const _FloatingPetalsOverlay();

  @override
  State<_FloatingPetalsOverlay> createState() => _FloatingPetalsOverlayState();
}

class _FloatingPetalsOverlayState extends State<_FloatingPetalsOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  final List<_Petal> _petals = [];
  final _rng = Random();

  @override
  void initState() {
    super.initState();
    _spawnPetals();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..addListener(_tick)..repeat();
  }

  void _spawnPetals() {
    for (int i = 0; i < 10; i++) {
      _petals.add(_Petal(
        x: _rng.nextDouble(),
        y: _rng.nextDouble(),
        size: 14 + _rng.nextDouble() * 12,
        speed: 0.002 + _rng.nextDouble() * 0.003,
        wobble: _rng.nextDouble() * 10,
        opacity: 0.6 + _rng.nextDouble() * 0.3,
        rotation: _rng.nextDouble() * 6.28,
        rotSpeed: (_rng.nextDouble() - 0.5) * 0.02,
        type: _rng.nextInt(3),
      ));
    }
  }

  void _tick() {
    if (!mounted) return;
    setState(() {
      for (final p in _petals) {
        p.y += p.speed;
        p.x += sin(p.wobble) * 0.004;
        p.wobble += 0.025;
        p.rotation += p.rotSpeed;
        if (p.y > 1.3) {
          p.y = -0.1;
          p.x = _rng.nextDouble();
          p.type = _rng.nextInt(3);
        }
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;

    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          children: _petals.map((p) {
            final emojis = ['🌸', '🌺', '🌷'];
            return Positioned(
              left: (p.x * screenSize.width) - p.size / 2,
              top: (p.y * screenSize.height) - p.size / 2,
              child: Transform.rotate(
                angle: p.rotation,
                child: Opacity(
                  opacity: p.opacity * (1 - p.y * 0.2),
                  child: Text(
                    emojis[p.type % emojis.length],
                    style: TextStyle(fontSize: p.size),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _Petal {
  double x, y, size, speed, wobble, opacity, rotation, rotSpeed;
  int type;
  _Petal({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.wobble,
    required this.opacity,
    required this.rotation,
    required this.rotSpeed,
    required this.type,
  });
}

// ─────────────────────────────────────────────
//  Rewards Screen — FIXED (button now works)
// ─────────────────────────────────────────────

class RewardsScreen extends StatefulWidget {
  final String studentId;
  const RewardsScreen({super.key, required this.studentId});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  late Future<int> _pointsFuture;
  bool _showBubbles = false;
  bool _showPetals = false;
  bool _showButton = true;

  // ✅ NEW: prevents the celebration from re-triggering on every rebuild,
  // which was what left the bubble overlay stuck on top of the button
  // (swallowing all taps meant for "Back to Flashcards").
  bool _celebrationTriggered = false;

  @override
  void initState() {
    super.initState();
    _pointsFuture = SupabaseService().getTotalPoints(widget.studentId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F5),
      appBar: AppBar(
        title: const Text(
          'My Rewards',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        backgroundColor: const Color(0xFF4DB896),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        automaticallyImplyLeading: true,
      ),
      body: FutureBuilder<int>(
        future: _pointsFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF4DB896)),
            );
          }

          int points = snapshot.data!;
          bool isFullyBloomed = points >= 100;

          // ✅ Show bubbles ONCE when fully bloomed, hide after 5 seconds
          if (isFullyBloomed && !_celebrationTriggered) {
            _celebrationTriggered = true; // guard so this never fires again
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              setState(() {
                _showBubbles = true;
                _showPetals = true;
                _showButton = false;
              });

              Future.delayed(const Duration(seconds: 5), () {
                if (mounted) {
                  setState(() {
                    _showBubbles = false;
                    _showPetals = false;
                    _showButton = true;
                  });
                }
              });
            });
          }

          double barProgress = (points % 20) / 20;

          String celebrationMessage = points >= 100
              ? '🎉 Your tree has bloomed beautifully!'
              : 'Keep going to bloom your tree! 🌱';
          String emoji = points >= 100 ? '🌸' : '🌱';

          return Stack(
            children: [
              // ── Content ──
              SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const SizedBox(height: 16),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF4DB896).withOpacity(0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          )
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            emoji,
                            style: const TextStyle(fontSize: 56),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            points >= 100 ? 'Fully Bloomed! 🎉' : 'Growing... 🌱',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0D4A56),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            celebrationMessage,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF5E8F9A),
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4DB896), Color(0xFF3A9E82)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '$points / 100 Total Points',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: points >= 100 ? 1.0 : barProgress,
                              backgroundColor: Colors.white.withOpacity(0.6),
                              color: Colors.white,
                              minHeight: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            points >= 100
                                ? '✨ Amazing work! ✨'
                                : 'Complete quizzes to grow your tree 🌱',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    // ✅ Back Button — only visible when bubbles are gone
                    if (_showButton)
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF3A9E82),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: const Color(0xFF4DB896).withOpacity(0.4),
                              ),
                            ),
                            elevation: 2,
                          ),
                          child: const Text(
                            'Back to Flashcards',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),

              // ── Bubbles overlay — ONLY VISIBLE when _showBubbles is true ──
              if (_showBubbles)
                _BubbleOverlay(
                  onDone: () {
                    if (mounted) {
                      setState(() {
                        _showBubbles = false;
                        _showPetals = false;
                        _showButton = true;
                      });
                    }
                  },
                ),
              if (_showPetals && _showBubbles)
                const _FloatingPetalsOverlay(),
            ],
          );
        },
      ),
    );
  }
}