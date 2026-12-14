import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/location_point.dart';
import '../cubit/route_tracking_cubit.dart';

class RouteMapWidget extends StatelessWidget {
  const RouteMapWidget({super.key});

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0D0D0D);
    const surface = Color(0xFF1A1A1A);
    const lime = Color(0xFFBFF205);
    const orange = Color(0xFFF28705);
    const red = Color(0xFFF23005);

    return BlocBuilder<RouteTrackingCubit, RouteTrackingState>(
      builder: (context, state) {
        final cubit = context.read<RouteTrackingCubit>();

        return Card(
          color: surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFF2A2A2A)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.route, color: lime, size: 22),
                            SizedBox(width: 8),
                            Text(
                              'Mapa de Ruta GPS',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          onPressed: () => cubit.toggleTracking(),
                          icon: Icon(
                            state.isTracking ? Icons.stop : Icons.play_arrow,
                          ),
                          label: Text(
                            state.isTracking ? 'Detener' : 'Iniciar',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: state.isTracking ? red : lime,
                            foregroundColor:
                                state.isTracking ? Colors.white : background,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.statusMessage,
                      style: TextStyle(
                        color: state.isTracking ? lime : Colors.white60,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                height: 230,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF2A2A2A)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CustomPaint(
                    painter: RoutePainter(points: state.points),
                    size: Size.infinite,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildMetric(
                      icon: Icons.straighten,
                      value: '${state.distanceKm.toStringAsFixed(2)} km',
                      label: 'DISTANCIA',
                      accent: lime,
                    ),
                    _buildMetric(
                      icon: Icons.timer_outlined,
                      value: _formatDuration(state.duration),
                      label: 'TIEMPO',
                      accent: orange,
                    ),
                    _buildMetric(
                      icon: Icons.speed,
                      value: '${state.averageSpeedKmh.toStringAsFixed(1)} km/h',
                      label: 'VELOCIDAD',
                      accent: const Color(0xFFF2CB05),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMetric({
    required IconData icon,
    required String value,
    required String label,
    required Color accent,
  }) {
    return Column(
      children: [
        Icon(icon, color: accent, size: 22),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 11,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

/// CustomPainter para dibujar la ruta en modo oscuro
class RoutePainter extends CustomPainter {
  final List<LocationPoint> points;

  RoutePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    const lime = Color(0xFFBFF205);
    const red = Color(0xFFF23005);

    if (points.isEmpty) {
      final textPainter = TextPainter(
        text: const TextSpan(
          text: 'Sin datos de recorrido aún',
          style: TextStyle(color: Colors.white38, fontSize: 14),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(
          (size.width - textPainter.width) / 2,
          (size.height - textPainter.height) / 2,
        ),
      );
      return;
    }

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLon = points.first.longitude;
    double maxLon = points.first.longitude;

    for (final point in points) {
      if (point.latitude < minLat) minLat = point.latitude;
      if (point.latitude > maxLat) maxLat = point.latitude;
      if (point.longitude < minLon) minLon = point.longitude;
      if (point.longitude > maxLon) maxLon = point.longitude;
    }

    const padding = 24.0;
    final drawWidth = size.width - padding * 2;
    final drawHeight = size.height - padding * 2;

    Offset toPixel(LocationPoint point) {
      final latRange = maxLat - minLat;
      final lonRange = maxLon - minLon;

      final x = lonRange == 0
          ? drawWidth / 2
          : ((point.longitude - minLon) / lonRange) * drawWidth;
      final y = latRange == 0
          ? drawHeight / 2
          : ((maxLat - point.latitude) / latRange) * drawHeight;

      return Offset(x + padding, y + padding);
    }

    final linePaint = Paint()
      ..color = lime
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    path.moveTo(toPixel(points.first).dx, toPixel(points.first).dy);

    for (int i = 1; i < points.length; i++) {
      final pixel = toPixel(points[i]);
      path.lineTo(pixel.dx, pixel.dy);
    }

    canvas.drawPath(path, linePaint);

    // Punto inicio (verde lima)
    final startPaint = Paint()..color = lime;
    canvas.drawCircle(toPixel(points.first), 7, startPaint);

    // Punto final (rojo intenso)
    final endPaint = Paint()..color = red;
    canvas.drawCircle(toPixel(points.last), 7, endPaint);
  }

  @override
  bool shouldRepaint(RoutePainter oldDelegate) {
    return oldDelegate.points != points;
  }
}