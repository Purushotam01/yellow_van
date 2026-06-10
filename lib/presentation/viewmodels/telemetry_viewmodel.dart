import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../data/repositories/telemetry_repository.dart';
import '../../domain/models/telemetry_model.dart';

class TelemetryViewModel extends ChangeNotifier {
  final TelemetryRepository _repository = TelemetryRepository();
  
  StreamSubscription<TelemetryModel>? _telemetrySubscription;
  StreamSubscription<ConnectionSource>? _connectionSubscription;

  ConnectionSource _connectionStatus = ConnectionSource.disconnected;
  ConnectionSource get connectionStatus => _connectionStatus;

  TelemetryModel? _latestTelemetry;
  TelemetryModel? get latestTelemetry => _latestTelemetry;

  final List<TelemetryModel> _history = [];
  List<TelemetryModel> get history => List.unmodifiable(_history);

  final StreamController<TelemetryModel> _telemetryStreamController = 
      StreamController<TelemetryModel>.broadcast();
  Stream<TelemetryModel> get telemetryUpdateStream => _telemetryStreamController.stream;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  Future<void> init() async {
    if (_isInitialized) return;
    
    await _repository.initialize();
    
    _connectionStatus = _repository.currentSource;
    _connectionSubscription = _repository.connectionSourceStream.listen((source) {
      _connectionStatus = source;
      notifyListeners();
    });

    _telemetrySubscription = _repository.telemetryStream.listen((model) {
      _latestTelemetry = model;
      
      _history.add(model);
      if (_history.length > 100) {
        _history.removeAt(0);
      }

      _telemetryStreamController.add(model);
    });

    _isInitialized = true;
    notifyListeners();
  }

  void reconnect() {
    _repository.reconnect();
  }

  @override
  void dispose() {
    _telemetrySubscription?.cancel();
    _connectionSubscription?.cancel();
    _telemetryStreamController.close();
    _repository.dispose();
    super.dispose();
  }
}
