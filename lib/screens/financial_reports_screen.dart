
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class FinancialReportsScreen extends StatefulWidget {
  const FinancialReportsScreen({super.key});

  @override
  State<FinancialReportsScreen> createState() =>
      _FinancialReportsScreenState();
}

class _FinancialReportsScreenState
    extends State<FinancialReportsScreen> {

  bool _isYearly = false;
  bool _isLoading = false;
  bool _isExporting = false;

  late int _selectedYear;
  late int _selectedMonth;

  List<Map<String, dynamic>> _payments = [];

  String? _errorMessage;

  final List<String> _months = [
    'January', 'February', 'March', 'April',
    'May', 'June', 'July', 'August',
    'September', 'October', 'November', 'December',
  ];

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    _selectedYear = now.year;
    _selectedMonth = now.month;

    _loadPayments();
  }

  // DATE RANGE

  DateTime get _startDate {
    if (_isYearly) {
      return DateTime.utc(_selectedYear, 1, 1);
    }

    return DateTime.utc(_selectedYear, _selectedMonth, 1);
  }

  DateTime get _endDate {
    if (_isYearly) {
      return DateTime.utc(_selectedYear + 1, 1, 1);
    }

    return DateTime.utc(_selectedYear, _selectedMonth + 1, 1);
  }

  String get _periodLabel {
    if (_isYearly) {
      return 'Year $_selectedYear';
    }

    return '${_months[_selectedMonth - 1]} $_selectedYear';
  }

  // LOAD PAYMENTS FROM SUPABASE

  Future<void> _loadPayments() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await Supabase.instance.client
          .from('payments')
          .select(
            'booking_id, customer_id, amount, payment_method, status, payment_date',
          )
          .gte('payment_date', _startDate.toIso8601String())
          .lt('payment_date', _endDate.toIso8601String())
          .order('payment_date', ascending: false);

      final records = List<Map<String, dynamic>>.from(response);

      if (!mounted) return;

      setState(() {
        _payments = records;
        _isLoading = false;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error.message;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Unable to load payment records: $error';
        _isLoading = false;
      });
    }
  }

  // PAYMENT CALCULATIONS

  double _amount(Map<String, dynamic> payment) {
    final value = payment['amount'];

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  double get _verifiedTotal {
    return _payments
        .where((payment) => payment['status'] == 'verified')
        .fold(0.0, (total, payment) => total + _amount(payment));
  }

  double get _pendingTotal {
    return _payments
        .where((payment) =>
            ['pending', 'submitted'].contains(payment['status']))
        .fold(0.0, (total, payment) => total + _amount(payment));
  }

  double get _rejectedTotal {
    return _payments
        .where((payment) => payment['status'] == 'rejected')
        .fold(0.0, (total, payment) => total + _amount(payment));
  }

  int get _verifiedCount {
    return _payments
        .where((payment) => payment['status'] == 'verified')
        .length;
  }

  int get _pendingCount {
    return _payments
        .where((payment) =>
            ['pending', 'submitted'].contains(payment['status']))
        .length;
  }

  int get _rejectedCount {
    return _payments
        .where((payment) => payment['status'] == 'rejected')
        .length;
  }

  // FORMATTING

  String _money(double amount) {
    return 'R ${amount.toStringAsFixed(2)}';
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Not recorded';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'Invalid date';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _shortId(dynamic value) {
    if (value == null) return '-';

    final id = value.toString();

    return id.length > 8 ? id.substring(0, 8) : id;
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
        return Colors.green;
      case 'pending':
      case 'submitted':
        return Colors.orange;
      case 'rejected':
        return AppColors.primaryRed;
      default:
        return AppColors.primaryBlue;
    }
  }

  // PDF GENERATION

  Future<void> _exportPdf() async {
    if (_payments.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('There are no payment records to export.'),
        ),
      );
      return;
    }

    setState(() {
      _isExporting = true;
    });

    try {
      final document = pw.Document();

      final pdfBlue = PdfColor.fromInt(0xFF174A8B);
      final pdfRed = PdfColor.fromInt(0xFFD71920);

      final paymentRows = _payments.map((payment) {
        return [
          _shortId(payment['booking_id']),
          _formatDate(payment['payment_date']),
          payment['payment_method']?.toString() ?? '-',
          payment['status']?.toString().toUpperCase() ?? '-',
          _money(_amount(payment)),
        ];
      }).toList();

      document.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),

          header: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(18),
                  color: pdfRed,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'PHUTHI',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 25,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        'TENT AND TOILET HIRE',
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 15),
                pw.Text(
                  'FINANCIAL REPORT',
                  style: pw.TextStyle(
                    color: pdfBlue,
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  _periodLabel,
                  style: const pw.TextStyle(fontSize: 12),
                ),
                pw.SizedBox(height: 15),
              ],
            );
          },

          build: (context) {
            return [
              pw.Text(
                'FINANCIAL SUMMARY',
                style: pw.TextStyle(
                  color: pdfBlue,
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 10),

              pw.TableHelper.fromTextArray(
                headers: ['Description', 'Amount'],
                data: [
                  ['Verified income', _money(_verifiedTotal)],
                  ['Pending payments', _money(_pendingTotal)],
                  ['Rejected payments', _money(_rejectedTotal)],
                ],
                headerDecoration: pw.BoxDecoration(
                  color: pdfBlue,
                ),
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                ),
                cellStyle: const pw.TextStyle(fontSize: 10),
                cellPadding: const pw.EdgeInsets.all(8),
                border: pw.TableBorder.all(
                  color: PdfColors.grey300,
                ),
              ),

              pw.SizedBox(height: 20),

              pw.Text(
                'PAYMENT RECORDS',
                style: pw.TextStyle(
                  color: pdfBlue,
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 10),

              pw.TableHelper.fromTextArray(
                headers: [
                  'Booking',
                  'Date',
                  'Method',
                  'Status',
                  'Amount',
                ],
                data: paymentRows,
                headerDecoration: pw.BoxDecoration(
                  color: pdfBlue,
                ),
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9,
                ),
                cellStyle: const pw.TextStyle(fontSize: 8),
                cellPadding: const pw.EdgeInsets.all(6),
                border: pw.TableBorder.all(
                  color: PdfColors.grey300,
                ),
              ),

              pw.SizedBox(height: 20),

              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                color: PdfColors.grey200,
                child: pw.Text(
                  'Verified payments represent received income. '
                  'Pending and rejected payments are displayed separately.',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),

              pw.SizedBox(height: 20),

              pw.Text(
                'Generated by PHUTHI Tent and Toilet Hire',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
            ];
          },
        ),
      );

      final bytes = await document.save();

      await Printing.layoutPdf(
        onLayout: (format) async => bytes,
        name: 'PHUTHI_Financial_Report_$_selectedYear',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF generation failed: $error'),
            backgroundColor: AppColors.primaryRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  // SUMMARY CARD

  Widget _summaryCard({
    required String title,
    required String amount,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    amount,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // PAYMENT HISTORY CARD

  Widget _paymentCard(Map<String, dynamic> payment) {
    final status = payment['status']?.toString() ?? 'unknown';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              AppColors.primaryBlue.withValues(alpha: 0.1),
          child: const Icon(
            Icons.receipt_long_outlined,
            color: AppColors.primaryBlue,
          ),
        ),
        title: Text(
          'Booking #${_shortId(payment['booking_id'])}',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_formatDate(payment['payment_date'])),
              Text(
                payment['payment_method']?.toString() ??
                    'Payment method not specified',
              ),
              const SizedBox(height: 5),
              Text(
                status.toUpperCase(),
                style: TextStyle(
                  color: _statusColor(status),
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        trailing: Text(
          _money(_amount(payment)),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.primaryBlue,
          ),
        ),
      ),
    );
  }

  // MAIN SCREEN

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial Reports'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh records',
            onPressed: _isLoading ? null : _loadPayments,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadPayments,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // RED HEADER

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.primaryRed,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.bar_chart_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'PHUTHI Financial Overview',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Monitor payments and generate business reports.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                const Text(
                  'Report Period',
                  style: AppTextStyles.subheading,
                ),

                const SizedBox(height: 12),

                // MONTHLY / YEARLY SELECTOR

                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('Monthly'),
                      icon: Icon(Icons.calendar_month),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      label: Text('Yearly'),
                      icon: Icon(Icons.calendar_today),
                    ),
                  ],
                  selected: {_isYearly},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _isYearly = selection.first;
                    });
                    _loadPayments();
                  },
                ),

                const SizedBox(height: 15),

                // MONTH AND YEAR SELECTORS

                Row(
                  children: [
                    if (!_isYearly) ...[
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<int>(
                          initialValue: _selectedMonth,
                          decoration: const InputDecoration(
                            labelText: 'Month',
                            border: OutlineInputBorder(),
                          ),
                          items: List.generate(
                            12,
                            (index) => DropdownMenuItem<int>(
                              value: index + 1,
                              child: Text(_months[index]),
                            ),
                          ),
                          onChanged: (value) {
                            if (value == null) return;

                            setState(() {
                              _selectedMonth = value;
                            });

                            _loadPayments();
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],

                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _selectedYear,
                        decoration: const InputDecoration(
                          labelText: 'Year',
                          border: OutlineInputBorder(),
                        ),
                        items: List.generate(
                          7,
                          (index) {
                            final year = currentYear - index;

                            return DropdownMenuItem<int>(
                              value: year,
                              child: Text(year.toString()),
                            );
                          },
                        ),
                        onChanged: (value) {
                          if (value == null) return;

                          setState(() {
                            _selectedYear = value;
                          });

                          _loadPayments();
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 15),

                Text(
                  'Showing records for $_periodLabel',
                  style: AppTextStyles.caption,
                ),

                const SizedBox(height: 20),

                // LOADING

                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(35),
                      child: CircularProgressIndicator(
                        color: AppColors.primaryRed,
                      ),
                    ),
                  )

                // ERROR

                else if (_errorMessage != null)
                  Card(
                    color: Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: AppColors.primaryRed,
                            size: 35,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton(
                            onPressed: _loadPayments,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  )

                // FINANCIAL DATA

                else ...[
                  const Text(
                    'Financial Summary',
                    style: AppTextStyles.subheading,
                  ),

                  const SizedBox(height: 12),

                  _summaryCard(
                    title: 'Verified Income',
                    amount: _money(_verifiedTotal),
                    subtitle: '$_verifiedCount verified payments',
                    icon: Icons.account_balance_wallet_outlined,
                    color: Colors.green,
                  ),

                  _summaryCard(
                    title: 'Pending Payments',
                    amount: _money(_pendingTotal),
                    subtitle: '$_pendingCount pending payments',
                    icon: Icons.hourglass_empty,
                    color: Colors.orange,
                  ),

                  _summaryCard(
                    title: 'Rejected Payments',
                    amount: _money(_rejectedTotal),
                    subtitle: '$_rejectedCount rejected payments',
                    icon: Icons.cancel_outlined,
                    color: AppColors.primaryRed,
                  ),

                  const SizedBox(height: 20),

                  // PDF BUTTON

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isExporting ? null : _exportPdf,
                      icon: _isExporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.picture_as_pdf),
                      label: Text(
                        _isExporting
                            ? 'Preparing PDF...'
                            : 'Download / Print PDF Report',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryRed,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // PAYMENT HISTORY

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Payment History',
                        style: AppTextStyles.subheading,
                      ),
                      Text(
                        '${_payments.length} records',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  if (_payments.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(25),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.receipt_long_outlined,
                                size: 45,
                                color: AppColors.primaryBlue,
                              ),
                              SizedBox(height: 10),
                              Text(
                                'No payment records for this period.',
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    ..._payments.map(_paymentCard),
                ],

                const SizedBox(height: 25),

                const Divider(),

                const Center(
                  child: Text(
                    'PHUTHI TENT AND TOILET HIRE',
                    style: TextStyle(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                const Center(
                  child: Text(
                    'Those who trust in the lord like fowls',
                    style: AppTextStyles.caption,
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
