class Customer {
  final int? id;
  final String firstName;
  final String lastName;
  final String company;
  final String city;
  final String country;
  final String phone1;
  final String email;
  final DateTime subscriptionDate;
  final String website;

  Customer({
    this.id,
    required this.firstName,
    required this.lastName,
    required this.company,
    required this.city,
    required this.country,
    required this.phone1,
    required this.email,
    required this.subscriptionDate,
    required this.website,
  });

  /// Create Customer from CSV row (list of strings)
  factory Customer.fromCsv(List<String> csvRow) {
    if (csvRow.length != 9) {
      throw ArgumentError('CSV row must have exactly 9 fields');
    }

    return Customer(
      firstName: csvRow[0].trim(),
      lastName: csvRow[1].trim(),
      company: csvRow[2].trim(),
      city: csvRow[3].trim(),
      country: csvRow[4].trim(),
      phone1: csvRow[5].trim(),
      email: csvRow[6].trim(),
      subscriptionDate: _parseDate(csvRow[7].trim()),
      website: csvRow[8].trim(),
    );
  }

  /// Parse date in M/D/YYYY format to DateTime
  static DateTime _parseDate(String dateStr) {
    try {
      final parts = dateStr.split('/');
      if (parts.length != 3) {
        throw FormatException('Invalid date format: $dateStr');
      }

      final month = int.parse(parts[0]);
      final day = int.parse(parts[1]);
      final year = int.parse(parts[2]);

      return DateTime(year, month, day);
    } catch (e) {
      throw FormatException('Failed to parse date: $dateStr - $e');
    }
  }

  /// Convert Customer to Map for SQLite insertion
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'first_name': firstName,
      'last_name': lastName,
      'company': company,
      'city': city,
      'country': country,
      'phone_1': phone1,
      'email': email,
      'subscription_date': subscriptionDate.toIso8601String(),
      'website': website,
    };
  }

  /// Create Customer from Map (SQLite query result)
  factory Customer.fromMap(Map<String, dynamic> map) {
    return Customer(
      id: map['id'] as int?,
      firstName: map['first_name'] as String,
      lastName: map['last_name'] as String,
      company: map['company'] as String,
      city: map['city'] as String,
      country: map['country'] as String,
      phone1: map['phone_1'] as String,
      email: map['email'] as String,
      subscriptionDate: DateTime.parse(map['subscription_date'] as String),
      website: map['website'] as String,
    );
  }

  @override
  String toString() {
    return 'Customer{id: $id, name: $firstName $lastName, email: $email}';
  }
}
