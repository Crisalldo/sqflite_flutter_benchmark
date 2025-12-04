import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import '../models/benchmark_history.dart';
import '../models/crud_operation.dart';
import '../utils/logger.dart';
import '../utils/formatters.dart';

class ExportService {
  // Singleton pattern
  static final ExportService _instance = ExportService._internal();
  factory ExportService() => _instance;
  ExportService._internal();

  /// Export benchmark history to CSV file
  /// Returns the file path if successful, null otherwise
  /// Note: Uses app-specific storage which requires no permissions on any Android version
  Future<String?> exportBenchmarkToCsv(BenchmarkHistory history) async {
    try {
      Logger.info('Starting CSV export');

      // Generate CSV content
      final csvContent = _generateCsvContent(history);

      // Get export directory
      final directory = await _getExportDirectory();
      if (directory == null) {
        Logger.error('Failed to get export directory');
        return null;
      }

      // Generate filename with timestamp
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(history.timestamp);
      final filename = 'benchmark_$timestamp.csv';
      final filePath = '${directory.path}/$filename';

      // Write file
      final file = File(filePath);
      await file.writeAsString(csvContent);

      Logger.info('CSV exported successfully to: $filePath');
      return filePath;
    } catch (e, stackTrace) {
      Logger.error(
        'Failed to export CSV',
        error: e,
        stackTrace: stackTrace,
      );
      return null;
    }
  }


  /// Get export directory (app's external directory or Documents)
  Future<Directory?> _getExportDirectory() async {
    try {
      // Try to get external storage directory (doesn't require permission)
      Directory? directory;

      if (Platform.isAndroid) {
        // Use app's external storage directory
        directory = await getExternalStorageDirectory();

        // Create a subdirectory for exports
        if (directory != null) {
          final exportDir = Directory('${directory.path}/benchmarks');
          if (!await exportDir.exists()) {
            await exportDir.create(recursive: true);
          }
          return exportDir;
        }
      }

      // Fallback to documents directory
      directory = await getApplicationDocumentsDirectory();
      final exportDir = Directory('${directory.path}/benchmarks');
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }
      return exportDir;
    } catch (e) {
      Logger.error('Failed to get export directory', error: e);
      return null;
    }
  }

  /// Generate CSV content from benchmark history
  String _generateCsvContent(BenchmarkHistory history) {
    final buffer = StringBuffer();

    // Header section - Device Info
    buffer.writeln('SQLite Benchmark Results');
    buffer.writeln('Exported: ${DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now())}');
    buffer.writeln('');

    // Device Information
    buffer.writeln('Device Information');
    buffer.writeln('Device Model,${_escapeCsv(history.deviceInfo.model)}');
    buffer.writeln('RAM,${_escapeCsv(history.deviceInfo.ram)}');
    buffer.writeln('CPU Model,${_escapeCsv(history.deviceInfo.cpuModel)}');
    buffer.writeln('CPU Cores,${history.deviceInfo.cores}');
    buffer.writeln('CPU Speed,${_escapeCsv(history.deviceInfo.speed)}');
    buffer.writeln('Battery Level,${history.deviceInfo.batteryLevel}%');
    buffer.writeln('');

    // Database Initialization
    buffer.writeln('Database Initialization');
    buffer.writeln('Time (ms),${history.initTime.toStringAsFixed(4)}');
    buffer.writeln('');

    // CRUD Operations Results
    buffer.writeln('CRUD Operations Benchmark Results');
    buffer.writeln('Operation,Dataset Size,Time (ms),Records/Second');
    buffer.writeln('');

    // Process each operation
    for (final operation in CrudOperation.values) {
      final results = history.results[operation];
      if (results != null && results.isNotEmpty) {
        // Sort by dataset size
        final sortedEntries = results.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key));

        for (final entry in sortedEntries) {
          final result = entry.value;
          buffer.writeln(
            '${operation.displayName},'
            '${entry.key},'
            '${result.timeMs.toStringAsFixed(4)},'
            '${result.recordsPerSecond.toStringAsFixed(2)}',
          );
        }
      }
    }

    buffer.writeln('');

    // Storage Metrics
    if (history.storageMetrics != null) {
      buffer.writeln('Storage Analysis');
      buffer.writeln('Database Size (bytes),${history.storageMetrics!.databaseSizeBytes}');
      buffer.writeln('Database Size (formatted),${Formatters.formatBytes(history.storageMetrics!.databaseSizeBytes)}');
      buffer.writeln('Record Count,${history.storageMetrics!.recordCount}');
      buffer.writeln('Size per Record (bytes),${history.storageMetrics!.sizePerRecord.toStringAsFixed(2)}');
      buffer.writeln('');
    }

    // Memory Usage
    if (history.baselineMemory != null || history.currentMemory != null) {
      buffer.writeln('Memory Usage Analysis');

      if (history.baselineMemory != null) {
        buffer.writeln('Baseline Memory (RSS),${Formatters.formatBytes(history.baselineMemory!.currentRss)}');
        if (history.baselineMemory!.currentHeap > 0) {
          buffer.writeln('Baseline Memory (Heap),${Formatters.formatBytes(history.baselineMemory!.currentHeap)}');
          buffer.writeln('Baseline Memory (Heap Capacity),${Formatters.formatBytes(history.baselineMemory!.heapCapacity)}');
        }
        if (history.baselineMemory!.externalUsage > 0) {
          buffer.writeln('Baseline Memory (External),${Formatters.formatBytes(history.baselineMemory!.externalUsage)}');
        }
        buffer.writeln('Baseline Total Memory,${Formatters.formatBytes(history.baselineMemory!.totalMemoryBytes)}');
      }

      if (history.currentMemory != null) {
        buffer.writeln('Final Memory (RSS),${Formatters.formatBytes(history.currentMemory!.currentRss)}');
        if (history.currentMemory!.currentHeap > 0) {
          buffer.writeln('Final Memory (Heap),${Formatters.formatBytes(history.currentMemory!.currentHeap)}');
          buffer.writeln('Final Memory (Heap Capacity),${Formatters.formatBytes(history.currentMemory!.heapCapacity)}');
        }
        if (history.currentMemory!.externalUsage > 0) {
          buffer.writeln('Final Memory (External),${Formatters.formatBytes(history.currentMemory!.externalUsage)}');
        }
        buffer.writeln('Final Total Memory,${Formatters.formatBytes(history.currentMemory!.totalMemoryBytes)}');
      }

      // Memory Delta
      if (history.baselineMemory != null && history.currentMemory != null) {
        final delta = history.currentMemory!.difference(history.baselineMemory!);
        buffer.writeln('Memory Increase (RSS),${Formatters.formatBytes(delta.currentRss)}');
        if (delta.currentHeap != 0) {
          buffer.writeln('Memory Increase (Heap),${Formatters.formatBytes(delta.currentHeap)}');
        }
        buffer.writeln('Total Memory Increase,${Formatters.formatBytes(delta.totalMemoryBytes)}');
      }
    }

    return buffer.toString();
  }

  /// Escape CSV values (handle commas and quotes)
  String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      // Replace quotes with double quotes and wrap in quotes
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  /// Export all benchmark history to a single CSV file
  Future<String?> exportAllHistory(List<BenchmarkHistory> historyList) async {
    try {
      if (historyList.isEmpty) {
        Logger.warning('No history to export');
        return null;
      }

      Logger.info('Starting export of all history (${historyList.length} records)');

      // Get export directory
      final directory = await _getExportDirectory();
      if (directory == null) {
        Logger.error('Failed to get export directory');
        return null;
      }

      // Generate filename
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final filename = 'benchmark_history_$timestamp.csv';
      final filePath = '${directory.path}/$filename';

      // Generate CSV content for all history
      final csvContent = _generateAllHistoryCsv(historyList);

      // Write file
      final file = File(filePath);
      await file.writeAsString(csvContent);

      Logger.info('All history exported successfully to: $filePath');
      return filePath;
    } catch (e, stackTrace) {
      Logger.error(
        'Failed to export all history',
        error: e,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  /// Generate CSV for all history records
  String _generateAllHistoryCsv(List<BenchmarkHistory> historyList) {
    final buffer = StringBuffer();

    // Header
    buffer.writeln('SQLite Benchmark History');
    buffer.writeln('Exported: ${DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now())}');
    buffer.writeln('Total Records: ${historyList.length}');
    buffer.writeln('');

    // Table header
    buffer.write('Timestamp,Device Model,RAM,CPU Model,Cores,CPU Speed,Battery,');
    buffer.write('Init Time (ms),');

    // Add headers for each operation and dataset size
    for (final operation in CrudOperation.values) {
      for (final size in [100, 1000, 10000, 50000]) {
        buffer.write('${operation.displayName} $size (ms),');
        buffer.write('${operation.displayName} $size (rec/s),');
      }
    }

    buffer.write('DB Size (bytes),Record Count,');
    buffer.write('Baseline Memory (MB),Final Memory (MB),Memory Increase (MB)');
    buffer.writeln('');

    // Data rows
    for (final history in historyList) {
      buffer.write('${DateFormat('yyyy-MM-dd HH:mm:ss').format(history.timestamp)},');
      buffer.write('${_escapeCsv(history.deviceInfo.model)},');
      buffer.write('${_escapeCsv(history.deviceInfo.ram)},');
      buffer.write('${_escapeCsv(history.deviceInfo.cpuModel)},');
      buffer.write('${history.deviceInfo.cores},');
      buffer.write('${_escapeCsv(history.deviceInfo.speed)},');
      buffer.write('${history.deviceInfo.batteryLevel}%,');
      buffer.write('${history.initTime.toStringAsFixed(4)},');

      // Add data for each operation and dataset size
      for (final operation in CrudOperation.values) {
        for (final size in [100, 1000, 10000, 50000]) {
          final result = history.results[operation]?[size];
          if (result != null) {
            buffer.write('${result.timeMs.toStringAsFixed(4)},');
            buffer.write('${result.recordsPerSecond.toStringAsFixed(2)},');
          } else {
            buffer.write('N/A,N/A,');
          }
        }
      }

      // Storage metrics
      if (history.storageMetrics != null) {
        buffer.write('${history.storageMetrics!.databaseSizeBytes},');
        buffer.write('${history.storageMetrics!.recordCount},');
      } else {
        buffer.write('N/A,N/A,');
      }

      // Memory metrics
      if (history.baselineMemory != null) {
        buffer.write('${history.baselineMemory!.totalMemoryMB.toStringAsFixed(2)},');
      } else {
        buffer.write('N/A,');
      }

      if (history.currentMemory != null) {
        buffer.write('${history.currentMemory!.totalMemoryMB.toStringAsFixed(2)},');
      } else {
        buffer.write('N/A,');
      }

      // Memory delta
      if (history.baselineMemory != null && history.currentMemory != null) {
        final delta = history.currentMemory!.difference(history.baselineMemory!);
        buffer.write(delta.totalMemoryMB.toStringAsFixed(2));
      } else {
        buffer.write('N/A');
      }

      buffer.writeln('');
    }

    return buffer.toString();
  }
}
