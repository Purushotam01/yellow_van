import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../domain/models/telemetry_model.dart';
import '../services/telemetry_decoder_isolate.dart';

enum ConnectionSource { webSocket, httpFallback, disconnected }

class TelemetryRepository {
  static const String wsUrl = 'ws://13.200.215.102/anon-api/ws/fleet-stream';
  static const String httpUrl = 'http://13.200.215.102/anon-api/test/task/random-map-data';

  final TelemetryDecoderIsolate _decoderIsolate = TelemetryDecoderIsolate();
  
  WebSocketChannel? _wsChannel;
  StreamSubscription? _wsSubscription;
  Timer? _fallbackTimer;
  
  final StreamController<ConnectionSource> _sourceController = 
      StreamController<ConnectionSource>.broadcast();
  
  Stream<ConnectionSource> get connectionSourceStream => _sourceController.stream;
  Stream<TelemetryModel> get telemetryStream => _decoderIsolate.telemetryStream;

  ConnectionSource _currentSource = ConnectionSource.disconnected;
  ConnectionSource get currentSource => _currentSource;

  Future<void> initialize() async {
    await _decoderIsolate.start();
    _connect();
  }

  void _setSource(ConnectionSource source) {
    _currentSource = source;
    _sourceController.add(source);
  }

  void _connect() {
    _cleanupWs();
    _cleanupFallback();
    
    _setSource(ConnectionSource.disconnected);

    try {
      final uri = Uri.parse(wsUrl);
      _wsChannel = WebSocketChannel.connect(uri);
      
      _wsSubscription = _wsChannel!.stream.listen(
        (data) {
          if (_currentSource != ConnectionSource.webSocket) {
            _setSource(ConnectionSource.webSocket);
          }
          
          if (data is Uint8List) {
            _decoderIsolate.decode(data);
          } else if (data is List<int>) {
            _decoderIsolate.decode(Uint8List.fromList(data));
          } else if (data is String) {
            final bytes = Uint8List.fromList(utf8.encode(data));
            _decoderIsolate.decode(bytes);
          }
        },
        onError: (error) {
          print('WebSocket error: $error. Falling back to HTTP...');
          _startFallback();
        },
        onDone: () {
          print('WebSocket closed. Falling back to HTTP...');
          _startFallback();
        },
      );
    } catch (e) {
      print('WebSocket connection exception: $e. Falling back to HTTP...');
      _startFallback();
    }
  }

  void _startFallback() {
    _cleanupWs();
    _cleanupFallback();
    _setSource(ConnectionSource.httpFallback);
    
    _fetchFallbackData();

    _fallbackTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _fetchFallbackData();
    });
  }

  Future<void> _fetchFallbackData() async {
    try {
      final response = await http.get(Uri.parse(httpUrl)).timeout(const Duration(milliseconds: 900));
      if (response.statusCode == 200) {
        final Map<String, dynamic> json = jsonDecode(response.body);
        
        final location = json['location'] as Map<String, dynamic>;
        final double lat = (location['lat'] as num).toDouble();
        final double lng = (location['lng'] as num).toDouble();
        
        final telemetry = json['unstructured_telemetry'] as Map<String, dynamic>?;
        final String rawHex = telemetry?['raw_hex_dump'] ?? '';
        
        Uint8List chunk = Uint8List(48);
        if (rawHex.isNotEmpty) {
          try {
            final parsedHex = _parseHexString(rawHex);
            for (int i = 0; i < 48; i++) {
              chunk[i] = parsedHex[i % parsedHex.length];
            }
          } catch (_) {
            _fillRandomChunk(chunk);
          }
        } else {
          _fillRandomChunk(chunk);
        }

        final int ts = json['timestamp'] ?? DateTime.now().millisecondsSinceEpoch;
        final Random random = Random(ts);
        for (int i = 0; i < 10; i++) {
          chunk[random.nextInt(48)] = random.nextInt(256);
        }

        final Uint8List binaryPayload = TelemetryModel.toBytes(
          latitude: lat,
          longitude: lng,
          videoChunk: chunk,
        );

        _decoderIsolate.decode(binaryPayload);
      } else {
        print('HTTP fallback request failed with status: ${response.statusCode}');
      }
    } catch (e) {
      print('HTTP fallback exception: $e');
    }
  }

  Uint8List _parseHexString(String hex) {
    final bytes = Uint8List(hex.length ~/ 2);
    for (int i = 0; i < bytes.length; i++) {
      final String char = hex.substring(i * 2, i * 2 + 2);
      bytes[i] = int.parse(char, radix: 16);
    }
    return bytes;
  }

  void _fillRandomChunk(Uint8List chunk) {
    final Random r = Random();
    for (int i = 0; i < chunk.length; i++) {
      chunk[i] = r.nextInt(256);
    }
  }

  void _cleanupWs() {
    _wsSubscription?.cancel();
    _wsSubscription = null;
    try {
      _wsChannel?.sink.close();
    } catch (_) {}
    _wsChannel = null;
  }

  void _cleanupFallback() {
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
  }

  void reconnect() {
    _connect();
  }

  void dispose() {
    _cleanupWs();
    _cleanupFallback();
    _decoderIsolate.dispose();
    _sourceController.close();
  }
}
