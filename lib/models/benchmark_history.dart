import 'dart:convert';
import 'benchmark_result.dart';
import 'crud_operation.dart';
import 'device_info.dart';
import 'storage_metrics.dart';
import 'memory_metrics.dart';

class BenchmarkHistory {
  final int? id;
  final DateTime timestamp;
  final DeviceInfo deviceInfo;
  final double initTime;
  final Map<CrudOperation, Map<int, BenchmarkResult>> results;
  final StorageMetrics? storageMetrics;
  final MemoryMetrics? baselineMemory;
  final MemoryMetrics? currentMemory;

  BenchmarkHistory({
    this.id,
    required this.timestamp,
    required this.deviceInfo,
    required this.initTime,
    required this.results,
    this.storageMetrics,
    this.baselineMemory,
    this.currentMemory,
  });

  /// Convert BenchmarkHistory to Map for SQLite insertion
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'timestamp': timestamp.toIso8601String(),
      'device_info': jsonEncode(deviceInfo.toMap()),
      'init_time': initTime,
      'results': _resultsToJson(),
      'storage_metrics':
          storageMetrics != null ? jsonEncode(storageMetrics!.toMap()) : null,
      'baseline_memory':
          baselineMemory != null ? jsonEncode(baselineMemory!.toMap()) : null,
      'current_memory':
          currentMemory != null ? jsonEncode(currentMemory!.toMap()) : null,
    };
  }

  /// Create BenchmarkHistory from Map (SQLite query result)
  factory BenchmarkHistory.fromMap(Map<String, dynamic> map) {
    return BenchmarkHistory(
      id: map['id'] as int?,
      timestamp: DateTime.parse(map['timestamp'] as String),
      deviceInfo: DeviceInfo.fromMap(
        jsonDecode(map['device_info'] as String) as Map<String, dynamic>,
      ),
      initTime: map['init_time'] as double,
      results: _resultsFromJson(map['results'] as String),
      storageMetrics: map['storage_metrics'] != null
          ? StorageMetrics.fromMap(
              jsonDecode(map['storage_metrics'] as String)
                  as Map<String, dynamic>,
            )
          : null,
      baselineMemory: map['baseline_memory'] != null
          ? MemoryMetrics.fromMap(
              jsonDecode(map['baseline_memory'] as String)
                  as Map<String, dynamic>,
            )
          : null,
      currentMemory: map['current_memory'] != null
          ? MemoryMetrics.fromMap(
              jsonDecode(map['current_memory'] as String)
                  as Map<String, dynamic>,
            )
          : null,
    );
  }

  /// Convert results map to JSON string
  String _resultsToJson() {
    final Map<String, dynamic> jsonMap = {};

    for (final entry in results.entries) {
      final operation = entry.key;
      final sizeResults = entry.value;

      final Map<String, dynamic> sizeMap = {};
      for (final sizeEntry in sizeResults.entries) {
        sizeMap[sizeEntry.key.toString()] = sizeEntry.value.toMap();
      }

      jsonMap[operation.name] = sizeMap;
    }

    return jsonEncode(jsonMap);
  }

  /// Parse results from JSON string
  static Map<CrudOperation, Map<int, BenchmarkResult>> _resultsFromJson(
      String jsonStr) {
    final Map<String, dynamic> jsonMap =
        jsonDecode(jsonStr) as Map<String, dynamic>;
    final Map<CrudOperation, Map<int, BenchmarkResult>> results = {};

    for (final entry in jsonMap.entries) {
      final operation = CrudOperationExtension.fromString(entry.key);
      final sizeMap = entry.value as Map<String, dynamic>;

      final Map<int, BenchmarkResult> sizeResults = {};
      for (final sizeEntry in sizeMap.entries) {
        final size = int.parse(sizeEntry.key);
        sizeResults[size] =
            BenchmarkResult.fromMap(sizeEntry.value as Map<String, dynamic>);
      }

      results[operation] = sizeResults;
    }

    return results;
  }

  @override
  String toString() {
    return 'BenchmarkHistory{id: $id, timestamp: $timestamp, device: ${deviceInfo.model}, initTime: ${initTime.toStringAsFixed(4)} ms}';
  }
}
