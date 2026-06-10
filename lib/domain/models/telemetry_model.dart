import 'dart:typed_data';

class TelemetryModel {
  final double latitude;
  final double longitude;
  final Uint8List videoChunk;

  TelemetryModel({
    required this.latitude,
    required this.longitude,
    required this.videoChunk,
  });

  factory TelemetryModel.fromBytes(Uint8List buffer) {
    if (buffer.length < 64) {
      throw ArgumentError('Buffer must be at least 64 bytes, got ${buffer.length}');
    }

    final byteData = ByteData.sublistView(buffer);
    final double lat = byteData.getFloat64(0, Endian.big);
    final double lng = byteData.getFloat64(8, Endian.big);
    final Uint8List chunk = Uint8List.sublistView(buffer, 16, 64);

    return TelemetryModel(
      latitude: lat,
      longitude: lng,
      videoChunk: chunk,
    );
  }

  static Uint8List toBytes({
    required double latitude,
    required double longitude,
    required Uint8List videoChunk,
  }) {
    final Uint8List buffer = Uint8List(64);
    final ByteData byteData = ByteData.sublistView(buffer);

    byteData.setFloat64(0, latitude, Endian.big);
    byteData.setFloat64(8, longitude, Endian.big);

    for (int i = 0; i < 48; i++) {
      if (i < videoChunk.length) {
        buffer[16 + i] = videoChunk[i];
      }
    }

    return buffer;
  }
}
