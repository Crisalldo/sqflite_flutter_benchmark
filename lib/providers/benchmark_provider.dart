import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/device_info.dart';
import '../models/benchmark_result.dart';
import '../models/crud_operation.dart';
import '../models/storage_metrics.dart';
import '../models/memory_metrics.dart';
import '../services/device_info_service.dart';
import '../services/benchmark_service.dart';
import '../services/database_service.dart';
import '../services/memory_service.dart';
import '../utils/logger.dart';
import '../widgets/atoms/status_chip.dart';

class BenchmarkProvider extends ChangeNotifier {
  // Services
  final DeviceInfoService _deviceInfoService = DeviceInfoService();
  final BenchmarkService _benchmarkService = BenchmarkService();
  final DatabaseService _databaseService = DatabaseService();
  final MemoryService _memoryService = MemoryService();

  // Device information
  DeviceInfo? _deviceInfo;
  DeviceInfo? get deviceInfo => _deviceInfo;

  // Benchmark state
  BenchmarkStatus _status = BenchmarkStatus.ready;
  BenchmarkStatus get status => _status;

  String _currentOperation = 'Ready to start';
  String get currentOperation => _currentOperation;

  double _progress = 0.0;
  double get progress => _progress;

  // Results
  double? _initializationTime;
  double? get initializationTime => _initializationTime;

  final Map<CrudOperation, Map<int, BenchmarkResult>> _crudResults = {};
  Map<CrudOperation, Map<int, BenchmarkResult>> get crudResults => _crudResults;

  StorageMetrics? _storageMetrics;
  StorageMetrics? get storageMetrics => _storageMetrics;

  // Memory tracking state
  MemoryMetrics? _baselineMemory;
  MemoryMetrics? get baselineMemory => _baselineMemory;

  MemoryMetrics? _currentMemory;
  MemoryMetrics? get currentMemory => _currentMemory;

  bool _isMemoryTrackingAvailable = false;
  bool get isMemoryTrackingAvailable => _isMemoryTrackingAvailable;

  // Error handling
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  /// Initialize app (call this when app starts)
  Future<void> initialize() async {
    // Initialize memory tracking
    _isMemoryTrackingAvailable = await _memoryService.initialize();

    if (_isMemoryTrackingAvailable) {
      // Capture baseline memory
      _baselineMemory = await _memoryService.captureSnapshot();
      _currentMemory = _baselineMemory;
      Logger.info('[BenchmarkProvider] Memory tracking enabled');
    } else {
      Logger.info('[BenchmarkProvider] Memory tracking using basic mode');
    }

    notifyListeners();
  }

  /// Load device information
  Future<void> loadDeviceInfo() async {
    try {
      Logger.info('Loading device information');
      _deviceInfo = await _deviceInfoService.getDeviceInfo();
      notifyListeners();
      Logger.info('Device info loaded: $_deviceInfo');
    } catch (e) {
      Logger.error('Failed to load device info', error: e);
      _errorMessage = 'Failed to load device information: $e';
      notifyListeners();
    }
  }

  /// Update current memory snapshot
  Future<void> updateMemorySnapshot() async {
    try {
      _currentMemory = await _memoryService.captureSnapshot();
      notifyListeners();
    } catch (e) {
      Logger.error('[BenchmarkProvider] Failed to update memory snapshot', error: e);
    }
  }

  /// Capture baseline before important operations
  Future<void> captureBaselineMemory() async {
    if (_isMemoryTrackingAvailable) {
      await _memoryService.forceGarbageCollection();
      _baselineMemory = await _memoryService.captureSnapshot();
      _currentMemory = _baselineMemory;
      Logger.info('[BenchmarkProvider] Baseline memory: ${_baselineMemory?.totalMemoryMB.toStringAsFixed(2)} MB');
      notifyListeners();
    }
  }

  /// Run complete benchmark
  Future<void> runBenchmark() async {
    if (_status == BenchmarkStatus.running) {
      Logger.warning('Benchmark already running');
      return;
    }

    try {
      // Enable wakelock to keep screen awake during benchmark
      await WakelockPlus.enable();
      Logger.info('Wakelock enabled - screen will stay awake during benchmark');

      // Reset state
      _status = BenchmarkStatus.running;
      _progress = 0.0;
      _currentOperation = 'Starting benchmark...';
      _errorMessage = null;
      _initializationTime = null;
      _crudResults.clear();
      _storageMetrics = null;
      notifyListeners();

      Logger.info('Starting benchmark');

      // Ensure device info is loaded
      if (_deviceInfo == null) {
        await loadDeviceInfo();
      }

      // Capture baseline memory before benchmark
      await captureBaselineMemory();

      // Run full benchmark with callbacks
      await _benchmarkService.runFullBenchmark(
        onOperationUpdate: (operation) {
          _currentOperation = operation;
          notifyListeners();
        },
        onProgressUpdate: (progress) {
          _progress = progress;
          notifyListeners();
        },
        onResultUpdate: (result) {
          // Store result in appropriate map
          if (!_crudResults.containsKey(result.operation)) {
            _crudResults[result.operation] = {};
          }
          _crudResults[result.operation]![result.datasetSize] = result;
          notifyListeners();
        },
        onInitComplete: (initTime) {
          _initializationTime = initTime;
          notifyListeners();
        },
        onStorageComplete: (metrics) {
          _storageMetrics = metrics;
          notifyListeners();
        },
      );

      // Capture final memory snapshot
      await updateMemorySnapshot();

      // Update status to completed
      _status = BenchmarkStatus.completed;
      _currentOperation = 'Benchmark completed successfully!';
      notifyListeners();

      Logger.info('Benchmark completed successfully');
    } catch (e, stackTrace) {
      Logger.error('Benchmark failed', error: e, stackTrace: stackTrace);
      _status = BenchmarkStatus.error;
      _currentOperation = 'Benchmark failed';
      _errorMessage = e.toString();
      notifyListeners();
    } finally {
      // Always disable wakelock when benchmark finishes (success or failure)
      await WakelockPlus.disable();
      Logger.info('Wakelock disabled - screen can sleep normally');
    }
  }


  /// Clear all data
  Future<void> clearData() async {
    try {
      Logger.info('Clearing all data');

      await _databaseService.clearCustomerData();

      // Reset state
      _status = BenchmarkStatus.ready;
      _progress = 0.0;
      _currentOperation = 'Ready to start';
      _initializationTime = null;
      _crudResults.clear();
      _storageMetrics = null;
      _errorMessage = null;

      notifyListeners();

      Logger.info('Data cleared');
    } catch (e) {
      Logger.error('Failed to clear data', error: e);
      _errorMessage = 'Failed to clear data: $e';
      notifyListeners();
    }
  }

  /// Get result for specific operation and dataset size
  BenchmarkResult? getResult(CrudOperation operation, int datasetSize) {
    return _crudResults[operation]?[datasetSize];
  }

  /// Check if results are available
  bool get hasResults => _crudResults.isNotEmpty;

  /// Get all results for a specific operation
  Map<int, BenchmarkResult>? getOperationResults(CrudOperation operation) {
    return _crudResults[operation];
  }
}
