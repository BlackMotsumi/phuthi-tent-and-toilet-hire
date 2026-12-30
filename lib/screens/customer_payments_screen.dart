
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/supabase_service.dart';
import '../theme/app_colors.dart';

class CustomerPaymentsScreen extends StatefulWidget {
  const CustomerPaymentsScreen({super.key});

  @override
  State<CustomerPaymentsScreen> createState() =>
      _CustomerPaymentsScreenState();
}

class _CustomerPaymentsScreenState
    extends State<CustomerPaymentsScreen> {
  Map<String, dynamic>? _bankDetails;

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadBankDetails();
  }

  Future<void> _loadBankDetails() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      debugPrint('PHUTHI: Loading active customer banking details...');

      final result = await SupabaseService.client
          .from('payment_settings')
          .select(
            'bank_name, account_holder, account_number, '
            'account_type, branch_code, payment_reference',
          )
          .eq('is_active', true)
          .maybeSingle();

      if (!mounted) return;

      setState(() {
        _bankDetails = result;
        _isLoading = false;
      });

      debugPrint(
        'PHUTHI: Banking details loaded: ${result != null}',
      );
    } catch (error, stackTrace) {
      debugPrint('PHUTHI BANK DETAILS ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });
    }
  }

  String _value(String key) {
    return _bankDetails?[key]?.toString().trim() ?? '';
  }

  Future<void> _copyText(
    String value,
    String label,
  ) async {
    if (value.trim().isEmpty) return;

    await Clipboard.setData(
      ClipboardData(text: value.trim()),
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied successfully.'),
        duration: const Duration(seconds: 2),
        backgroundColor: AppColors.primaryBlue,
      ),
    );
  }

  Future<void> _copyAllDetails() async {
    if (_bankDetails == null) return;

    final lines = <String>[
      'PHUTHI TENT AND TOILET HIRE - BANKING DETAILS',
      '',
      'Bank: ${_value('bank_name')}',
      'Account holder: ${_value('account_holder')}',
      'Account number: ${_value('account_number')}',
      if (_value('account_type').isNotEmpty)
        'Account type: ${_value('account_type')}',
      if (_value('branch_code').isNotEmpty)
        'Branch code: ${_value('branch_code')}',
      if (_value('payment_reference').isNotEmpty)
        'Payment reference: ${_value('payment_reference')}',
    ];

    await _copyText(
      lines.join('\n'),
      'All banking details',
    );
  }

  Widget _buildDetailCard({
    required String label,
    required String value,
    required IconData icon,
    bool highlight = false,
  }) {
    if (value.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 15,
      ),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.primaryBlue.withValues(alpha: 0.07)
            : AppColors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: highlight
              ? AppColors.primaryBlue.withValues(alpha: 0.25)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: AppColors.primaryBlue,
            size: 22,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 5),
                SelectableText(
                  value,
                  style: TextStyle(
                    fontSize: highlight ? 17 : 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryBlue,
                    letterSpacing: highlight ? 0.5 : 0,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy $label',
            onPressed: () => _copyText(value, label),
            icon: const Icon(
              Icons.copy_rounded,
              color: AppColors.primaryBlue,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.account_balance_outlined,
              size: 65,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 18),
            const Text(
              'Banking details not available',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'PHUTHI has not made an active bank account '
              'available yet. Please contact us for payment '
              'information.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _loadBankDetails,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 55,
              color: AppColors.primaryRed,
            ),
            const SizedBox(height: 14),
            const Text(
              'Unable to load banking details',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage ?? 'An unexpected error occurred.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadBankDetails,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBankDetails() {
    return RefreshIndicator(
      onRefresh: _loadBankDetails,
      color: AppColors.primaryBlue,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primaryBlue,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.account_balance,
                  color: Colors.white,
                  size: 35,
                ),
                SizedBox(height: 15),
                Text(
                  'PHUTHI BANK ACCOUNT',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Use the account details below when making '
                  'payment for your booking.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 23),

          const Text(
            'Banking information',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryBlue,
            ),
          ),

          const SizedBox(height: 14),

          _buildDetailCard(
            label: 'Bank name',
            value: _value('bank_name'),
            icon: Icons.account_balance_outlined,
          ),

          _buildDetailCard(
            label: 'Account holder',
            value: _value('account_holder'),
            icon: Icons.person_outline,
          ),

          _buildDetailCard(
            label: 'Account number',
            value: _value('account_number'),
            icon: Icons.numbers,
            highlight: true,
          ),

          _buildDetailCard(
            label: 'Account type',
            value: _value('account_type'),
            icon: Icons.credit_card_outlined,
          ),

          _buildDetailCard(
            label: 'Branch code',
            value: _value('branch_code'),
            icon: Icons.location_on_outlined,
          ),

          if (_value('payment_reference').isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5F5),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: AppColors.primaryRed.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        color: AppColors.primaryRed,
                      ),
                      SizedBox(width: 9),
                      Text(
                        'Payment reference',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _value('payment_reference'),
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _copyText(
                        _value('payment_reference'),
                        'Payment reference',
                      ),
                      icon: const Icon(Icons.copy, size: 17),
                      label: const Text('Copy reference'),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 20),

          SizedBox(
            height: 53,
            child: ElevatedButton.icon(
              onPressed: _copyAllDetails,
              icon: const Icon(Icons.copy_all),
              label: const Text(
                'COPY ALL BANKING DETAILS',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),

          const SizedBox(height: 18),

          const Text(
            'Please make sure that you use the correct payment '
            'reference when making your deposit. You can submit '
            'your proof of payment through your existing booking '
            'payment section.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.6,
              color: AppColors.textSecondary,
            ),
          ),

          const SizedBox(height: 25),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('PAYMENT DETAILS'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.primaryBlue,
              ),
            )
          : _errorMessage != null
              ? _buildErrorState()
              : _bankDetails == null
                  ? _buildEmptyState()
                  : _buildBankDetails(),
    );
  }
}
