import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../domain/models/telemetry_model.dart';

class AnimatedMarkerLayer extends StatefulWidget {
  final Stream<TelemetryModel> telemetryStream;
  final LatLng initialPosition;

  const AnimatedMarkerLayer({
    super.key,
    required this.telemetryStream,
    required this.initialPosition,
  });

  @override
  State<AnimatedMarkerLayer> createState() => _AnimatedMarkerLayerState();
}

class _AnimatedMarkerLayerState extends State<AnimatedMarkerLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late LatLng _startPosition;
  late LatLng _endPosition;
  StreamSubscription<TelemetryModel>? _subscription;

  @override
  void initState() {
    super.initState();
    _startPosition = widget.initialPosition;
    _endPosition = widget.initialPosition;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );

    _subscription = widget.telemetryStream.listen((model) {
      if (!mounted) return;

      final newPoint = LatLng(model.latitude, model.longitude);

      final double t = _controller.value;
      final currentLat =
          _startPosition.latitude + (_endPosition.latitude - _startPosition.latitude) * t;
      final currentLng =
          _startPosition.longitude + (_endPosition.longitude - _startPosition.longitude) * t;

      setState(() {
        _startPosition = LatLng(currentLat, currentLng);
        _endPosition = newPoint;
      });

      _controller.forward(from: 0.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double t = _controller.value;
        final lat =
            _startPosition.latitude + (_endPosition.latitude - _startPosition.latitude) * t;
        final lng =
            _startPosition.longitude + (_endPosition.longitude - _startPosition.longitude) * t;
        final currentPos = LatLng(lat, lng);

        return MarkerLayer(
          markers: [
            Marker(
              point: currentPos,
              width: 48,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFFFCC00).withValues(alpha: 0.3 + (1.0 - t) * 0.4),
                    ),
                  ),
                  const Icon(
                    Icons.local_shipping,
                    color: Color(0xFFFFCC00),
                    size: 32,
                    shadows: [
                      Shadow(
                        color: Colors.black45,
                        offset: Offset(0, 2),
                        blurRadius: 4,
                      )
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _controller.dispose();
    super.dispose();
  }
}
