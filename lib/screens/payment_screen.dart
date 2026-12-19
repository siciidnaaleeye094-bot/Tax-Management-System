import 'package:flutter/material.dart';

import '../models.dart';
import '../services/app_services.dart';

class SimulatedPaymentScreen extends StatefulWidget {
  const SimulatedPaymentScreen({
    required this.user,
    required this.records,
    required this.municipalService,
    super.key,
  });

  final UserProfile user;
  final List<TaxRecordDetails> records;
  final MunicipalDataService municipalService;

  @override
  State<SimulatedPaymentScreen> createState() => _SimulatedPaymentScreenState();
}

class _SimulatedPaymentScreenState extends State<SimulatedPaymentScreen> {
  static const _methods = [
    'Sahal',
    'Hormuud (EVC Plus)',
    'Telesom (ZAAD)',
    'Mastercard',
    'Waafi',
  ];

  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  late List<TaxRecordDetails> _unpaidRecords;
  TaxRecordDetails? _selectedRecord;
  String? _selectedMethod;

  @override
  void initState() {
    super.initState();
    _unpaidRecords = widget.records
        .where((record) => record.balance > 0)
        .toList();
    _selectedRecord = _unpaidRecords.isEmpty ? null : _unpaidRecords.first;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final record = _selectedRecord!;
    final amount = double.parse(_amountController.text.trim());
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _PaymentConfirmationScreen(
          user: widget.user,
          record: record,
          amount: amount,
          paymentMethod: _selectedMethod!,
          municipalService: widget.municipalService,
        ),
      ),
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unpaidRecords.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pay tax')),
        body: const Center(child: Text('There is no outstanding tax balance.')),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Pay tax')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Demonstration only. This payment is simulated; no '
                        'money is transferred.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Choose tax record',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<TaxRecordDetails>(
                initialValue: _selectedRecord,
                decoration: const InputDecoration(
                  labelText: 'Outstanding tax',
                  prefixIcon: Icon(Icons.receipt_long_outlined),
                ),
                items: _unpaidRecords
                    .map(
                      (record) => DropdownMenuItem(
                        value: record,
                        child: Text(
                          '${record.record.propertyAddress} • '
                          '${_paymentMoney(record.balance)} due',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (record) => setState(() {
                  _selectedRecord = record;
                  _formKey.currentState?.validate();
                }),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount to pay',
                  prefixText: '\$ ',
                  helperText:
                      'Outstanding: '
                      '${_paymentMoney(_selectedRecord!.balance)}',
                ),
                validator: (value) {
                  final amount = double.tryParse(value?.trim() ?? '');
                  if (amount == null || !amount.isFinite || amount <= 0) {
                    return 'Enter an amount greater than zero.';
                  }
                  if (amount - _selectedRecord!.balance > 0.000001) {
                    return 'Amount exceeds the outstanding balance.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 22),
              Text(
                'Select payment method',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _methods
                    .map(
                      (method) => ChoiceChip(
                        label: Text(method),
                        selected: _selectedMethod == method,
                        onSelected: (_) =>
                            setState(() => _selectedMethod = method),
                      ),
                    )
                    .toList(),
              ),
              if (_selectedMethod == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(
                    'Select a payment method.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.lock_outline),
                label: const Text('Pay'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentConfirmationScreen extends StatefulWidget {
  const _PaymentConfirmationScreen({
    required this.user,
    required this.record,
    required this.amount,
    required this.paymentMethod,
    required this.municipalService,
  });

  final UserProfile user;
  final TaxRecordDetails record;
  final double amount;
  final String paymentMethod;
  final MunicipalDataService municipalService;

  @override
  State<_PaymentConfirmationScreen> createState() =>
      _PaymentConfirmationScreenState();
}

class _PaymentConfirmationScreenState
    extends State<_PaymentConfirmationScreen> {
  bool _saving = false;
  String? _transactionId;
  String? _errorMessage;

  Future<void> _confirmPayment() async {
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      final transactionId = await widget.municipalService.recordPayment(
        taxRecord: widget.record,
        amount: widget.amount,
        paymentMethod: widget.paymentMethod,
      );
      if (mounted) setState(() => _transactionId = transactionId);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = '$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final completed = _transactionId != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(completed ? 'Payment complete' : 'Confirm payment'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(
              completed ? Icons.check_circle_outline : Icons.receipt_long,
              size: 56,
              color: completed
                  ? const Color(0xFF34845D)
                  : Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              completed
                  ? 'Simulated payment successful'
                  : 'Review your payment',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'No real money has been transferred.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    _ConfirmationRow(
                      label: 'Tax record',
                      value: widget.record.record.propertyAddress,
                    ),
                    _ConfirmationRow(
                      label: 'Payment method',
                      value: widget.paymentMethod,
                    ),
                    _ConfirmationRow(
                      label: 'Amount',
                      value: _paymentMoney(widget.amount),
                    ),
                    if (completed)
                      _ConfirmationRow(
                        label: 'Transaction ID',
                        value: _transactionId!,
                      ),
                  ],
                ),
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                'Could not save payment: $_errorMessage',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _saving
                  ? null
                  : completed
                  ? () => Navigator.of(context).pop(true)
                  : _confirmPayment,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(completed ? 'Done' : 'Confirm simulated payment'),
            ),
            if (!completed) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context, false),
                child: const Text('Go back'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ConfirmationRow extends StatelessWidget {
  const _ConfirmationRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF64756B)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

String _paymentMoney(double amount) => '\$${amount.toStringAsFixed(2)}';
