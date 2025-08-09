import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

void main() => runApp(const Game());

class Game extends StatelessWidget {
  const Game({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: Scaffold(body: AeroHockeyGame()));
  }
}

enum ScoreEvent { player1Score, player2Score, none }

class AeroHockeyGame extends StatefulWidget {
  const AeroHockeyGame({super.key});

  @override
  State<AeroHockeyGame> createState() => _AeroHockeyGameState();
}

class _AeroHockeyGameState extends State<AeroHockeyGame>
    with SingleTickerProviderStateMixin {
  late Ticker _ticker;
  late Particle particle;
  late ParticleController particleController;

  int player1Score = 0;
  int player2Score = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final canvasSize = Size(
      MediaQuery.of(context).size.width,
      MediaQuery.of(context).size.height -
          MediaQuery.of(context).padding.bottom -
          MediaQuery.of(context).padding.top,
    );
    particle = Particle(
      position: Offset(canvasSize.width / 2, canvasSize.height / 2),
      velocity: Offset(0, 0),
    );
    particleController = ParticleController(particle, canvasSize);
    _startGameLoop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _startGameLoop() {
    _ticker = createTicker((elapsed) {
      setState(() {
        final scoreEvent = particleController.update();
        _handleScoreEvent(scoreEvent);
      });
    });
    _ticker.start();
  }

  void _handleScoreEvent(ScoreEvent event) {
    switch (event) {
      case ScoreEvent.player1Score:
        player1Score++;
        particleController.reset();
        break;
      case ScoreEvent.player2Score:
        player2Score++;
        particleController.reset();
        break;
      case ScoreEvent.none:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: BackgroundPainter(),
                  size: canvasSize,
                ),
              ),
              GestureDetector(
                onTapDown:
                    (details) => particleController.applyPush(
                      tapPosition: details.localPosition,
                    ),
                child: CustomPaint(
                  painter: ParticlePainter(particleController),
                  size: canvasSize,
                ),
              ),
              Positioned(
                top: canvasSize.height / 2,
                left: 20,
                child: Text(
                  'Player 1: $player1Score',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Positioned(
                top: canvasSize.height / 2,
                right: 20,
                child: Text(
                  'Player 2: $player2Score',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class BackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    // Draw center line
    paint.color = Colors.black;
    paint.strokeWidth = 0.5;
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      paint,
    );
    // Draw top gate (green)
    paint.color = Colors.green;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, 10), paint);
    // Draw bottom gate
    paint.color = Colors.red;
    canvas.drawRect(Rect.fromLTWH(0, size.height - 10, size.width, 10), paint);
  }

  @override
  bool shouldRepaint(covariant BackgroundPainter oldDelegate) {
    return false;
  }
}

class ParticlePainter extends CustomPainter {
  final ParticleController particleController;

  ParticlePainter(this.particleController);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final particle = particleController.particle;

    // Draw trail only if particle has non-zero velocity
    if (particle.velocity.distance > 0) {
      for (int i = 0; i < particle.trail.length; i++) {
        final opacity = (i + 1) / particle.trail.length * 0.3;
        paint.color = particleController.getColor().withValues(alpha: opacity);

        canvas.drawCircle(
          particle.trail[i],
          Particle.radius * (i + 1) / particle.trail.length,
          paint,
        );
      }
    }

    // Draw main particle
    drawCircleParticle(canvas, paint, particle);
  }

  void drawCircleParticle(Canvas canvas, Paint paint, Particle particle) {
    paint.color = particleController.getColor();
    canvas.drawCircle(particle.position, Particle.radius, paint);
  }

  /// Always repaints since particle position and trail change every frame
  @override
  bool shouldRepaint(covariant ParticlePainter oldDelegate) {
    return true;
  }
}

/// Physics controller for particle calculations
class ParticleController {
  final Particle particle;
  final Size canvasSize;

  ParticleController(this.particle, this.canvasSize);

  ScoreEvent update() {
    // Update position
    particle.position += particle.velocity;

    // Cap speed to prevent particle from moving too fast
    if (particle.velocity.distance > Particle.maxSpeed) {
      particle.velocity =
          particle.velocity / particle.velocity.distance * Particle.maxSpeed;
    }

    // Add current position to trail list
    particle.trail.add(particle.position);
    if (particle.trail.length > Particle.maxTrailLength) {
      particle.trail.removeAt(0);
    }

    // Check if particle touches top or bottom of screen
    if (particle.position.dy <= 0) {
      return ScoreEvent.player1Score;
    } else if (particle.position.dy >= canvasSize.height) {
      return ScoreEvent.player2Score;
    }

    // if particle touches side edges it bounce off damping
    if (particle.position.dx < Particle.radius ||
        particle.position.dx > canvasSize.width - Particle.radius) {
      particle.velocity = Offset(
        -particle.velocity.dx * Particle.dampingFactor,
        particle.velocity.dy,
      );
      particle.position = Offset(
        particle.position.dx.clamp(
          Particle.radius,
          canvasSize.width - Particle.radius,
        ),
        particle.position.dy,
      );
    }

    return ScoreEvent.none;
  }

  /// Returns particle color based on speed
  Color getColor() {
    final speed = particle.velocity.distance / Particle.maxSpeed;
    final color = Color.lerp(
      Particle.steadyColor,
      Particle.maxSpeedColor,
      speed.clamp(0, 1),
    );
    return color ?? Particle.steadyColor;
  }

  /// Applies push force to particle based on tap position
  void applyPush({
    required Offset tapPosition,
    double interactionRadius = 100.0,
    double pushStrength = 20.0,
  }) {
    final distance = (particle.position - tapPosition).distance;
    if (distance < interactionRadius) {
      final direction = (particle.position - tapPosition) / distance;
      particle.velocity = direction * pushStrength;
    }
  }

  /// Resets particle to center with zero velocity
  void reset() {
    particle.position = Offset(canvasSize.width / 2, canvasSize.height / 2);
    particle.velocity = Offset(0, 0);
    particle.trail.clear();
  }
}

/// Particle data model
class Particle {
  /// Current position on canvas
  Offset position;

  /// Current velocity vector
  Offset velocity;

  /// Previous positions for trail effect
  List<Offset> trail = [];

  /// Particle radius
  static const double radius = 15;

  /// Maximum speed limit
  static const double maxSpeed = 7.0;

  /// Damping factor for wall collisions
  static const double dampingFactor = 0.7;

  /// Maximum trail points
  static const int maxTrailLength = 10;

  /// Color when particle is steady
  static const Color steadyColor = Colors.purple;

  /// Color when particle is at max speed
  static const Color maxSpeedColor = Colors.blue;

  Particle({required this.position, required this.velocity});
}
