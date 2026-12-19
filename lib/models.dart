enum UserRole { user, owner }

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String email;
  final UserRole role;
  final DateTime? createdAt;
}

class TaxRecord {
  const TaxRecord({
    required this.id,
    required this.userId,
    required this.propertyAddress,
    required this.amount,
    this.dueDate,
    this.amountPaid = 0,
    this.title = '',
    this.description = '',
    this.createdAt,
  });

  final String id;
  final String userId;
  final String propertyAddress;
  final double amount;
  final DateTime? dueDate;
  final double amountPaid;
  final String title;
  final String description;
  final DateTime? createdAt;

  TaxRecord copyWith({
    String? userId,
    String? propertyAddress,
    double? amount,
    DateTime? dueDate,
    double? amountPaid,
    String? title,
    String? description,
    DateTime? createdAt,
  }) {
    return TaxRecord(
      id: id,
      userId: userId ?? this.userId,
      propertyAddress: propertyAddress ?? this.propertyAddress,
      amount: amount ?? this.amount,
      dueDate: dueDate ?? this.dueDate,
      amountPaid: amountPaid ?? this.amountPaid,
      title: title ?? this.title,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.taxRecordId,
    required this.userId,
    required this.amount,
    required this.paidAt,
    this.paymentMethod = 'Manual',
    this.referenceNumber = '',
  });

  final String id;
  final String taxRecordId;
  final String userId;
  final double amount;
  final DateTime paidAt;
  final String paymentMethod;
  final String referenceNumber;

  String get transactionId => id;
}

class OwnerOverview {
  const OwnerOverview({
    required this.totalUsers,
    required this.totalTaxAmount,
    required this.totalRevenue,
    required this.totalUnpaid,
  });

  final int totalUsers;
  final double totalTaxAmount;
  final double totalRevenue;
  final double totalUnpaid;
}

class TaxRecordDetails {
  const TaxRecordDetails({
    required this.record,
    required this.user,
    required this.amountPaid,
  });

  final TaxRecord record;
  final UserProfile? user;
  final double amountPaid;

  double get balance => (record.amount - amountPaid).clamp(0, double.infinity);

  String get paymentStatus {
    if (balance == 0) return 'Paid';
    if (amountPaid > 0) return 'Partially Paid';
    return 'Unpaid';
  }
}
