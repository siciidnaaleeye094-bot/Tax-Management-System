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
  @override
  Future<OwnerOverview> getOwnerOverview(int totalUsers) async => OwnerOverview(
    totalUsers: totalUsers,
    totalTaxAmount: 0,
    totalRevenue: 0,
    totalUnpaid: 0,
  );

  @override
  Future<List<TaxRecordDetails>> getAllTaxRecords() async => [];

  @override
  Future<List<TaxRecordDetails>> getTaxRecordsForUser(String userId) async =>
      [];

  @override
  Future<List<PaymentRecord>> getAllPayments() async => [];

  @override
  Future<List<PaymentRecord>> getPaymentsForUser(String userId) async => [];

  @override
  Future<void> saveTaxRecord(TaxRecord record) async {}

  @override
  Future<void> deleteTaxRecord(String recordId) async {}

  @override
  Future<void> recordPayment({
    required TaxRecordDetails taxRecord,
    required double amount,
  }) async {}
}
