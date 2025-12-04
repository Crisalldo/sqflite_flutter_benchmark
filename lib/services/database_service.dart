import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import '../models/customer.dart';
import '../models/benchmark_history.dart';
import '../utils/constants.dart';
import '../utils/logger.dart';

class DatabaseService {
  // Singleton pattern
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Database? _database;
  final Stopwatch _stopwatch = Stopwatch();

  /// Get database instance (create if doesn't exist)
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Initialize database and return initialization time in milliseconds
  Future<double> initializeDatabase() async {
    try {
      _stopwatch.reset();
      _stopwatch.start();

      await database;

      _stopwatch.stop();
      final initTime = _stopwatch.elapsedMicroseconds / 1000.0;

      Logger.benchmark('Database initialization', initTime);
      return initTime;
    } catch (e, stackTrace) {
      Logger.error(
        'Failed to initialize database',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Internal database initialization
  Future<Database> _initDatabase() async {
    try {
      final documentsDirectory = await getApplicationDocumentsDirectory();
      final path = join(documentsDirectory.path, AppConstants.databaseName);

      Logger.info('Initializing database at: $path');

      return await openDatabase(
        path,
        version: AppConstants.databaseVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    } catch (e) {
      Logger.error('Database initialization error', error: e);
      rethrow;
    }
  }

  /// Create tables on first database creation
  Future<void> _onCreate(Database db, int version) async {
    Logger.info('Creating database tables');

    // Create customers table
    await db.execute('''
      CREATE TABLE ${AppConstants.customersTable} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        first_name TEXT NOT NULL,
        last_name TEXT NOT NULL,
        company TEXT,
        city TEXT,
        country TEXT,
        phone_1 TEXT,
        email TEXT NOT NULL,
        subscription_date TEXT,
        website TEXT
      )
    ''');

    // Create benchmark history table
    await db.execute('''
      CREATE TABLE ${AppConstants.benchmarkHistoryTable} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        device_info TEXT NOT NULL,
        init_time REAL NOT NULL,
        results TEXT NOT NULL,
        storage_metrics TEXT
      )
    ''');

    Logger.info('Database tables created successfully');
  }

  /// Handle database upgrades
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    Logger.info('Upgrading database from v$oldVersion to v$newVersion');
    // Add migration logic here if needed in future versions
  }

  /// Batch insert customers with timing
  /// Returns time in milliseconds
  Future<double> batchInsert(List<Customer> customers) async {
    try {
      final db = await database;

      _stopwatch.reset();
      _stopwatch.start();

      await db.transaction((txn) async {
        final batch = txn.batch();

        for (final customer in customers) {
          batch.insert(
            AppConstants.customersTable,
            customer.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        await batch.commit(noResult: true);
      });

      _stopwatch.stop();
      final timeMs = _stopwatch.elapsedMicroseconds / 1000.0;

      Logger.benchmark(
        'Batch insert',
        timeMs,
        recordCount: customers.length,
      );

      return timeMs;
    } catch (e, stackTrace) {
      Logger.error(
        'Batch insert failed',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Read records with timing
  /// Returns time in milliseconds
  Future<double> readRecords(int limit) async {
    try {
      final db = await database;

      _stopwatch.reset();
      _stopwatch.start();

      final result = await db.query(
        AppConstants.customersTable,
        limit: limit,
      );

      _stopwatch.stop();
      final timeMs = _stopwatch.elapsedMicroseconds / 1000.0;

      Logger.benchmark(
        'Read records',
        timeMs,
        recordCount: result.length,
      );

      return timeMs;
    } catch (e, stackTrace) {
      Logger.error(
        'Read records failed',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Update records with timing
  /// Returns time in milliseconds
  Future<double> updateRecords(int limit) async {
    try {
      final db = await database;

      _stopwatch.reset();
      _stopwatch.start();

      // Update first N records - change email domain
      await db.transaction((txn) async {
        final batch = txn.batch();

        // Get IDs of first N records
        final records = await txn.query(
          AppConstants.customersTable,
          columns: ['id'],
          limit: limit,
        );

        for (final record in records) {
          final id = record['id'] as int;
          batch.update(
            AppConstants.customersTable,
            {'email': 'updated_$id@benchmark.test'},
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        await batch.commit(noResult: true);
      });

      _stopwatch.stop();
      final timeMs = _stopwatch.elapsedMicroseconds / 1000.0;

      Logger.benchmark(
        'Update records',
        timeMs,
        recordCount: limit,
      );

      return timeMs;
    } catch (e, stackTrace) {
      Logger.error(
        'Update records failed',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Delete records with timing
  /// Returns time in milliseconds
  Future<double> deleteRecords(int limit) async {
    try {
      final db = await database;

      _stopwatch.reset();
      _stopwatch.start();

      // Delete first N records using batch processing
      await db.transaction((txn) async {
        final batch = txn.batch();

        // Get IDs of first N records
        final records = await txn.query(
          AppConstants.customersTable,
          columns: ['id'],
          limit: limit,
        );

        for (final record in records) {
          final id = record['id'] as int;
          batch.delete(
            AppConstants.customersTable,
            where: 'id = ?',
            whereArgs: [id],
          );
        }

        await batch.commit(noResult: true);
      });

      _stopwatch.stop();
      final timeMs = _stopwatch.elapsedMicroseconds / 1000.0;

      Logger.benchmark(
        'Delete records',
        timeMs,
        recordCount: limit,
      );

      return timeMs;
    } catch (e, stackTrace) {
      Logger.error(
        'Delete records failed',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Get database file size in bytes
  Future<int> getDatabaseSize() async {
    try {
      final documentsDirectory = await getApplicationDocumentsDirectory();
      final path = join(documentsDirectory.path, AppConstants.databaseName);
      final file = File(path);

      if (await file.exists()) {
        final size = await file.length();
        Logger.info('Database size: $size bytes');
        return size;
      }

      return 0;
    } catch (e) {
      Logger.error('Failed to get database size', error: e);
      return 0;
    }
  }

  /// Get total record count
  Future<int> getRecordCount() async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM ${AppConstants.customersTable}',
      );

      final count = Sqflite.firstIntValue(result) ?? 0;
      Logger.info('Total records: $count');
      return count;
    } catch (e) {
      Logger.error('Failed to get record count', error: e);
      return 0;
    }
  }

  /// Save benchmark history
  Future<void> saveBenchmarkHistory(BenchmarkHistory history) async {
    try {
      final db = await database;

      await db.insert(
        AppConstants.benchmarkHistoryTable,
        history.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      Logger.info('Benchmark history saved');
    } catch (e, stackTrace) {
      Logger.error(
        'Failed to save benchmark history',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// Load benchmark history
  Future<List<BenchmarkHistory>> loadBenchmarkHistory() async {
    try {
      final db = await database;

      final results = await db.query(
        AppConstants.benchmarkHistoryTable,
        orderBy: 'timestamp DESC',
        limit: 10, // Get last 10 benchmarks
      );

      final history = results
          .map((map) => BenchmarkHistory.fromMap(map))
          .toList();

      Logger.info('Loaded ${history.length} benchmark history records');
      return history;
    } catch (e, stackTrace) {
      Logger.error(
        'Failed to load benchmark history',
        error: e,
        stackTrace: stackTrace,
      );
      return [];
    }
  }

  /// Clear all customer data
  Future<void> clearCustomerData() async {
    try {
      final db = await database;

      await db.delete(AppConstants.customersTable);

      Logger.info('Customer data cleared');
    } catch (e) {
      Logger.error('Failed to clear customer data', error: e);
      rethrow;
    }
  }

  /// Clear all data including history
  Future<void> clearAllData() async {
    try {
      final db = await database;

      await db.delete(AppConstants.customersTable);
      await db.delete(AppConstants.benchmarkHistoryTable);

      Logger.info('All data cleared');
    } catch (e) {
      Logger.error('Failed to clear all data', error: e);
      rethrow;
    }
  }

  /// Close database connection
  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
      Logger.info('Database connection closed');
    }
  }
}
