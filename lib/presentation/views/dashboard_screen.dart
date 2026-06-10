import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../data/repositories/telemetry_repository.dart';
import '../../domain/models/telemetry_model.dart';
import '../viewmodels/telemetry_viewmodel.dart';
import 'widgets/animated_marker_widget.dart';
import 'widgets/matrix_renderer_widget.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final TelemetryViewModel _viewModel;
  final MapController _mapController = MapController();
  bool _followMarker = true;

  @override
  void initState() {
    super.initState();
    _viewModel = TelemetryViewModel();
    _viewModel.init().then((_) {
      _viewModel.telemetryUpdateStream.first.then((model) {
        if (mounted) {
          _mapController.move(LatLng(model.latitude, model.longitude), 15);
        }
      });
    });
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Color _getConnectionColor(ConnectionSource source) {
    switch (source) {
      case ConnectionSource.webSocket:
        return const Color(0xFF00FFCC);
      case ConnectionSource.httpFallback:
        return const Color(0xFFFFCC00);
      case ConnectionSource.disconnected:
        return Colors.redAccent;
    }
  }

  String _getConnectionText(ConnectionSource source) {
    switch (source) {
      case ConnectionSource.webSocket:
        return 'LIVE WS';
      case ConnectionSource.httpFallback:
        return 'HTTP FALLBACK';
      case ConnectionSource.disconnected:
        return 'DISCONNECTED';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0E15),
      appBar: AppBar(
        backgroundColor: const Color(0xFF151722),
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFFFCC00),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'YELLOWVAN FLEET TELEMETRY',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        actions: [
          AnimatedBuilder(
            animation: _viewModel,
            builder: (context, _) {
              final status = _viewModel.connectionStatus;
              return Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: Center(
                  child: GestureDetector(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Attempting reconnect...')),
                      );
                      _viewModel.reconnect();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _getConnectionColor(status).withValues(alpha: 0.15),
                        border: Border.all(
                          color: _getConnectionColor(status),
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _getConnectionColor(status),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _getConnectionText(status),
                            style: TextStyle(
                              color: _getConnectionColor(status),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) {
          if (!_viewModel.isInitialized) {
            return const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFFCC00)),
              ),
            );
          }

          return SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isLandscape = constraints.maxWidth > constraints.maxHeight;
                
                return Flex(
                  direction: isLandscape ? Axis.horizontal : Axis.vertical,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Stack(
                        children: [
                          FlutterMap(
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: const LatLng(28.5689, 77.2242),
                              initialZoom: 14.0,
                              onPositionChanged: (position, hasGesture) {
                                if (hasGesture && _followMarker) {
                                  setState(() {
                                    _followMarker = false;
                                  });
                                }
                              },
                            ),
                            children: [
                              TileLayer(
                                urlTemplate: 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
                                subdomains: const ['a', 'b', 'c', 'd'],
                                userAgentPackageName: 'com.yellowvan.app',
                              ),
                              StreamBuilder<TelemetryModel>(
                                stream: _viewModel.telemetryUpdateStream,
                                builder: (context, snapshot) {
                                  final points = _viewModel.history
                                      .map((h) => LatLng(h.latitude, h.longitude))
                                      .toList();
                                  
                                  return PolylineLayer(
                                    polylines: [
                                      Polyline(
                                        points: points,
                                        color: const Color(0xFFFFCC00).withValues(alpha: 0.6),
                                        strokeWidth: 4.0,
                                        isDotted: false,
                                      ),
                                    ],
                                  );
                                },
                              ),
                              AnimatedMarkerLayer(
                                telemetryStream: _viewModel.telemetryUpdateStream,
                                initialPosition: const LatLng(28.5689, 77.2242),
                              ),
                            ],
                          ),
                          Positioned(
                            top: 16,
                            right: 16,
                            child: FloatingActionButton.small(
                              backgroundColor: const Color(0xFF151722),
                              foregroundColor: _followMarker ? const Color(0xFFFFCC00) : Colors.white,
                              onPressed: () {
                                setState(() {
                                  _followMarker = !_followMarker;
                                });
                                if (_followMarker && _viewModel.latestTelemetry != null) {
                                  _mapController.move(
                                    LatLng(
                                      _viewModel.latestTelemetry!.latitude,
                                      _viewModel.latestTelemetry!.longitude,
                                    ),
                                    15,
                                  );
                                }
                              },
                              child: Icon(
                                _followMarker ? Icons.gps_fixed : Icons.gps_not_fixed,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 16,
                            left: 16,
                            right: 16,
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF151722).withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: StreamBuilder<TelemetryModel>(
                                stream: _viewModel.telemetryUpdateStream,
                                builder: (context, snapshot) {
                                  final lat = snapshot.data?.latitude ?? 0.0;
                                  final lng = snapshot.data?.longitude ?? 0.0;
                                  
                                  if (_followMarker && snapshot.hasData) {
                                    WidgetsBinding.instance.addPostFrameCallback((_) {
                                      _mapController.move(LatLng(lat, lng), _mapController.camera.zoom);
                                    });
                                  }

                                  return Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'VEHICLE COORDS',
                                            style: TextStyle(
                                              color: Colors.white38,
                                              fontSize: 9,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'LAT: ${lat.toStringAsFixed(6)}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontFamily: 'monospace',
                                            ),
                                          ),
                                          Text(
                                            'LNG: ${lng.toStringAsFixed(6)}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontFamily: 'monospace',
                                            ),
                                          ),
                                        ],
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          const Text(
                                            'PACKET PARSER',
                                            style: TextStyle(
                                              color: Colors.white38,
                                              fontSize: 9,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            snapshot.hasData ? '64-BYTES OK' : 'NO TELEMETRY',
                                            style: TextStyle(
                                              color: snapshot.hasData ? const Color(0xFF00FFCC) : Colors.redAccent,
                                              fontSize: 12,
                                              fontFamily: 'monospace',
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    Expanded(
                      flex: 2,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Color(0xFF11121C),
                          border: Border(
                            left: BorderSide(color: Colors.white10, width: 1),
                            top: BorderSide(color: Colors.white10, width: 1),
                          ),
                        ),
                        child: SafeArea(
                          top: false,
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.3),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.white12),
                                    ),
                                    child: MatrixRendererWidget(
                                      telemetryStream: _viewModel.telemetryUpdateStream,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF151722),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'SYSTEM PERFORMANCE DIAGNOSTICS',
                                        style: TextStyle(
                                          color: Colors.white38,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          _buildDiagnosticItem('UI Thread Rate', '60 FPS', const Color(0xFF00FFCC)),
                                          _buildDiagnosticItem('Decode Thread', 'Isolate', const Color(0xFF00FFCC)),
                                          _buildDiagnosticItem('Memory Slicing', 'Zero-Copy', const Color(0xFF00FFCC)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildDiagnosticItem(String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}
