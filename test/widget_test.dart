import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_2/main.dart';
import 'package:flutter_application_2/models.dart';
import 'package:flutter_application_2/screens/dashboard_screens.dart';
import 'package:flutter_application_2/services/app_services.dart';

void main() {
  test('new registrations receive the user role and are signed out', () async {
    final auth = _FakeAuthService();

    final profile = await auth.register(
      fullName: 'Alex Example',
      email: 'alex@example.com',
      password: 'secure123',
    );

    expect(profile.role, UserRole.user);
    expect(auth.currentUser, profile);
    await auth.signOut();
    expect(auth.currentUser, isNull);
  });

  test('tax status distinguishes partial payment from unpaid balance', () {
    final details = _taxDetails(
      'user-1',
      amount: 25,
    ).record.copyWith(amountPaid: 12.5);
    expect(
      TaxRecordDetails(
        record: details,
        user: null,
        amountPaid: 12.5,
      ).paymentStatus,
      'Partially Paid',
    );
  });

  testWidgets('registration returns to login and does not open a dashboard', (
    tester,
  ) async {
    final auth = _FakeAuthService();
    await tester.pumpWidget(
      MunicipalTaxApp(
        authService: auth,
        municipalService: _FakeMunicipalService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Alex Example');
    await tester.enterText(fields.at(1), 'alex@example.com');
    await tester.enterText(fields.at(2), 'secure123');
    await tester.enterText(fields.at(3), 'secure123');
    await tester.ensureVisible(find.text('Register'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.text('Account created. Please log in.'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.textContaining('My municipal account'), findsNothing);
    expect(find.text('Owner dashboard'), findsNothing);

    final loginFields = find.byType(TextFormField);
    await tester.enterText(loginFields.at(0), 'alex@example.com');
    await tester.enterText(loginFields.at(1), 'secure123');
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome, Alex Example'), findsOneWidget);
    expect(find.text('My municipal account'), findsOneWidget);
  });

  testWidgets('owner overview fits the available height on a wide screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.5;
    tester.view.physicalSize = const Size(1463, 768);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        home: OwnerDashboard(
          authService: _FakeAuthService(),
          municipalService: _FakeMunicipalService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Outstanding balance'), findsOneWidget);
    expect(find.text('Manage tax records'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Manage tax records')).dy,
      lessThan(768 / 1.5 - 74),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('simulated payment validates amount and records the payment', (
    tester,
  ) async {
    final auth = _FakeAuthService();
    final user = await auth.register(
      fullName: 'Alex Example',
      email: 'alex@example.com',
      password: 'secure123',
    );
    final service = _FakeMunicipalService()
      ..taxRecords = [_taxDetails(user.id, amount: 25)];
    await tester.pumpWidget(
      MaterialApp(
        home: UserDashboard(
          user: user,
          authService: auth,
          municipalService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pay now'), findsOneWidget);
    await tester.tap(find.text('Pay now'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Waafi'));
    await tester.enterText(find.byType(TextFormField), '0');
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '-1');
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '25.01');
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(
      find.text('Amount exceeds the outstanding balance.'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextFormField), '12.50');
    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(find.text('Review your payment'), findsOneWidget);
    await tester.tap(find.text('Confirm simulated payment'));
    await tester.pumpAndSettle();

    expect(find.text('Simulated payment successful'), findsOneWidget);
    expect(service.recordedPaymentAmount, 12.5);
    expect(service.recordedPaymentMethod, 'Waafi');
    expect(service.taxRecords.single.amountPaid, 12.5);
    expect(service.paymentRecords.single.transactionId, 'demo-transaction');
    expect(find.text('Transaction ID'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Pay now'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

TaxRecordDetails _taxDetails(String userId, {required double amount}) {
  final record = TaxRecord(
    id: 'tax-1',
    userId: userId,
    propertyAddress: 'Main Street',
    amount: amount,
  );
  return TaxRecordDetails(record: record, user: null, amountPaid: 0);
}

class _FakeAuthService implements AuthService {
  final Map<String, UserProfile> _usersByEmail = {};
  final Map<String, String> _passwords = {};
  UserProfile? _currentUser;
  var _nextId = 0;

  @override
  UserProfile? get currentUser => _currentUser;

  @override
  String? get currentUserId => _currentUser?.id;

  @override
  Future<UserProfile> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final profile = UserProfile(
      id: 'test-${++_nextId}',
      fullName: fullName,
      email: email,
      role: UserRole.user,
    );
    _usersByEmail[email] = profile;
    _passwords[email] = password;
    _currentUser = profile;
    return profile;
  }

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    final profile = _usersByEmail[email];
    if (profile == null || _passwords[email] != password) {
      throw const AppServiceException('Incorrect email or password.');
    }
    _currentUser = profile;
    return profile;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
  }

  @override
  Future<UserProfile?> getCurrentUserProfile() async => _currentUser;

  @override
  Future<UserProfile?> getUserById(String id) async {
    for (final profile in _usersByEmail.values) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  @override
  Future<List<UserProfile>> getAllUsers() async =>
      _usersByEmail.values.toList(growable: false);
}

class _FakeMunicipalService implements MunicipalDataService {
  List<TaxRecordDetails> taxRecords = [];
  List<PaymentRecord> paymentRecords = [];
  double? recordedPaymentAmount;
  String? recordedPaymentMethod;

  @override
  Future<OwnerOverview> getOwnerOverview(int totalUsers) async => OwnerOverview(
    totalUsers: totalUsers,
    totalTaxAmount: 0,
    totalRevenue: 0,
    totalUnpaid: 0,
  );

  @override
  Stream<OwnerOverview> watchOwnerOverview() async* {
    yield await getOwnerOverview(0);
  }

  @override
  Future<List<TaxRecordDetails>> getAllTaxRecords() async => taxRecords;

  @override
  Stream<List<TaxRecordDetails>> watchAllTaxRecords() async* {
    yield taxRecords;
  }

  @override
  Future<List<TaxRecordDetails>> getTaxRecordsForUser(String userId) async =>
      taxRecords.where((item) => item.record.userId == userId).toList();

  @override
  Future<List<PaymentRecord>> getAllPayments() async => paymentRecords;

  @override
  Stream<List<PaymentRecord>> watchAllPayments() async* {
    yield paymentRecords;
  }

  @override
  Future<List<PaymentRecord>> getPaymentsForUser(String userId) async =>
      paymentRecords.where((item) => item.userId == userId).toList();

  @override
  Future<void> saveTaxRecord(TaxRecord record) async {}

  @override
  Future<void> deleteTaxRecord(String recordId) async {}

  @override
  Future<String> recordPayment({
    required TaxRecordDetails taxRecord,
    required double amount,
    String paymentMethod = 'Manual',
  }) async {
    recordedPaymentAmount = amount;
    recordedPaymentMethod = paymentMethod;
    const transactionId = 'demo-transaction';
    final index = taxRecords.indexWhere(
      (record) => record.record.id == taxRecord.record.id,
    );
    if (index >= 0) {
      final nextPaid = taxRecords[index].amountPaid + amount;
      final updatedRecord = taxRecords[index].record.copyWith(
        amountPaid: nextPaid,
      );
      taxRecords[index] = TaxRecordDetails(
        record: updatedRecord,
        user: taxRecords[index].user,
        amountPaid: nextPaid,
      );
    }
    paymentRecords.add(
      PaymentRecord(
        id: transactionId,
        taxRecordId: taxRecord.record.id,
        userId: taxRecord.record.userId,
        amount: amount,
        paymentMethod: paymentMethod,
        referenceNumber: transactionId,
        paidAt: DateTime.now(),
      ),
    );
    return transactionId;
  }
}
