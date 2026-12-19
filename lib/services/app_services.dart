import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models.dart';

class AppServiceException implements Exception {
  const AppServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class AuthService {
  UserProfile? get currentUser;
  String? get currentUserId;
  Future<UserProfile> register({
    required String fullName,
    required String email,
    required String password,
  });
  Future<UserProfile> signIn({required String email, required String password});
  Future<void> signOut();
  Future<UserProfile?> getCurrentUserProfile();
  Future<UserProfile?> getUserById(String id);
  Future<List<UserProfile>> getAllUsers();
}

abstract interface class MunicipalDataService {
  Future<OwnerOverview> getOwnerOverview(int totalUsers);
  Stream<OwnerOverview> watchOwnerOverview();
  Future<List<TaxRecordDetails>> getAllTaxRecords();
  Stream<List<TaxRecordDetails>> watchAllTaxRecords();
  Future<List<TaxRecordDetails>> getTaxRecordsForUser(String userId);
  Future<List<PaymentRecord>> getAllPayments();
  Stream<List<PaymentRecord>> watchAllPayments();
  Future<List<PaymentRecord>> getPaymentsForUser(String userId);
  Future<void> saveTaxRecord(TaxRecord record);
  Future<void> deleteTaxRecord(String recordId);
  Future<String> recordPayment({
    required TaxRecordDetails taxRecord,
    required double amount,
    String paymentMethod = 'Manual',
  });
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _users = (firestore ?? FirebaseFirestore.instance).collection('users');

  final FirebaseAuth _auth;
  final CollectionReference<Map<String, dynamic>> _users;
  UserProfile? _cachedProfile;

  @override
  UserProfile? get currentUser {
    if (_cachedProfile?.id == currentUserId) return _cachedProfile;
    return null;
  }

  @override
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  Future<UserProfile> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    UserCredential credential;
    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      throw AppServiceException(_authErrorMessage(error));
    }

    final firebaseUser = credential.user;
    if (firebaseUser == null) {
      throw const AppServiceException(
        'Firebase Authentication did not return a user account.',
      );
    }

    final profile = UserProfile(
      id: firebaseUser.uid,
      fullName: fullName.trim(),
      email: firebaseUser.email ?? email.trim(),
      role: UserRole.user,
      createdAt: DateTime.now(),
    );
    try {
      await _users.doc(firebaseUser.uid).set({
        'uid': firebaseUser.uid,
        'fullName': profile.fullName,
        'email': profile.email,
        'role': 'user',
        'createdAt': FieldValue.serverTimestamp(),
      });
      final savedDocument = await _users
          .doc(firebaseUser.uid)
          .get(const GetOptions(source: Source.server));
      if (!savedDocument.exists) {
        throw const AppServiceException(
          'Firestore did not confirm the user profile write.',
        );
      }
      final savedProfile = _userFromDocument(savedDocument);
      if (savedProfile.role != UserRole.user ||
          savedProfile.fullName != profile.fullName ||
          savedProfile.email != profile.email) {
        throw const AppServiceException(
          'The saved Firestore profile does not match the new user account.',
        );
      }
      _cachedProfile = savedProfile;
      return savedProfile;
    } catch (error) {
      try {
        await firebaseUser.delete();
      } on FirebaseAuthException catch (cleanupError) {
        await _auth.signOut();
        _cachedProfile = null;
        throw AppServiceException(
          'The account was created but its Firestore profile could not be '
          'saved. Remove the incomplete account in Firebase Authentication. '
          'Details: $error (cleanup: ${_authErrorMessage(cleanupError)})',
        );
      }
      await _auth.signOut();
      _cachedProfile = null;
      throw AppServiceException(
        '${_profileWriteErrorMessage(error)} The incomplete Authentication '
        'account was removed.',
      );
    }
  }

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw const AppServiceException(
          'Firebase Authentication did not return a user account.',
        );
      }
      final profile = await getUserById(firebaseUser.uid);
      if (profile == null) {
        await signOut();
        throw const AppServiceException(
          'Your account has no Firestore user profile. Contact the administrator.',
        );
      }
      return profile;
    } on AppServiceException {
      await signOut();
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AppServiceException(_authErrorMessage(error));
    } on FirebaseException catch (error) {
      await signOut();
      throw AppServiceException(
        'Could not retrieve your Firestore profile. Check Firestore setup and '
        'Security Rules. Details: ${error.message ?? error.code}',
      );
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    _cachedProfile = null;
  }

  @override
  Future<UserProfile?> getCurrentUserProfile() async {
    final uid = currentUserId;
    return uid == null ? null : getUserById(uid);
  }

  @override
  Future<UserProfile?> getUserById(String id) async {
    final document = await _users.doc(id).get();
    if (!document.exists) return null;
    final profile = _userFromDocument(document);
    if (profile.id == currentUserId) _cachedProfile = profile;
    return profile;
  }

  @override
  Future<List<UserProfile>> getAllUsers() async {
    final snapshot = await _users.get();
    return snapshot.docs.map(_userFromDocument).toList(growable: false);
  }

  UserProfile _userFromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    if (data == null) {
      throw const AppServiceException('The user profile document is empty.');
    }
    final role = switch (data['role']) {
      'owner' => UserRole.owner,
      'user' => UserRole.user,
      _ => throw const AppServiceException(
        'The user profile has a missing or invalid role.',
      ),
    };
    final uid = data['uid'];
    final fullName = data['fullName'];
    final email = data['email'];
    if (uid is! String ||
        uid != document.id ||
        fullName is! String ||
        email is! String) {
      throw const AppServiceException(
        'The user profile is missing required fields.',
      );
    }
    return UserProfile(
      id: uid,
      fullName: fullName,
      email: email,
      role: role,
      createdAt: _optionalDate(data['createdAt']),
    );
  }
}

class FirebaseMunicipalService implements MunicipalDataService {
  FirebaseMunicipalService({
    required this.authService,
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _taxRecords = (firestore ?? FirebaseFirestore.instance).collection(
         'taxRecords',
       ),
       _payments = (firestore ?? FirebaseFirestore.instance).collection(
         'payments',
       );

  final AuthService authService;
  final FirebaseFirestore _firestore;
  final CollectionReference<Map<String, dynamic>> _taxRecords;
  final CollectionReference<Map<String, dynamic>> _payments;

  @override
  Future<OwnerOverview> getOwnerOverview(int totalUsers) async {
    await _requireOwner();
    final records = await getAllTaxRecords();
    final payments = await getAllPayments();
    return OwnerOverview(
      totalUsers: totalUsers,
      totalTaxAmount: records.fold(
        0,
        (total, record) => total + record.record.amount,
      ),
      totalRevenue: payments.fold(
        0,
        (total, payment) => total + payment.amount,
      ),
      totalUnpaid: records.fold(0, (total, record) => total + record.balance),
    );
  }

  @override
  Stream<OwnerOverview> watchOwnerOverview() async* {
    await _requireOwner();
    yield* _taxRecords.snapshots().asyncMap((_) async {
      final users = await authService.getAllUsers();
      return getOwnerOverview(users.length);
    });
  }

  @override
  Future<List<TaxRecordDetails>> getAllTaxRecords() async {
    await _requireOwner();
    final snapshots = await _taxRecords.get();
    final users = await authService.getAllUsers();
    final usersById = {for (final user in users) user.id: user};
    return snapshots.docs
        .map(
          (document) => _taxDetailsFromDocument(
            document,
            usersById[document.data()['userId'] as String?],
          ),
        )
        .toList(growable: false);
  }

  @override
  Stream<List<TaxRecordDetails>> watchAllTaxRecords() async* {
    await _requireOwner();
    yield* _taxRecords.snapshots().asyncMap((_) => getAllTaxRecords());
  }

  @override
  Future<List<TaxRecordDetails>> getTaxRecordsForUser(String userId) async {
    await _requireUserScope(userId);
    final snapshots = await _taxRecords
        .where('userId', isEqualTo: userId)
        .get();
    final user = await authService.getUserById(userId);
    return snapshots.docs
        .map((document) => _taxDetailsFromDocument(document, user))
        .toList(growable: false);
  }

  @override
  Future<List<PaymentRecord>> getAllPayments() async {
    await _requireOwner();
    final snapshots = await _payments.get();
    return _sortPayments(snapshots.docs.map(_paymentFromDocument).toList());
  }

  @override
  Stream<List<PaymentRecord>> watchAllPayments() async* {
    await _requireOwner();
    yield* _payments.snapshots().asyncMap((_) => getAllPayments());
  }

  @override
  Future<List<PaymentRecord>> getPaymentsForUser(String userId) async {
    await _requireUserScope(userId);
    final snapshots = await _payments.where('userId', isEqualTo: userId).get();
    return _sortPayments(snapshots.docs.map(_paymentFromDocument).toList());
  }

  @override
  Future<void> saveTaxRecord(TaxRecord record) async {
    await _requireOwner();
    if (record.amount <= 0) {
      throw const AppServiceException('Tax amount must be greater than zero.');
    }
    final assignedUser = await authService.getUserById(record.userId);
    if (assignedUser == null) {
      throw const AppServiceException('Select a registered user.');
    }

    final isNew = record.id.isEmpty;
    final reference = isNew ? _taxRecords.doc() : _taxRecords.doc(record.id);
    final title = record.title.trim().isEmpty
        ? 'Municipal tax'
        : record.title.trim();
    final description = record.description.trim().isEmpty
        ? record.propertyAddress.trim()
        : record.description.trim();
    await _firestore.runTransaction((transaction) async {
      final existing = isNew ? null : await transaction.get(reference);
      if (!isNew && (existing == null || !existing.exists)) {
        throw const AppServiceException('The tax record no longer exists.');
      }

      final existingData = existing?.data();
      final amountPaid = existingData == null
          ? 0.0
          : _requiredDouble(existingData, 'amountPaid');
      if (record.amount < amountPaid) {
        throw const AppServiceException(
          'Tax amount cannot be less than payments already recorded.',
        );
      }

      final data = <String, Object?>{
        'userId': record.userId,
        'title': title,
        'description': description,
        'amount': record.amount,
        'amountPaid': amountPaid,
        'balance': record.amount - amountPaid,
        'status': _paymentStatus(record.amount, amountPaid),
        'createdAt': existingData?['createdAt'] ?? FieldValue.serverTimestamp(),
        if (record.dueDate != null)
          'dueDate': Timestamp.fromDate(record.dueDate!),
        if (existingData?.containsKey('lastPaymentId') == true)
          'lastPaymentId': existingData!['lastPaymentId'],
      };
      transaction.set(reference, data);
    });
  }

  @override
  Future<void> deleteTaxRecord(String recordId) async {
    await _requireOwner();
    final query = await _payments
        .where('taxRecordId', isEqualTo: recordId)
        .get();
    if (query.docs.length >= 500) {
      throw const AppServiceException(
        'This tax record has too many payments to delete atomically. '
        'Contact the system administrator.',
      );
    }
    final batch = _firestore.batch();
    for (final payment in query.docs) {
      batch.delete(payment.reference);
    }
    batch.delete(_taxRecords.doc(recordId));
    await batch.commit();
  }

  @override
  Future<String> recordPayment({
    required TaxRecordDetails taxRecord,
    required double amount,
    String paymentMethod = 'Manual',
  }) async {
    final uid = authService.currentUserId;
    if (uid == null) {
      throw const AppServiceException('Sign in to make a payment.');
    }
    final profile = await authService.getUserById(uid);
    if (profile == null ||
        (profile.role != UserRole.owner && uid != taxRecord.record.userId)) {
      throw const AppServiceException(
        'You can only pay tax records assigned to your account.',
      );
    }
    if (!amount.isFinite || amount <= 0) {
      throw const AppServiceException(
        'Payment amount must be greater than zero.',
      );
    }
    const paymentMethods = {
      'Manual',
      'Sahal',
      'Hormuud (EVC Plus)',
      'Telesom (ZAAD)',
      'Mastercard',
      'Waafi',
    };
    if (!paymentMethods.contains(paymentMethod)) {
      throw const AppServiceException('Select a supported payment method.');
    }
    final taxReference = _taxRecords.doc(taxRecord.record.id);
    final paymentReference = _payments.doc();
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(taxReference);
      if (!snapshot.exists) {
        throw const AppServiceException('The tax record no longer exists.');
      }
      final data = snapshot.data()!;
      if (profile.role != UserRole.owner && data['userId'] != uid) {
        throw const AppServiceException(
          'You can only pay tax records assigned to your account.',
        );
      }
      final taxAmount = _requiredDouble(data, 'amount');
      final amountPaid = _requiredDouble(data, 'amountPaid');
      final balance = (taxAmount - amountPaid).clamp(0, double.infinity);
      final overage = amount - balance;
      if (overage > 0.000001) {
        throw const AppServiceException(
          'Payment exceeds the remaining tax balance.',
        );
      }
      final paymentAmount = overage >= 0 ? balance : amount;
      final nextPaid = amountPaid + paymentAmount;
      final nextBalance = taxAmount - nextPaid;
      transaction.update(taxReference, {
        'amountPaid': nextPaid,
        'balance': nextBalance,
        'status': _paymentStatus(taxAmount, nextPaid),
        'lastPaymentId': paymentReference.id,
      });
      transaction.set(paymentReference, {
        'userId': data['userId'],
        'taxRecordId': taxReference.id,
        'amount': paymentAmount,
        'paymentMethod': paymentMethod,
        'referenceNumber': paymentReference.id,
        'transactionId': paymentReference.id,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
    return paymentReference.id;
  }

  TaxRecordDetails _taxDetailsFromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
    UserProfile? user,
  ) {
    final data = document.data();
    final userId = data['userId'];
    final title = data['title'];
    final description = data['description'];
    final amount = _requiredDouble(data, 'amount');
    final amountPaid = _requiredDouble(data, 'amountPaid');
    final dueDate = _optionalDate(data['dueDate']);
    if (userId is! String || title is! String || description is! String) {
      throw const AppServiceException(
        'A tax record is missing required fields.',
      );
    }
    final createdAt = _optionalDate(data['createdAt']);
    return TaxRecordDetails(
      record: TaxRecord(
        id: document.id,
        userId: userId,
        title: title,
        description: description,
        propertyAddress: description.isNotEmpty ? description : title,
        amount: amount,
        amountPaid: amountPaid,
        dueDate: dueDate,
        createdAt: createdAt,
      ),
      user: user,
      amountPaid: amountPaid,
    );
  }

  PaymentRecord _paymentFromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final userId = data['userId'];
    final taxRecordId = data['taxRecordId'];
    final paymentMethod = data['paymentMethod'];
    final referenceNumber = data['referenceNumber'] ?? '';
    final createdAt = _optionalDate(data['createdAt']);
    if (userId is! String ||
        taxRecordId is! String ||
        paymentMethod is! String ||
        referenceNumber is! String ||
        createdAt == null) {
      throw const AppServiceException(
        'A payment record is missing required fields.',
      );
    }
    return PaymentRecord(
      id: document.id,
      userId: userId,
      taxRecordId: taxRecordId,
      amount: _requiredDouble(data, 'amount'),
      paymentMethod: paymentMethod,
      referenceNumber: referenceNumber,
      paidAt: createdAt,
    );
  }

  Future<void> _requireOwner() async {
    final uid = authService.currentUserId;
    if (uid == null) {
      throw const AppServiceException('Sign in to access this information.');
    }
    final profile = await authService.getUserById(uid);
    if (profile?.role != UserRole.owner) {
      throw const AppServiceException(
        'This operation is available to the owner only.',
      );
    }
  }

  Future<void> _requireUserScope(String userId) async {
    final uid = authService.currentUserId;
    if (uid == null) {
      throw const AppServiceException('Sign in to access this information.');
    }
    if (uid == userId) return;
    final profile = await authService.getUserById(uid);
    if (profile?.role != UserRole.owner) {
      throw const AppServiceException(
        'You can only view your own tax and payment records.',
      );
    }
  }
}

List<PaymentRecord> _sortPayments(List<PaymentRecord> payments) {
  payments.sort((left, right) => left.paidAt.compareTo(right.paidAt));
  return List.unmodifiable(payments);
}

double _requiredDouble(Map<String, dynamic> data, String field) {
  final value = data[field];
  if (value is num) return value.toDouble();
  throw AppServiceException('Firestore field "$field" is missing or invalid.');
}

DateTime? _optionalDate(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

String _paymentStatus(double total, double paid) {
  if (paid >= total) return 'Paid';
  if (paid > 0) return 'Partially Paid';
  return 'Unpaid';
}

String _authErrorMessage(FirebaseAuthException error) {
  return switch (error.code) {
    'email-already-in-use' => 'An account already uses this email.',
    'invalid-email' => 'Enter a valid email address.',
    'weak-password' => 'Choose a stronger password.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => 'Incorrect email or password.',
    'user-disabled' => 'This account has been disabled.',
    'too-many-requests' => 'Too many attempts. Try again later.',
    'network-request-failed' => 'Check your internet connection and try again.',
    'operation-not-allowed' =>
      'Email/Password sign-in is not enabled in Firebase Authentication.',
    _ => error.message ?? 'Firebase Authentication failed (${error.code}).',
  };
}

String _profileWriteErrorMessage(Object error) {
  if (error is FirebaseException) {
    final detail = error.message ?? error.code;
    return switch (error.code) {
      'permission-denied' =>
        'Firestore denied creating or verifying users/{uid}. Publish rules '
            'that permit an authenticated user to create their own profile with '
            'role "user". Details: $detail',
      'failed-precondition' =>
        'Firestore is not ready for this project. Create its database and '
            'enable the Cloud Firestore API. Details: $detail',
      'unavailable' =>
        'Firestore is unavailable. Check the connection and try again. '
            'Details: $detail',
      _ =>
        'Could not save or verify the Firestore user profile. '
            'Details: $detail',
    };
  }
  return 'Could not save or verify the Firestore user profile. Details: $error';
}
