import 'package:intl/intl.dart';

/// Utility class for formatting numbers, times, and file sizes
class Formatters {
  // Private constructor to prevent instantiation
  Formatters._();

  /// Format time in milliseconds with specified precision (default 4 decimal places)
  static String formatTime(double milliseconds, {int precision = 4}) {
    return milliseconds.toStringAsFixed(precision);
  }

  /// Format large numbers with K/M suffixes
  static String formatNumber(double value, {int decimals = 2}) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(decimals)}M';
    } else if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(decimals)}K';
    }
    return value.toStringAsFixed(decimals);
  }

  /// Format dataset size (e.g., 1000 -> "1K", 10000 -> "10K")
  static String formatDatasetSize(int size) {
    if (size >= 1000) {
      return '${(size / 1000).toInt()}K';
    }
    return size.toString();
  }

  /// Format bytes to human-readable file size (supports negative values for deltas)
  static String formatBytes(int bytes) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    if (bytes == 0) return '0 B';

    final absBytes = bytes.abs();
    final unitIndex = (absBytes.bitLength - 1) ~/ 10;
    final unit = units[unitIndex.clamp(0, units.length - 1)];
    final value = bytes / (1 << (unitIndex * 10));

    final sign = bytes < 0 ? '-' : '';

    if (unitIndex == 0) {
      return '$sign${absBytes.round()} $unit';
    }

    return '$sign${value.toStringAsFixed(2)} $unit';
  }

  /// Format records per second
  static String formatRecordsPerSecond(double recordsPerSecond) {
    return formatNumber(recordsPerSecond);
  }

  /// Format date and time
  static String formatDateTime(DateTime dateTime) {
    return DateFormat('yyyy-MM-dd HH:mm:ss').format(dateTime);
  }

  /// Format date only
  static String formatDate(DateTime dateTime) {
    return DateFormat('yyyy-MM-dd').format(dateTime);
  }

  /// Format time only
  static String formatTimeOnly(DateTime dateTime) {
    return DateFormat('HH:mm:ss').format(dateTime);
  }

  /// Format relative time (e.g., "2 hours ago")
  static String formatRelativeTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return '${difference.inSeconds} seconds ago';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} minutes ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} hours ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return '$weeks ${weeks == 1 ? 'week' : 'weeks'} ago';
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      return '$months ${months == 1 ? 'month' : 'months'} ago';
    } else {
      final years = (difference.inDays / 365).floor();
      return '$years ${years == 1 ? 'year' : 'years'} ago';
    }
  }

  /// Format percentage
  static String formatPercentage(double value, {int decimals = 1}) {
    return '${value.toStringAsFixed(decimals)}%';
  }

  /// Format progress (0.0 to 1.0) as percentage
  static String formatProgress(double progress) {
    return formatPercentage(progress * 100, decimals: 0);
  }
}
