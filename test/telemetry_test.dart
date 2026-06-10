import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:yellow_van/domain/models/telemetry_model.dart';

void main() {
  group('TelemetryModel Slicing & Deserialization Tests', () {
    test('Should parse 64-byte payload correctly', () {
      final double targetLat = 28.568946;
      final double targetLng = 77.224227;
      final Uint8List testChunk = Uint8List.fromList(List.generate(48, (i) => i));

      final buffer = TelemetryModel.toBytes(
        latitude: targetLat,
        longitude: targetLng,
        videoChunk: testChunk,
      );

      expect(buffer.length, 64);

      final model = TelemetryModel.fromBytes(buffer);

      expect(model.latitude, closeTo(targetLat, 0.000001));
      expect(model.longitude, closeTo(targetLng, 0.000001));
      expect(model.videoChunk, equals(testChunk));
    });

    test('Should fail if payload size is less than 64 bytes', () {
      final shortBuffer = Uint8List(63);
      expect(() => TelemetryModel.fromBytes(shortBuffer), throwsArgumentError);
    });
  });
}
