import 'package:flutter/material.dart';

import '../models.dart';
import '../services/app_services.dart';
import 'auth_screens.dart';
import 'payment_screen.dart';

class UserDashboard extends StatefulWidget {
  const UserDashboard({
    required this.user,
    required this.authService,
    required this.municipalService,
    super.key,
  });

  final UserProfile user;
  final AuthService authService;
  final MunicipalDataService municipalService;

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard> {
  int _selectedIndex = 0;
  int _refreshKey = 0;

  Future<void> _openPayment(List<TaxRecordDetails> records) async {
    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => SimulatedPaymentScreen(
          user: widget.user,
          records: records,
          municipalService: widget.municipalService,
        ),
      ),
    );
    if (paid == true && mounted) setState(() => _refreshKey++);
  }

  Future<void> _logout() async {
    await widget.authService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => WelcomeScreen(
          authService: widget.authService,
          municipalService: widget.municipalService,
        ),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _UserHomePage(
        key: ValueKey('home-$_refreshKey'),
        user: widget.user,
        municipalService: widget.municipalService,
        onOpenTaxRecords: () => setState(() => _selectedIndex = 1),
        onPayNow: _openPayment,
      ),
      _UserTaxPage(
        key: ValueKey('tax-$_refreshKey'),
        user: widget.user,
        municipalService: widget.municipalService,
      ),
      _UserPaymentsPage(
        key: ValueKey('payments-$_refreshKey'),
        user: widget.user,
        municipalService: widget.municipalService,
      ),
      _UserProfilePage(user: widget.user, onLogout: _logout),
    ];
    const destinations = [
      NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        label: 'Home',
      ),
      NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        label: 'Taxes',
      ),
      NavigationDestination(icon: Icon(Icons.history), label: 'Payments'),
      NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('My municipal account'),
        actions: [
          IconButton(
            tooltip: 'Log out',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(child: pages[_selectedIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        destinations: destinations,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
            _refreshKey++;
          });
        },
      ),
    );
  }
}

class _UserHomePage extends StatelessWidget {
  const _UserHomePage({
    required this.user,
    required this.municipalService,
    required this.onOpenTaxRecords,
    required this.onPayNow,
    super.key,
  });

  final UserProfile user;
  final MunicipalDataService municipalService;
  final VoidCallback onOpenTaxRecords;
  final ValueChanged<List<TaxRecordDetails>> onPayNow;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TaxRecordDetails>>(
      future: municipalService.getTaxRecordsForUser(user.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _ErrorPanel(message: '${snapshot.error}');
        if (!snapshot.hasData) return const _LoadingPanel();
        final records = snapshot.data!;
        final total = records.fold<double>(
          0,
          (sum, item) => sum + item.record.amount,
        );
        final paid = records.fold<double>(
          0,
          (sum, item) => sum + item.amountPaid,
        );
        final balance = records.fold<double>(
          0,
          (sum, item) => sum + item.balance,
        );
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF104B3B), Color(0xFF1E8062)],
                ),
                borderRadius: BorderRadius.circular(26),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1F104B3B),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Welcome, ${user.fullName}',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Here is a summary of your municipal tax account.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Colors.white,
                      size: 27,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _SummaryCard(
              title: 'Total tax amount',
              amount: total,
              icon: Icons.receipt_long_outlined,
              color: const Color(0xFF176B45),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SmallSummaryCard(
                    title: 'Amount paid',
                    amount: paid,
                    icon: Icons.check_circle_outline,
                    color: const Color(0xFF34845D),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SmallSummaryCard(
                    title: 'Balance',
                    amount: balance,
                    icon: Icons.account_balance_wallet_outlined,
                    color: const Color(0xFFC17A28),
                  ),
                ),
              ],
            ),
            if (balance > 0) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => onPayNow(records),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Pay now'),
              ),
            ],
            const SizedBox(height: 20),
            _SectionHeader(
              title: 'My tax records',
              actionLabel: 'View all',
              onAction: onOpenTaxRecords,
            ),
            if (records.isEmpty)
              const _EmptyPanel(
                icon: Icons.receipt_long_outlined,
                message: 'No tax records have been assigned to your account.',
              )
            else
              ...records.take(3).map((item) => _TaxRecordCard(details: item)),
          ],
        );
      },
    );
  }
}

class _UserTaxPage extends StatelessWidget {
  const _UserTaxPage({
    required this.user,
    required this.municipalService,
    super.key,
  });

  final UserProfile user;
  final MunicipalDataService municipalService;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TaxRecordDetails>>(
      future: municipalService.getTaxRecordsForUser(user.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _ErrorPanel(message: '${snapshot.error}');
        if (!snapshot.hasData) return const _LoadingPanel();
        final records = snapshot.data!;
        if (records.isEmpty) {
          return const _EmptyPanel(
            icon: Icons.receipt_long_outlined,
            message: 'No tax records have been assigned to your account.',
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'My tax records',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ...records.map((item) => _TaxRecordCard(details: item)),
          ],
        );
      },
    );
  }
}

class _UserPaymentsPage extends StatelessWidget {
  const _UserPaymentsPage({
    required this.user,
    required this.municipalService,
    super.key,
  });

  final UserProfile user;
  final MunicipalDataService municipalService;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PaymentRecord>>(
      future: municipalService.getPaymentsForUser(user.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _ErrorPanel(message: '${snapshot.error}');
        if (!snapshot.hasData) return const _LoadingPanel();
        final payments = snapshot.data!;
        if (payments.isEmpty) {
          return const _EmptyPanel(
            icon: Icons.history,
            message: 'Your payment history will appear here.',
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'My payment history',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ...payments.reversed.map(
              (payment) => _PaymentCard(payment: payment),
            ),
          ],
        );
      },
    );
  }
}

class _UserProfilePage extends StatelessWidget {
  const _UserProfilePage({required this.user, required this.onLogout});

  final UserProfile user;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'My profile',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .primaryContainer,
                  child: Icon(
                    Icons.person_outline,
                    size: 32,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  user.fullName,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(user.email),
                const Divider(height: 28),
                const _MunicipalAccountNote(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout),
          label: const Text('Logout'),
        ),
      ],
    );
  }
}

class OwnerDashboard extends StatefulWidget {
  const OwnerDashboard({
    required this.authService,
    required this.municipalService,
    super.key,
  });

  final AuthService authService;
  final MunicipalDataService municipalService;

  @override
  State<OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<OwnerDashboard> {
  int _selectedIndex = 0;
  int _refreshKey = 0;

  void _refresh() => setState(() => _refreshKey++);

  Future<void> _logout() async {
    await widget.authService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => WelcomeScreen(
          authService: widget.authService,
          municipalService: widget.municipalService,
        ),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _OwnerOverviewPage(
        key: ValueKey('overview-$_refreshKey'),
        municipalService: widget.municipalService,
        onOpenRecords: () => setState(() => _selectedIndex = 2),
      ),
      _OwnerUsersPage(
        key: ValueKey('users-$_refreshKey'),
        authService: widget.authService,
      ),
      _OwnerTaxRecordsPage(
        key: ValueKey('records-$_refreshKey'),
        authService: widget.authService,
        municipalService: widget.municipalService,
        onChanged: _refresh,
      ),
      _OwnerPaymentsPage(
        key: ValueKey('payments-$_refreshKey'),
        authService: widget.authService,
        municipalService: widget.municipalService,
      ),
    ];
    const destinations = [
      NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        label: 'Overview',
      ),
      NavigationDestination(icon: Icon(Icons.people_outline), label: 'Users'),
      NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        label: 'Taxes',
      ),
      NavigationDestination(
        icon: Icon(Icons.payments_outlined),
        label: 'Payments',
      ),
    ];
    final titles = [
      'Owner dashboard',
      'Registered users',
      'Tax records',
      'Payments',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_selectedIndex]),
        actions: [
          IconButton(
            tooltip: 'Log out',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(child: pages[_selectedIndex]),
      floatingActionButton: _selectedIndex == 2
          ? FloatingActionButton.extended(
              onPressed: () async {
                final changed = await showDialog<bool>(
                  context: context,
                  builder: (_) => _TaxRecordForm(
                    authService: widget.authService,
                    municipalService: widget.municipalService,
                  ),
                );
                if (changed == true) _refresh();
              },
              icon: const Icon(Icons.add),
              label: const Text('Add tax record'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        destinations: destinations,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
            _refreshKey++;
          });
        },
      ),
    );
  }
}

class _OwnerOverviewPage extends StatelessWidget {
  const _OwnerOverviewPage({
    required this.municipalService,
    required this.onOpenRecords,
    super.key,
  });

  final MunicipalDataService municipalService;
  final VoidCallback onOpenRecords;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<OwnerOverview>(
      stream: municipalService.watchOwnerOverview(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _ErrorPanel(message: '${snapshot.error}');
        if (!snapshot.hasData) return const _LoadingPanel();
        final overview = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF104B3B), Color(0xFF1E8062)],
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Municipal revenue overview',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'A live snapshot of your municipal tax register.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.insights_rounded,
                    color: Color(0xFFD8F0E4),
                    size: 34,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760 ? 4 : 2;
                final aspectRatio = constraints.maxWidth >= 760
                    ? 1.8
                    : constraints.maxWidth < 360
                    ? 1.0
                    : 1.16;
                return GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: aspectRatio,
                  children: [
                    _StatCard(
                      label: 'Registered users',
                      value: '${overview.totalUsers}',
                      icon: Icons.people_alt_outlined,
                      color: const Color(0xFF176B55),
                    ),
                    _StatCard(
                      label: 'Total tax',
                      value: _money(overview.totalTaxAmount),
                      icon: Icons.receipt_long_outlined,
                      color: const Color(0xFF427A9B),
                    ),
                    _StatCard(
                      label: 'Revenue collected',
                      value: _money(overview.totalRevenue),
                      icon: Icons.trending_up_rounded,
                      color: const Color(0xFF34845D),
                    ),
                    _StatCard(
                      label: 'Outstanding balance',
                      value: _money(overview.totalUnpaid),
                      icon: Icons.account_balance_wallet_outlined,
                      color: const Color(0xFFC17A28),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onOpenRecords,
              icon: const Icon(Icons.receipt_long_rounded),
              label: const Text('Manage tax records'),
            ),
          ],
        );
      },
    );
  }
}

class _OwnerUsersPage extends StatelessWidget {
  const _OwnerUsersPage({required this.authService, super.key});

  final AuthService authService;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<UserProfile>>(
      future: authService.getAllUsers(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _ErrorPanel(message: '${snapshot.error}');
        if (!snapshot.hasData) return const _LoadingPanel();
        final users = snapshot.data!;
        if (users.isEmpty) {
          return const _EmptyPanel(
            icon: Icons.people_outline,
            message: 'No registered users yet.',
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              '${users.length} registered ${users.length == 1 ? 'user' : 'users'}',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            ...users.map(
              (user) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primaryContainer,
                    child: const Icon(Icons.person_outline),
                  ),
                  title: Text(user.fullName),
                  subtitle: Text(user.email),
                  trailing: Text(
                    user.role == UserRole.owner ? 'Owner' : 'User',
                    style: TextStyle(
                      color: user.role == UserRole.owner
                          ? Theme.of(context).colorScheme.primary
                          : const Color(0xFF64756B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OwnerTaxRecordsPage extends StatelessWidget {
  const _OwnerTaxRecordsPage({
    required this.authService,
    required this.municipalService,
    required this.onChanged,
    super.key,
  });

  final AuthService authService;
  final MunicipalDataService municipalService;
  final VoidCallback onChanged;

  Future<void> _editRecord(
    BuildContext context,
    TaxRecordDetails details,
  ) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _TaxRecordForm(
        authService: authService,
        municipalService: municipalService,
        details: details,
      ),
    );
    if (changed == true) onChanged();
  }

  Future<void> _deleteRecord(
    BuildContext context,
    TaxRecordDetails details,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete tax record?'),
        content: Text(
          'This will also remove payments for ${details.record.propertyAddress}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await municipalService.deleteTaxRecord(details.record.id);
      onChanged();
    } catch (error) {
      if (context.mounted) {
        _showSnack(context, 'Could not delete record: $error');
      }
    }
  }

  Future<void> _recordPayment(
    BuildContext context,
    TaxRecordDetails details,
  ) async {
    if (details.balance <= 0) {
      _showSnack(context, 'This tax record is already paid.');
      return;
    }
    final amount = await showDialog<double>(
      context: context,
      builder: (_) => _PaymentForm(maxAmount: details.balance),
    );
    if (amount == null) return;
    try {
      await municipalService.recordPayment(taxRecord: details, amount: amount);
      onChanged();
    } catch (error) {
      if (context.mounted) {
        _showSnack(context, 'Could not record payment: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<TaxRecordDetails>>(
      stream: municipalService.watchAllTaxRecords(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _ErrorPanel(message: '${snapshot.error}');
        if (!snapshot.hasData) return const _LoadingPanel();
        final records = snapshot.data!;
        if (records.isEmpty) {
          return const _EmptyPanel(
            icon: Icons.receipt_long_outlined,
            message: 'No tax records yet. Use “Add tax record” to create one.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
          children: [
            ...records.map(
              (details) => Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  child: Column(
                    children: [
                      _TaxRecordCard(details: details),
                      const Divider(height: 1),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: () => _editRecord(context, details),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Edit'),
                          ),
                          TextButton.icon(
                            onPressed: () => _recordPayment(context, details),
                            icon: const Icon(Icons.payments_outlined, size: 18),
                            label: const Text('Record payment'),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Delete tax record',
                            onPressed: () => _deleteRecord(context, details),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OwnerPaymentsPage extends StatelessWidget {
  const _OwnerPaymentsPage({
    required this.authService,
    required this.municipalService,
    super.key,
  });

  final AuthService authService;
  final MunicipalDataService municipalService;

  Stream<List<_PaymentDisplay>> _watchPayments() =>
      municipalService.watchAllPayments().asyncMap((payments) async {
        final users = await authService.getAllUsers();
        final records = await municipalService.getAllTaxRecords();
        final usersById = {for (final user in users) user.id: user};
        final recordsById = {
          for (final item in records)
            item.record.id: item.record.propertyAddress,
        };
        return [
          for (final payment in payments)
            _PaymentDisplay(
              payment: payment,
              user: usersById[payment.userId],
              propertyAddress: recordsById[payment.taxRecordId] ?? 'Tax record',
            ),
        ];
      });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<_PaymentDisplay>>(
      stream: _watchPayments(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _ErrorPanel(message: '${snapshot.error}');
        if (!snapshot.hasData) return const _LoadingPanel();
        final entries = snapshot.data!.reversed.toList();
        if (entries.isEmpty) {
          return const _EmptyPanel(
            icon: Icons.payments_outlined,
            message: 'No payments have been recorded yet.',
          );
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Payment history',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ...entries.map(
              (entry) => Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.payments_outlined),
                  ),
                  title: Text(_money(entry.payment.amount)),
                  subtitle: Text(
                    '${entry.user?.fullName ?? entry.user?.email ?? 'User'} • '
                    '${entry.propertyAddress}\n'
                    '${entry.payment.paymentMethod} • '
                    '${_date(entry.payment.paidAt)}\n'
                    'Transaction ${entry.payment.transactionId}',
                  ),
                  isThreeLine: true,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TaxRecordForm extends StatefulWidget {
  const _TaxRecordForm({
    required this.authService,
    required this.municipalService,
    this.details,
  });

  final AuthService authService;
  final MunicipalDataService municipalService;
  final TaxRecordDetails? details;

  @override
  State<_TaxRecordForm> createState() => _TaxRecordFormState();
}

class _TaxRecordFormState extends State<_TaxRecordForm> {
  final _formKey = GlobalKey<FormState>();
  final _addressController = TextEditingController();
  final _amountController = TextEditingController();
  List<UserProfile> _users = [];
  String? _selectedUserId;
  DateTime? _dueDate;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final details = widget.details;
    if (details != null) {
      _addressController.text = details.record.propertyAddress;
      _amountController.text = details.record.amount.toStringAsFixed(2);
      _selectedUserId = details.record.userId;
      _dueDate = details.record.dueDate;
    } else {
      _dueDate = DateTime.now().add(const Duration(days: 30));
    }
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    try {
      final users = await widget.authService.getAllUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
        if (_selectedUserId == null && users.isNotEmpty) {
          _selectedUserId = users.first.id;
        }
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = '$error';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _addressController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _selectDueDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 20),
    );
    if (selected != null) setState(() => _dueDate = selected);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final date = _dueDate;
    if (date == null) {
      _showSnack(context, 'Select a due date.');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.municipalService.saveTaxRecord(
        TaxRecord(
          id: widget.details?.record.id ?? '',
          userId: _selectedUserId!,
          propertyAddress: _addressController.text.trim(),
          amount: double.parse(_amountController.text.trim()),
          dueDate: date,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) _showSnack(context, 'Could not save tax record: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.details != null;
    return AlertDialog(
      title: Text(editing ? 'Edit tax record' : 'Add tax record'),
      content: SizedBox(
        width: 440,
        child: _loading
            ? const SizedBox(
                height: 100,
                child: Center(child: CircularProgressIndicator()),
              )
            : _loadError != null
            ? Text('Could not load users: $_loadError')
            : _users.isEmpty
            ? const Text('Register a user before adding a tax record.')
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _selectedUserId,
                        decoration: const InputDecoration(
                          labelText: 'Assign to user',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        items: _users
                            .map(
                              (user) => DropdownMenuItem(
                                value: user.id,
                                child: Text(
                                  user.fullName,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _selectedUserId = value),
                        validator: (value) =>
                            value == null ? 'Select a user.' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          labelText: 'Property / tax description',
                          prefixIcon: Icon(Icons.home_work_outlined),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Enter a property or tax description.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Tax amount',
                          prefixText: '\$ ',
                        ),
                        validator: (value) {
                          final amount = double.tryParse(value?.trim() ?? '');
                          if (amount == null || amount <= 0) {
                            return 'Enter an amount greater than zero.';
                          }
                          if (editing && amount < widget.details!.amountPaid) {
                            return 'Amount cannot be below payments already recorded.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _selectDueDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(
                          _dueDate == null
                              ? 'Select due date'
                              : 'Due ${_date(_dueDate!)}',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving || _loading || _users.isEmpty || _loadError != null
              ? null
              : _save,
          child: _saving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm({required this.maxAmount});

  final double maxAmount;

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Record payment'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _amountController,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Payment amount',
            prefixText: '\$ ',
            helperText: 'Remaining: ${_money(widget.maxAmount)}',
          ),
          validator: (value) {
            final amount = double.tryParse(value?.trim() ?? '');
            if (amount == null || amount <= 0) {
              return 'Enter an amount greater than zero.';
            }
            if (amount > widget.maxAmount) {
              return 'Amount exceeds the remaining balance.';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, double.parse(_amountController.text.trim()));
          },
          child: const Text('Record'),
        ),
      ],
    );
  }
}

class _TaxRecordCard extends StatelessWidget {
  const _TaxRecordCard({required this.details});

  final TaxRecordDetails details;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (details.paymentStatus) {
      'Paid' => const Color(0xFF2E7D52),
      'Partially Paid' => const Color(0xFFB36A1F),
      _ => const Color(0xFFB24A43),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.home_work_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        details.record.propertyAddress,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (details.user != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Assigned to ${details.user!.fullName}',
                          style: const TextStyle(
                            color: Color(0xFF64756B),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                _StatusPill(status: details.paymentStatus, color: statusColor),
              ],
            ),
            const SizedBox(height: 12),
            _KeyValue(
              label: 'Tax amount',
              value: _money(details.record.amount),
            ),
            _KeyValue(label: 'Paid', value: _money(details.amountPaid)),
            _KeyValue(label: 'Remaining', value: _money(details.balance)),
            _KeyValue(
              label: 'Due date',
              value: details.record.dueDate == null
                  ? 'Not set'
                  : _date(details.record.dueDate!),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment});

  final PaymentRecord payment;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: const Icon(Icons.check),
        ),
        title: Text(_money(payment.amount)),
        subtitle: Text(
          '${payment.paymentMethod} • ${_date(payment.paidAt)}\n'
          'Transaction ${payment.transactionId}',
        ),
        isThreeLine: true,
      ),
    );
  }
}

class _PaymentDisplay {
  const _PaymentDisplay({
    required this.payment,
    required this.user,
    required this.propertyAddress,
  });

  final PaymentRecord payment;
  final UserProfile? user;
  final String propertyAddress;
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.amount,
    required this.icon,
    required this.color,
  });

  final String title;
  final double amount;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.zero,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                color,
                Color.lerp(color, const Color(0xFF103D32), 0.25)!,
              ],
            ),
          ),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _money(amount),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallSummaryCard extends StatelessWidget {
  const _SmallSummaryCard({
    required this.title,
    required this.amount,
    required this.icon,
    required this.color,
  });

  final String title;
  final double amount;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(color: Color(0xFF64756B))),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _money(amount),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth >= 200;
        final iconBadge = Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: color, size: 21),
        );
        final details = Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF64756B),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        );
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: horizontal
                ? Row(
                    children: [
                      iconBadge,
                      const SizedBox(width: 10),
                      Expanded(child: details),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [iconBadge, const Spacer(), details],
                  ),
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    );
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF64756B)),
            ),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.color});

  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _LoadingPanel extends StatelessWidget {
  const _LoadingPanel();

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: const Color(0xFF84938A)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF64756B), height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Something went wrong: $message',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFB24A43)),
        ),
      ),
    );
  }
}

class _MunicipalAccountNote extends StatelessWidget {
  const _MunicipalAccountNote();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Municipal tax data and account details.',
      textAlign: TextAlign.center,
      style: TextStyle(color: Color(0xFF74847A), fontSize: 12, height: 1.4),
    );
  }
}

String _money(double amount) => '\$${amount.toStringAsFixed(2)}';

String _date(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

void _showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
