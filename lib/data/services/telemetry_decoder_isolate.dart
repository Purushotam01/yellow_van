import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import '../../domain/models/telemetry_model.dart';

class TelemetryDecoderIsolate {
  Isolate? _isolate;
  ReceivePort? _receivePort;
  SendPort? _sendPort;
  
  final StreamController<TelemetryModel> _outputStreamController = 
      StreamController<TelemetryModel>.broadcast();

  Stream<TelemetryModel> get telemetryStream => _outputStreamController.stream;

  Future<void> start() async {
    if (_isolate != null) return;

    _receivePort = ReceivePort();
    
    _isolate = await Isolate.spawn(
      _isolateEntryPoint,
      _receivePort!.sendPort,
      debugName: 'TelemetryDecoderWorker',
    );

    final Completer<void> initCompleter = Completer<void>();
    
    _receivePort!.listen((message) {
      if (message is SendPort) {
        _sendPort = message;
        initCompleter.complete();
      } else if (message is Map<String, dynamic>) {
        final double lat = message['lat'] as double;
        final double lng = message['lng'] as double;
        final Uint8List chunk = message['chunk'] as Uint8List;
        
        final model = TelemetryModel(
          latitude: lat,
          longitude: lng,
          videoChunk: chunk,
        );
        _outputStreamController.add(model);
      }
    });

    await initCompleter.future;
  }

  void decode(Uint8List rawBytes) {
    if (_sendPort != null) {
      _sendPort!.send(rawBytes);
    }
  }

  void dispose() {
    _sendPort = null;
    _receivePort?.close();
    _receivePort = null;
    _isolate?.kill(priority: Isolate.beforeNextEvent);
    _isolate = null;
    _outputStreamController.close();
  }

  static void _isolateEntryPoint(SendPort mainSendPort) {
    final ReceivePort isolateReceivePort = ReceivePort();
    
    mainSendPort.send(isolateReceivePort.sendPort);

    isolateReceivePort.listen((message) {
      if (message is Uint8List) {
        try {
          final byteData = ByteData.sublistView(message);
          final double lat = byteData.getFloat64(0, Endian.big);
          final double lng = byteData.getFloat64(8, Endian.big);
          final Uint8List chunk = Uint8List.sublistView(message, 16, 64);

          mainSendPort.send({
            'lat': lat,
            'lng': lng,
            'chunk': chunk,
          });
        } catch (e) {
          print('Error in decoding isolate: $e');
        }
      }
    });
  }
}
