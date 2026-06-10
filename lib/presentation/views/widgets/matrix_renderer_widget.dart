import 'package:flutter/material.dart';
import 'dart:typed_data';
import '../../../domain/models/telemetry_model.dart';

class MatrixRendererWidget extends StatelessWidget {
  final Stream<TelemetryModel> telemetryStream;

  const MatrixRendererWidget({
    super.key,
    required this.telemetryStream,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<TelemetryModel>(
      stream: telemetryStream,
      builder: (context, snapshot) {
        final Uint8List data = snapshot.hasData
            ? snapshot.data!.videoChunk
            : Uint8List(48);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
              key: const ValueKey('matrix-header'),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'TELEMETRY VIDEO MATRIX (48-BYTE STREAM)',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Text(
                    snapshot.hasData ? 'RECEIVING: 1 PKT/S' : 'AWAITING PULSE...',
                    style: TextStyle(
                      color: snapshot.hasData ? const Color(0xFF00FFCC) : Colors.redAccent,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RepaintBoundary(
                key: const ValueKey('matrix-repaint-boundary'),
                child: CustomPaint(
                  painter: MatrixPainter(data: data),
                  child: Container(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class MatrixPainter extends CustomPainter {
  final Uint8List data;
  static const int cols = 8;
  static const int rows = 6;

  MatrixPainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    final double cellWidth = size.width / cols;
    final double cellHeight = size.height / rows;
    
    final Paint fillPaint = Paint()..style = PaintingStyle.fill;
    final Paint borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final int index = r * cols + c;
        final int val = index < data.length ? data[index] : 0;

        final double opacity = 0.15 + (val / 255.0) * 0.85;
        final double lightness = 0.3 + (val / 255.0) * 0.4;
        
        final color = HSLColor.fromAHSL(
          opacity, 
          150.0,
          1.0, 
          lightness,
        ).toColor();

        final Rect rect = Rect.fromLTWH(
          c * cellWidth,
          r * cellHeight,
          cellWidth,
          cellHeight,
        );

        fillPaint.color = color;
        canvas.drawRect(rect, fillPaint);

        borderPaint.color = HSLColor.fromAHSL(
          0.3, 
          150.0, 
          1.0, 
          0.5,
        ).toColor();
        canvas.drawRect(rect.deflate(0.5), borderPaint);

        if (cellWidth > 35 && cellHeight > 20) {
          final textPainter = TextPainter(
            text: TextSpan(
              text: val.toRadixString(16).padLeft(2, '0').toUpperCase(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.2 + (val / 255.0) * 0.6),
                fontSize: 10,
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
              ),
            ),
            textDirection: TextDirection.ltr,
          );
          
          textPainter.layout();
          textPainter.paint(
            canvas,
            Offset(
              c * cellWidth + (cellWidth - textPainter.width) / 2,
              r * cellHeight + (cellHeight - textPainter.height) / 2,
            ),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant MatrixPainter oldDelegate) {
    if (data.length != oldDelegate.data.length) return true;
    for (int i = 0; i < data.length; i++) {
      if (data[i] != oldDelegate.data[i]) return true;
    }
    return false;
  }
}
