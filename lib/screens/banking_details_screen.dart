
import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../theme/app_colors.dart';

class BankingDetailsScreen extends StatefulWidget {
  const BankingDetailsScreen({super.key});

  @override
  State<BankingDetailsScreen> createState() =>
      _BankingDetailsScreenState();
}

class _BankingDetailsScreenState extends State<BankingDetailsScreen> {
  final _formKey = GlobalKey<FormState>();

  final _bankNameController = TextEditingController();
  final _accountHolderController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _branchCodeController = TextEditingController();
  final _referenceController = TextEditingController();

  static const List<String> _accountTypes = [
    'Cheque',
    'Savings',
    'Transmission',
    'Business',
    'Other',
  ];

  String? _accountType;
  String? _settingsId;
  bool _isActive = true;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _bankNameController.dispose();
    _accountHolderController.dispose();
    _accountNumberController.dispose();
    _branchCodeController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await SupabaseService.client
          .from('payment_settings')
          .select()
          .maybeSingle();

      if (!mounted) return;

      if (result != null) {
        _settingsId = result['id']?.toString();
        _bankNameController.text =
            result['bank_name']?.toString() ?? '';
        _accountHolderController.text =
            result['account_holder']?.toString() ?? '';
        _accountNumberController.text =
            result['account_number']?.toString() ?? '';
        _branchCodeController.text =
            result['branch_code']?.toString() ?? '';
        _referenceController.text =
            result['payment_reference']?.toString() ?? '';

        final savedType = result['account_type']?.toString();

        _accountType = _accountTypes.contains(savedType)
            ? savedType
            : (savedType == null || savedType.isEmpty
                ? null
                : 'Other');

        _isActive = result['is_active'] == true;
      } else {
        _settingsId = null;
        _clearForm();
      }
    } catch (error) {
      if (mounted) {
        _errorMessage = error.toString();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _clearForm() {
    _bankNameController.clear();
    _accountHolderController.clear();
    _accountNumberController.clear();
    _branchCodeController.clear();
    _referenceController.clear();
    _accountType = null;
    _isActive = true;
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final data = {
        'bank_name': _bankNameController.text.trim(),
        'account_holder': _accountHolderController.text.trim(),
        'account_number': _accountNumberController.text.trim(),
        'account_type': _accountType,
        'branch_code': _branchCodeController.text.trim().isEmpty
            ? null
            : _branchCodeController.text.trim(),
        'payment_reference':
            _referenceController.text.trim().isEmpty
                ? null
                : _referenceController.text.trim(),
        'is_active': _isActive,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      if (_settingsId == null) {
        final result = await SupabaseService.client
            .from('payment_settings')
            .insert(data)
            .select('id')
            .single();

        _settingsId = result['id'].toString();
      } else {
        await SupabaseService.client
            .from('payment_settings')
            .update(data)
            .eq('id', _settingsId!);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Banking details saved successfully.'),
          backgroundColor: Colors.green,
        ),
      );

      await _loadSettings();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to save banking details: $error'),
            backgroundColor: AppColors.primaryRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    String? hint,
    TextInputType keyboardType = TextInputType.text,
    bool requiredField = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(
            icon,
            color: AppColors.primaryBlue,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(
              color: AppColors.primaryBlue,
              width: 2,
            ),
          ),
        ),
        validator: requiredField
            ? (value) {
                if (value == null || value.trim().isEmpty) {
                  return '$label is required';
                }
                return null;
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BANKING DETAILS'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 45,
                          color: AppColors.primaryRed,
                        ),
                        const SizedBox(height: 12),
                        const Text('Unable to load banking details.'),
                        const SizedBox(height: 10),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 15),
                        ElevatedButton(
                          onPressed: _loadSettings,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              : SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PHUTHI Bank Account',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _settingsId == null
                                ? 'Add the bank account customers will use to pay for their bookings.'
                                : 'Update the bank account details displayed to customers.',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 22),

                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withValues(
                                alpha: 0.07,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.account_balance,
                                  size: 32,
                                  color: AppColors.primaryBlue,
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Text(
                                    _settingsId == null
                                        ? 'No bank account configured yet.'
                                        : 'One PHUTHI bank account is configured.',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 25),

                          _buildTextField(
                            label: 'Bank name',
                            controller: _bankNameController,
                            icon: Icons.account_balance_outlined,
                            hint: 'Enter bank name',
                            requiredField: true,
                          ),

                          _buildTextField(
                            label: 'Account holder',
                            controller: _accountHolderController,
                            icon: Icons.person_outline,
                            hint: 'Enter account holder name',
                            requiredField: true,
                          ),

                          _buildTextField(
                            label: 'Account number',
                            controller: _accountNumberController,
                            icon: Icons.numbers,
                            hint: 'Enter account number',
                            keyboardType: TextInputType.number,
                            requiredField: true,
                          ),

                          Padding(
                            padding: const EdgeInsets.only(bottom: 17),
                            child: DropdownButtonFormField<String>(
                              initialValue: _accountType,
                              decoration: InputDecoration(
                                labelText: 'Account type',
                                prefixIcon: const Icon(
                                  Icons.credit_card,
                                  color: AppColors.primaryBlue,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                              ),
                              items: _accountTypes.map((type) {
                                return DropdownMenuItem(
                                  value: type,
                                  child: Text(type),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  _accountType = value;
                                });
                              },
                            ),
                          ),

                          _buildTextField(
                            label: 'Branch code',
                            controller: _branchCodeController,
                            icon: Icons.location_on_outlined,
                            hint: 'Enter branch code',
                            keyboardType: TextInputType.number,
                          ),

                          _buildTextField(
                            label: 'Payment reference',
                            controller: _referenceController,
                            icon: Icons.receipt_long_outlined,
                            hint: 'Example: Customer name or booking number',
                          ),

                          const Divider(height: 30),

                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Account active',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              _isActive
                                  ? 'Customers can view these bank details.'
                                  : 'Customers cannot view these bank details.',
                            ),
                            activeThumbColor: AppColors.primaryBlue,
                            value: _isActive,
                            onChanged: (value) {
                              setState(() {
                                _isActive = value;
                              });
                            },
                          ),

                          const SizedBox(height: 25),

                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed:
                                  _isSaving ? null : _saveSettings,
                              icon: _isSaving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined),
                              label: Text(
                                _isSaving
                                    ? 'Saving...'
                                    : _settingsId == null
                                        ? 'Save Banking Details'
                                        : 'Update Banking Details',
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
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }
}
