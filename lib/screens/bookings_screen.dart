
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  bool _isLoading = true;
  bool _isUpdating = false;
  String? _errorMessage;

  String _section = 'bookings';
  String _bookingFilter = 'all';
  String _enquiryFilter = 'all';

  List<Map<String, dynamic>> _bookings = [];
  Map<String, List<Map<String, dynamic>>> _paymentsByBooking = {};
  List<Map<String, dynamic>> _enquiries = [];
  Map<String, Map<String, dynamic>> _customers = {};

  // =====================================================
  // TERMINAL TRACING
  // =====================================================

  void _trace(String area, String message) {
    debugPrint(
      '[PHUTHI][$area] '
      '${DateTime.now().toIso8601String()} | $message',
    );
  }

  @override
  void initState() {
    super.initState();
    _trace('SCREEN', 'BookingsScreen initialized.');
    _loadData();
  }

  // =====================================================
  // LOAD BOOKINGS, PAYMENTS, ENQUIRIES AND CUSTOMERS
  // =====================================================

  Future<void> _loadData() async {
    _trace('LOAD', 'Starting data loading.');

    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      _trace('LOAD', 'Fetching bookings.');

      final bookingResponse = await _supabase
          .from('bookings')
          .select('''
            id,
            customer_id,
            booking_date,
            event_date,
            return_at,
            event_address,
            notes,
            status,
            total_amount,
            planned_dispatch_at,
            dispatched_at,
            stock_returned_at,
            booking_items(
              quantity,
              unit_price,
              items(name, category)
            )
          ''')
          .order('booking_date', ascending: false);

      _trace(
        'LOAD',
        'Bookings fetched: ${bookingResponse.length}',
      );

      _trace('LOAD', 'Fetching enquiries.');

      final enquiryResponse = await _supabase
          .from('booking_enquiries')
          .select('''
            id,
            customer_id,
            event_date,
            return_at,
            event_address,
            notes,
            status,
            admin_response,
            responded_at,
            created_at,
            booking_enquiry_items(
              item_name,
              quantity
            )
          ''')
          .order('created_at', ascending: false);

      _trace(
        'LOAD',
        'Enquiries fetched: ${enquiryResponse.length}',
      );

      final bookings =
          List<Map<String, dynamic>>.from(bookingResponse);

      final bookingIds = bookings
          .map((booking) => booking['id'].toString())
          .toList();

      final Map<String, List<Map<String, dynamic>>> paymentsByBooking =
          {};

      if (bookingIds.isNotEmpty) {
        _trace(
          'LOAD',
          'Fetching payments for ${bookingIds.length} bookings.',
        );

        final paymentResponse = await _supabase
            .from('payments')
            .select('''
              id,
              booking_id,
              customer_id,
              amount,
              payment_method,
              proof_path,
              status,
              payment_date,
              created_at,
              reviewed_by,
              reviewed_at,
              rejection_reason
            ''')
            .inFilter('booking_id', bookingIds)
            .order('created_at', ascending: false);

        _trace(
          'LOAD',
          'Payments fetched: ${paymentResponse.length}',
        );

        for (final payment in paymentResponse) {
          final data = Map<String, dynamic>.from(payment);
          final bookingId = data['booking_id'].toString();

          paymentsByBooking.putIfAbsent(bookingId, () => []);
          paymentsByBooking[bookingId]!.add(data);
        }
      } else {
        _trace('LOAD', 'No bookings found. Skipping payment query.');
      }

      final enquiries =
          List<Map<String, dynamic>>.from(enquiryResponse);

      final customerIds = <String>{
        ...bookings.map((b) => b['customer_id'].toString()),
        ...enquiries.map((e) => e['customer_id'].toString()),
      };

      final Map<String, Map<String, dynamic>> customerMap = {};

      if (customerIds.isNotEmpty) {
        _trace(
          'LOAD',
          'Fetching ${customerIds.length} customer profiles.',
        );

        final customerResponse = await _supabase
            .from('profiles')
            .select('id, full_name, email, phone_number')
            .inFilter('id', customerIds.toList());

        _trace(
          'LOAD',
          'Customer profiles fetched: ${customerResponse.length}',
        );

        for (final customer in customerResponse) {
          final data = Map<String, dynamic>.from(customer);
          customerMap[data['id'].toString()] = data;
        }
      }

      if (!mounted) {
        _trace('LOAD', 'Widget disposed before data could be displayed.');
        return;
      }

      setState(() {
        _bookings = bookings;
        _enquiries = enquiries;
        _customers = customerMap;
        _paymentsByBooking = paymentsByBooking;
        _isLoading = false;
      });

      _trace(
        'LOAD',
        'SUCCESS. Bookings: ${_bookings.length}, '
        'Enquiries: ${_enquiries.length}, '
        'Payment groups: ${_paymentsByBooking.length}, '
        'Customers: ${_customers.length}',
      );
    } catch (error, stackTrace) {
      _trace('LOAD', 'FAILED.');
      debugPrint('[PHUTHI][LOAD] ERROR: $error');
      debugPrint('[PHUTHI][LOAD] STACK TRACE:\n$stackTrace');

      if (!mounted) return;

      setState(() {
        _errorMessage = 'Unable to load records: $error';
        _isLoading = false;
      });
    }
  }

  // =====================================================
  // CUSTOMER INFORMATION
  // =====================================================

  Map<String, dynamic>? _customerFor(Map<String, dynamic> record) {
    final id = record['customer_id']?.toString();
    if (id == null) return null;
    return _customers[id];
  }

  String _customerName(Map<String, dynamic>? customer) {
    final name = customer?['full_name']?.toString().trim() ?? '';
    return name.isEmpty ? 'Customer name unavailable' : name;
  }

  String _customerPhone(Map<String, dynamic>? customer) {
    final phone = customer?['phone_number']?.toString().trim() ?? '';
    return phone.isEmpty ? 'Phone number not provided' : phone;
  }

  String _customerEmail(Map<String, dynamic>? customer) {
    final email = customer?['email']?.toString().trim() ?? '';
    return email.isEmpty ? 'Email not provided' : email;
  }

  // =====================================================
  // FORMATTING
  // =====================================================

  String _money(dynamic value) {
    final amount = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '') ?? 0;

    return 'R ${amount.toStringAsFixed(2)}';
  }

  String _date(dynamic value) {
    if (value == null) return 'Not specified';

    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return 'Not available';

    final d = parsed.toLocal();

    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year}';
  }

  String _dateTime(dynamic value) {
    if (value == null) return 'Not specified';

    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return 'Not available';

    final d = parsed.toLocal();

    return '${_date(value)} at '
        '${d.hour.toString().padLeft(2, '0')}:'
        '${d.minute.toString().padLeft(2, '0')}';
  }

  String _reference(dynamic id) {
    final value = id?.toString() ?? '';
    final short = value.length > 8 ? value.substring(0, 8) : value;
    return 'PHU-${short.toUpperCase()}';
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'responded':
      case 'verified':
        return Colors.green;
      case 'pending':
      case 'open':
      case 'submitted':
        return Colors.orange;
      case 'rejected':
      case 'expired':
        return AppColors.primaryRed;
      case 'dispatched':
        return Colors.teal;
      case 'completed':
        return Colors.blue;
      case 'cancelled':
        return Colors.grey;
      default:
        return AppColors.primaryBlue;
    }
  }

  // =====================================================
  // BOOKING ITEMS
  // =====================================================

  List<Map<String, dynamic>> _bookingItems(
    Map<String, dynamic> booking,
  ) {
    final value = booking['booking_items'];
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String _bookingItemName(Map<String, dynamic> item) {
    final equipment = item['items'];

    if (equipment is Map) {
      return equipment['name']?.toString() ?? 'Unknown equipment';
    }

    if (equipment is List &&
        equipment.isNotEmpty &&
        equipment.first is Map) {
      return equipment.first['name']?.toString() ??
          'Unknown equipment';
    }

    return 'Unknown equipment';
  }

  List<Map<String, dynamic>> _enquiryItems(
    Map<String, dynamic> enquiry,
  ) {
    final value = enquiry['booking_enquiry_items'];
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  // =====================================================
  // PAYMENT HELPERS
  // =====================================================

  List<Map<String, dynamic>> _paymentsForBooking(
    Map<String, dynamic> booking,
  ) {
    return _paymentsByBooking[booking['id'].toString()] ?? [];
  }

  bool _hasVerifiedPayment(Map<String, dynamic> booking) {
    return _paymentsForBooking(booking).any(
      (payment) =>
          payment['status']?.toString().toLowerCase() == 'verified',
    );
  }

  String _paymentStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
        return 'VERIFIED';
      case 'rejected':
        return 'REJECTED';
      case 'submitted':
        return 'AWAITING REVIEW';
      case 'pending':
        return 'PENDING';
      default:
        return status.toUpperCase();
    }
  }

  // =====================================================
  // VIEW PAYMENT PROOF
  // =====================================================

  Future<void> _showPaymentProof(
    Map<String, dynamic> payment,
  ) async {
    _trace('PROOF', 'View proof button tapped.');
    _trace('PROOF', 'Payment ID: ${payment['id']}');

    final proofPath = payment['proof_path']?.toString().trim() ?? '';

    _trace('PROOF', 'Proof path: $proofPath');

    if (proofPath.isEmpty) {
      _trace('PROOF', 'STOPPED: Proof path is empty.');
      _message(
        'No payment proof was uploaded for this payment.',
        isError: true,
      );
      return;
    }

    try {
      _trace('PROOF', 'Creating signed URL.');

      final signedUrl = await _supabase.storage
          .from('payment-proofs')
          .createSignedUrl(proofPath, 300);

      _trace('PROOF', 'Signed URL created successfully.');

      if (!mounted) return;

      final lowerPath = proofPath.toLowerCase();
      final isPdf = lowerPath.endsWith('.pdf');

      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Payment proof'),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: isPdf
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.picture_as_pdf,
                          size: 55,
                          color: AppColors.primaryRed,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'This proof is a PDF document.',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Copy the temporary secure link below and '
                          'open it in your browser to view the PDF.',
                        ),
                        const SizedBox(height: 12),
                        SelectableText(
                          signedUrl,
                          style: const TextStyle(
                            color: AppColors.primaryBlue,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    )
                  : Image.network(
                      signedUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;

                        return const SizedBox(
                          height: 200,
                          child: Center(
                            child: CircularProgressIndicator(),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        _trace('PROOF', 'Image display failed: $error');

                        return const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Unable to display this image. '
                            'Please check the uploaded file.',
                          ),
                        );
                      },
                    ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error, stackTrace) {
      _trace('PROOF', 'FAILED.');
      debugPrint('[PHUTHI][PROOF] ERROR: $error');
      debugPrint('[PHUTHI][PROOF] STACK TRACE:\n$stackTrace');

      if (!mounted) return;
      _message('Unable to open payment proof: $error', isError: true);
    }
  }

  // =====================================================
  // REVIEW PAYMENT
  // =====================================================

  Future<void> _reviewPayment(
    Map<String, dynamic> payment, {
    required bool verify,
    VoidCallback? onUpdated,
  }) async {
    const area = 'PAYMENT';

    _trace(area, 'BUTTON HANDLER ENTERED');
    _trace(area, 'Payment ID: ${payment['id']}');
    _trace(area, 'Booking ID: ${payment['booking_id']}');
    _trace(area, 'Current payment status: ${payment['status']}');
    _trace(area, 'Verify requested: $verify');

    if (_isUpdating) {
      _trace(area, 'STOPPED: Another update is already running.');
      return;
    }

    String? rejectionReason;

    if (!verify) {
      _trace(area, 'Opening rejection reason dialog.');

      final controller = TextEditingController();

      rejectionReason = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Reject payment proof'),
          content: TextField(
            controller: controller,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Reason for rejection',
              hintText: 'Explain why this proof cannot be accepted.',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final reason = controller.text.trim();
                if (reason.length < 5) return;
                Navigator.pop(dialogContext, reason);
              },
              child: const Text('Reject proof'),
            ),
          ],
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 300));
      controller.dispose();

      _trace(area, 'Rejection dialog result: $rejectionReason');

      if (rejectionReason == null || !mounted) {
        _trace(area, 'STOPPED: Rejection cancelled or widget disposed.');
        return;
      }
    } else {
      _trace(area, 'Opening verification confirmation dialog.');

      final confirmed = await _confirmAction(
        'Verify payment?',
        'Confirm that you have checked this proof and the payment '
            'is valid. This will allow the booking to be approved.',
      );

      _trace(area, 'Verification confirmation result: $confirmed');

      if (confirmed != true || !mounted) {
        _trace(
          area,
          'STOPPED: Verification cancelled or widget disposed.',
        );
        return;
      }
    }

    _trace(area, 'Starting review_booking_payment RPC.');

    final success = await _runUpdate(
      () async {
        _trace(area, 'Sending review_booking_payment RPC.');

        final result = await _supabase.rpc(
          'review_booking_payment',
          params: {
            'p_payment_id': payment['id'].toString(),
            'p_decision': verify ? 'verified' : 'rejected',
            'p_rejection_reason': verify ? null : rejectionReason,
          },
        );

        _trace(area, 'RPC completed. Result: $result');
      },
      verify
          ? 'Payment verified successfully.'
          : 'Payment proof rejected. The customer can submit corrected proof.',
    );

    _trace(area, 'Update result: $success');

    if (success) {
      _trace(area, 'Refreshing payment section.');
      onUpdated?.call();
    }

    _trace(area, 'PAYMENT HANDLER FINISHED');
  }

  // =====================================================
  // PAYMENT SECTION
  // =====================================================

  Widget _paymentSection(
    Map<String, dynamic> booking, {
    VoidCallback? onUpdated,
  }) {
    final payments = _paymentsForBooking(booking);
    final verified = _hasVerifiedPayment(booking);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 22),
        const Divider(),
        Row(
          children: [
            const Icon(
              Icons.receipt_long_outlined,
              color: AppColors.primaryBlue,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Payment and proof of payment',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBlue,
                ),
              ),
            ),
            if (verified)
              const Icon(Icons.verified, color: Colors.green),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: verified
                ? Colors.green.withValues(alpha: 0.08)
                : Colors.orange.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                verified ? Icons.check_circle : Icons.pending_actions,
                color: verified ? Colors.green : Colors.orange,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  verified
                      ? 'Payment verified. Normal booking approval is available.'
                      : 'Payment has not been verified. Review the proof before approving.',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (payments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No payment records have been submitted for this booking.',
              style: TextStyle(color: Colors.grey),
            ),
          )
        else
          ...payments.map((payment) {
            final paymentStatus =
                payment['status']?.toString() ?? 'pending';
            final proofPath =
                payment['proof_path']?.toString().trim() ?? '';
            final hasProof = proofPath.isNotEmpty;
            final isSubmitted =
                paymentStatus.toLowerCase() == 'submitted';
            final isRejected =
                paymentStatus.toLowerCase() == 'rejected';

            return Card(
              elevation: 0,
              color: AppColors.background,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.payment,
                          color: AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _money(payment['amount']),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        _statusPill(paymentStatus),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _detail(
                      'Payment method',
                      payment['payment_method']?.toString() ??
                          'Not specified',
                    ),
                    _detail(
                      'Submitted',
                      _dateTime(payment['created_at']),
                    ),
                    _detail(
                      'Payment date',
                      _dateTime(payment['payment_date']),
                    ),
                    if (payment['reviewed_at'] != null)
                      _detail(
                        'Reviewed',
                        _dateTime(payment['reviewed_at']),
                      ),
                    if (isRejected &&
                        payment['rejection_reason'] != null)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primaryRed.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Rejection reason: ${payment['rejection_reason']}',
                          style: const TextStyle(
                            color: AppColors.primaryRed,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    if (hasProof)
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isUpdating
                              ? null
                              : () {
                                  _trace(
                                    'UI',
                                    'VIEW PROOF tapped. Payment: ${payment['id']}',
                                  );
                                  _showPaymentProof(payment);
                                },
                          icon: const Icon(Icons.visibility_outlined),
                          label: const Text('View proof of payment'),
                        ),
                      )
                    else
                      const Text(
                        'No proof file attached to this payment.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    if (isSubmitted && hasProof) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isUpdating
                                  ? null
                                  : () {
                                      _trace(
                                        'UI',
                                        'REJECT PROOF tapped. '
                                        'Payment: ${payment['id']}',
                                      );

                                      _reviewPayment(
                                        payment,
                                        verify: false,
                                        onUpdated: onUpdated,
                                      );
                                    },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primaryRed,
                              ),
                              child: const Text('Reject proof'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isUpdating
                                  ? null
                                  : () {
                                      _trace(
                                        'UI',
                                        'VERIFY PAYMENT tapped. '
                                        'Payment: ${payment['id']}',
                                      );

                                      _reviewPayment(
                                        payment,
                                        verify: true,
                                        onUpdated: onUpdated,
                                      );
                                    },
                              icon: const Icon(Icons.verified),
                              label: const Text('Verify payment'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 8),
        Text(
          verified
              ? 'Verified payment found for this booking.'
              : 'A verified payment is required for normal approval.',
          style: TextStyle(
            color: verified ? Colors.green : Colors.orange.shade800,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // =====================================================
  // FILTERS
  // =====================================================

  List<Map<String, dynamic>> get _filteredBookings {
    if (_bookingFilter == 'all') return _bookings;

    return _bookings.where((booking) {
      return booking['status']?.toString().toLowerCase() ==
          _bookingFilter;
    }).toList();
  }

  List<Map<String, dynamic>> get _filteredEnquiries {
    if (_enquiryFilter == 'all') return _enquiries;

    return _enquiries.where((enquiry) {
      return enquiry['status']?.toString().toLowerCase() ==
          _enquiryFilter;
    }).toList();
  }

  // =====================================================
  // PLANNED DISPATCH DATE AND TIME
  // =====================================================

  Future<DateTime?> _chooseDispatchDateTime(
    Map<String, dynamic> booking,
  ) async {
    const area = 'DISPATCH_DATE';

    _trace(area, 'Date picker entered.');
    _trace(area, 'Booking ID: ${booking['id']}');
    _trace(area, 'Raw event date: ${booking['event_date']}');

    final eventDate = DateTime.tryParse(
      booking['event_date']?.toString() ?? '',
    )?.toLocal();

    if (eventDate == null) {
      _trace(area, 'ERROR: Event date is invalid.');
      _message('The booking event date is invalid.', isError: true);
      return null;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final lastAllowedDate = DateTime(
      eventDate.year,
      eventDate.month,
      eventDate.day,
    );

    _trace(area, 'Today: $today');
    _trace(area, 'Last allowed date: $lastAllowedDate');

    if (lastAllowedDate.isBefore(today)) {
      _trace(area, 'STOPPED: Event date is in the past.');
      _message(
        'Cannot approve this booking because its event date is in the past.',
        isError: true,
      );
      return null;
    }

    _trace(area, 'Opening date picker.');

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: lastAllowedDate,
      helpText: 'Select planned dispatch date',
    );

    _trace(area, 'Selected date: $selectedDate');

    if (selectedDate == null || !mounted) {
      _trace(area, 'STOPPED: Date selection cancelled.');
      return null;
    }

    _trace(area, 'Opening time picker.');

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
      helpText: 'Select planned dispatch time',
    );

    _trace(area, 'Selected time: $selectedTime');

    if (selectedTime == null || !mounted) {
      _trace(area, 'STOPPED: Time selection cancelled.');
      return null;
    }

    final result = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    _trace(area, 'Combined dispatch date/time: $result');

    if (result.isBefore(now)) {
      _trace(area, 'STOPPED: Selected dispatch time is in the past.');
      _message(
        'Dispatch date and time cannot be in the past.',
        isError: true,
      );
      return null;
    }

    if (result.isAfter(eventDate)) {
      _trace(area, 'STOPPED: Dispatch is after event date.');
      _message(
        'Planned dispatch must be on or before the event date.',
        isError: true,
      );
      return null;
    }

    _trace(area, 'Dispatch date/time accepted.');
    return result;
  }

  // =====================================================
  // APPROVE BOOKING AFTER VERIFIED PAYMENT
  // =====================================================

  Future<void> _approveBooking(
    Map<String, dynamic> booking,
  ) async {
    const area = 'APPROVE';

    _trace(area, 'BUTTON HANDLER ENTERED');
    _trace(area, 'Booking ID: ${booking['id']}');
    _trace(area, 'Booking status: ${booking['status']}');

    if (_isUpdating) {
      _trace(area, 'STOPPED: Another update is already running.');
      return;
    }

    final hasVerifiedPayment = _hasVerifiedPayment(booking);

    _trace(area, 'Has verified payment: $hasVerifiedPayment');

    if (!hasVerifiedPayment) {
      _trace(area, 'STOPPED: No verified payment found.');

      _message(
        'You must verify a payment before approving this booking. '
        'Use the alternative-payment option only for an agreed arrangement.',
        isError: true,
      );
      return;
    }

    _trace(area, 'Opening dispatch date picker.');

    final dispatchAt = await _chooseDispatchDateTime(booking);

    _trace(area, 'Dispatch date picker returned: $dispatchAt');

    if (dispatchAt == null || !mounted) {
      _trace(area, 'STOPPED: Dispatch date/time not selected.');
      return;
    }

    _trace(area, 'Opening approval confirmation dialog.');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Approve booking?'),
        content: Text(
          'A verified payment has been found.\n\n'
          'Planned dispatch: ${_dateTime(dispatchAt.toIso8601String())}\n\n'
          'Approval reserves the equipment for this booking. '
          'Physical stock will only be deducted when you confirm dispatch.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    _trace(area, 'Approval confirmation result: $confirmed');

    if (confirmed != true || !mounted) {
      _trace(area, 'STOPPED: Approval cancelled.');
      return;
    }

    _trace(area, 'Calling approve_booking RPC.');

    await _runUpdate(
      () async {
        _trace(area, 'Sending approve_booking RPC.');

        final result = await _supabase.rpc(
          'approve_booking',
          params: {
            'p_booking_id': booking['id'].toString(),
            'p_planned_dispatch_at':
                dispatchAt.toUtc().toIso8601String(),
          },
        );

        _trace(area, 'approve_booking RPC completed: $result');
      },
      'Booking approved. Equipment is reserved until dispatch.',
    );

    _trace(area, 'APPROVAL HANDLER FINISHED');
  }

  // =====================================================
  // ALTERNATIVE PAYMENT APPROVAL
  // =====================================================

  Future<void> _approveWithoutProof(
    Map<String, dynamic> booking,
  ) async {
    const area = 'ALTERNATIVE_APPROVAL';

    _trace(area, 'BUTTON HANDLER ENTERED');
    _trace(area, 'Booking ID: ${booking['id']}');
    _trace(area, 'Booking status: ${booking['status']}');

    if (_isUpdating) {
      _trace(area, 'STOPPED: Another update is already running.');
      return;
    }

    if (_hasVerifiedPayment(booking)) {
      _trace(area, 'STOPPED: A verified payment already exists.');

      _message(
        'A verified payment already exists. Use normal approval.',
        isError: true,
      );
      return;
    }

    _trace(area, 'Opening alternative payment reason dialog.');

    final reasonController = TextEditingController();

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Approve with alternative payment'),
        content: SizedBox(
          width: 450,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Use this option only when you have agreed with the '
                'customer on an alternative payment arrangement, '
                'such as cash payment.',
              ),
              const SizedBox(height: 15),
              TextField(
                controller: reasonController,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Reason for payment override',
                  hintText:
                      'Example: Customer agreed to pay cash on delivery.',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final value = reasonController.text.trim();

              if (value.length < 5) return;

              Navigator.pop(dialogContext, value);
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 300));
    reasonController.dispose();

    _trace(area, 'Reason dialog result: $reason');

    if (reason == null || !mounted) {
      _trace(area, 'STOPPED: Reason cancelled or widget disposed.');
      return;
    }

    _trace(area, 'Opening dispatch date picker.');

    final dispatchAt = await _chooseDispatchDateTime(booking);

    _trace(area, 'Dispatch date picker returned: $dispatchAt');

    if (dispatchAt == null || !mounted) {
      _trace(area, 'STOPPED: Dispatch date/time not selected.');
      return;
    }

    _trace(area, 'Opening override confirmation dialog.');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm payment override'),
        content: Text(
          'You are approving this booking without verified proof of payment.\n\n'
          'Reason: $reason\n\n'
          'This action will be recorded in the payment override audit table.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm override'),
          ),
        ],
      ),
    );

    _trace(area, 'Override confirmation result: $confirmed');

    if (confirmed != true || !mounted) {
      _trace(area, 'STOPPED: Override cancelled.');
      return;
    }

    _trace(area, 'Calling approve_booking_with_cash_override RPC.');

    await _runUpdate(
      () async {
        _trace(area, 'Sending alternative approval RPC.');

        final result = await _supabase.rpc(
          'approve_booking_with_cash_override',
          params: {
            'p_booking_id': booking['id'].toString(),
            'p_planned_dispatch_at':
                dispatchAt.toUtc().toIso8601String(),
            'p_reason': reason,
          },
        );

        _trace(area, 'Alternative approval RPC completed: $result');
      },
      'Booking approved using the alternative-payment override. '
      'The reason has been recorded.',
    );

    _trace(area, 'ALTERNATIVE APPROVAL HANDLER FINISHED');
  }

  // =====================================================
  // REJECT BOOKING
  // =====================================================

  Future<void> _rejectBooking(
    Map<String, dynamic> booking,
  ) async {
    const area = 'REJECT_BOOKING';

    _trace(area, 'Reject booking handler entered.');
    _trace(area, 'Booking ID: ${booking['id']}');

    final confirmed = await _confirmAction(
      'Reject booking?',
      'Are you sure you want to reject this booking request?',
    );

    _trace(area, 'Rejection confirmation result: $confirmed');

    if (confirmed != true || !mounted) {
      _trace(area, 'Rejection cancelled.');
      return;
    }

    await _runUpdate(
      () async {
        _trace(area, 'Updating booking status to rejected.');

        final result = await _supabase
            .from('bookings')
            .update({'status': 'rejected'})
            .eq('id', booking['id'])
            .eq('status', 'pending')
            .select();

        _trace(area, 'Booking update result: $result');

        if (result.isEmpty) {
          throw Exception(
            'No booking was updated. Check booking status and permissions.',
          );
        }
      },
      'Booking rejected.',
    );
  }

  // =====================================================
  // DISPATCH AND RETURN
  // =====================================================

  Future<void> _confirmDispatch(
    Map<String, dynamic> booking,
  ) async {
    const area = 'DISPATCH';

    _trace(area, 'Dispatch button handler entered.');
    _trace(area, 'Booking ID: ${booking['id']}');

    final confirmed = await _confirmAction(
      'Confirm equipment dispatch?',
      'Only confirm when the equipment has physically left PHUTHI. '
          'Stock will be deducted at this point.',
    );

    _trace(area, 'Dispatch confirmation result: $confirmed');

    if (confirmed != true || !mounted) return;

    await _runUpdate(
      () async {
        _trace(area, 'Calling confirm_booking_dispatch RPC.');

        final result = await _supabase.rpc(
          'confirm_booking_dispatch',
          params: {'p_booking_id': booking['id'].toString()},
        );

        _trace(area, 'Dispatch RPC completed: $result');
      },
      'Dispatch confirmed. Inventory stock has been deducted.',
    );
  }

  Future<void> _confirmReturn(
    Map<String, dynamic> booking,
  ) async {
    const area = 'RETURN';

    _trace(area, 'Return button handler entered.');
    _trace(area, 'Booking ID: ${booking['id']}');

    final confirmed = await _confirmAction(
      'Confirm equipment return?',
      'Only confirm after the equipment has physically returned. '
          'Stock will be restored.',
    );

    _trace(area, 'Return confirmation result: $confirmed');

    if (confirmed != true || !mounted) return;

    await _runUpdate(
      () async {
        _trace(area, 'Calling confirm_booking_return RPC.');

        final result = await _supabase.rpc(
          'confirm_booking_return',
          params: {'p_booking_id': booking['id'].toString()},
        );

        _trace(area, 'Return RPC completed: $result');
      },
      'Return confirmed. Inventory stock has been restored.',
    );
  }

  Future<bool?> _confirmAction(String title, String message) {
    _trace('DIALOG', 'Opening confirmation: $title');

    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              _trace('DIALOG', 'Cancelled: $title');
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _trace('DIALOG', 'Confirmed: $title');
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // RESPOND TO ENQUIRY
  // =====================================================

  Future<void> _respondToEnquiry(
    Map<String, dynamic> enquiry,
  ) async {
    const area = 'ENQUIRY';

    _trace(area, 'Respond to enquiry handler entered.');
    _trace(area, 'Enquiry ID: ${enquiry['id']}');

    final controller = TextEditingController();

    final response = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Respond to customer enquiry'),
        content: SizedBox(
          width: 450,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Write a clear response. You can explain availability, '
                'suggest alternatives, discuss quantities or provide '
                'the next steps for making a booking.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                maxLines: 6,
                minLines: 4,
                maxLength: 1500,
                decoration: InputDecoration(
                  hintText: 'Type your response to the customer...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final text = controller.text.trim();

              if (text.isEmpty) return;

              Navigator.pop(dialogContext, text);
            },
            icon: const Icon(Icons.send),
            label: const Text('Send response'),
          ),
        ],
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();

    _trace(area, 'Response dialog completed.');

    if (response == null || !mounted) {
      _trace(area, 'Response cancelled.');
      return;
    }

    await _runUpdate(
      () async {
        _trace(area, 'Calling respond_to_booking_enquiry RPC.');

        final result = await _supabase.rpc(
          'respond_to_booking_enquiry',
          params: {
            'p_enquiry_id': enquiry['id'].toString(),
            'p_response': response,
          },
        );

        _trace(area, 'Enquiry RPC completed: $result');
      },
      'Your response has been sent to the customer.',
    );
  }

  // =====================================================
  // SHARED UPDATE HANDLER
  // =====================================================

  Future<bool> _runUpdate(
    Future<void> Function() action,
    String successMessage,
  ) async {
    const area = 'UPDATE';

    _trace(area, 'Update handler entered.');

    if (_isUpdating) {
      _trace(area, 'STOPPED: _isUpdating is already true.');
      return false;
    }

    _trace(area, 'Setting _isUpdating = true.');

    setState(() => _isUpdating = true);

    try {
      _trace(area, 'Executing requested action.');

      await action();

      _trace(area, 'Action completed without an exception.');

      if (!mounted) {
        _trace(area, 'Widget is no longer mounted.');
        return false;
      }

      _message(successMessage);

      _trace(area, 'Reloading records.');

      await _loadData();

      _trace(area, 'Data reload finished.');

      return mounted;
    } catch (error, stackTrace) {
      _trace(area, 'ACTION FAILED.');
      debugPrint('[PHUTHI][$area] ERROR: $error');
      debugPrint('[PHUTHI][$area] STACK TRACE:\n$stackTrace');

      if (!mounted) return false;

      _message('Action failed: $error', isError: true);
      return false;
    } finally {
      if (mounted) {
        _trace(area, 'Setting _isUpdating = false.');
        setState(() => _isUpdating = false);
      }

      _trace(area, 'Update handler finished.');
    }
  }

  void _message(String message, {bool isError = false}) {
    _trace(
      'MESSAGE',
      '${isError ? 'ERROR' : 'SUCCESS'}: $message',
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? AppColors.primaryRed : Colors.green,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // =====================================================
  // BOOKING DETAILS
  // =====================================================

  void _showBookingDetails(Map<String, dynamic> booking) {
    _trace(
      'BOOKING_DETAILS',
      'Opening booking ${booking['id']}',
    );

    final customer = _customerFor(booking);
    final items = _bookingItems(booking);
    final status = booking['status']?.toString() ?? 'unknown';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 45,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Booking ${_reference(booking['id'])}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  const SizedBox(height: 15),
                  _detail('Status', status.toUpperCase()),
                  _detail('Customer', _customerName(customer)),
                  _detail('Phone number', _customerPhone(customer)),
                  _detail('Email', _customerEmail(customer)),
                  _detail('Request date', _dateTime(booking['booking_date'])),
                  _detail('Event date', _dateTime(booking['event_date'])),
                  _detail('Return date', _dateTime(booking['return_at'])),
                  _detail(
                    'Planned dispatch',
                    _dateTime(booking['planned_dispatch_at']),
                  ),
                  _detail(
                    'Actual dispatch',
                    _dateTime(booking['dispatched_at']),
                  ),
                  _detail(
                    'Actual return',
                    _dateTime(booking['stock_returned_at']),
                  ),
                  _detail(
                    'Event address',
                    booking['event_address']?.toString() ?? 'Not specified',
                  ),
                  _detail('Total amount', _money(booking['total_amount'])),

                  _paymentSection(
                    booking,
                    onUpdated: () {
                      if (sheetContext.mounted) {
                        _trace(
                          'BOOKING_DETAILS',
                          'Refreshing payment details in open sheet.',
                        );
                        setSheetState(() {});
                      }
                    },
                  ),

                  const SizedBox(height: 15),
                  const Text(
                    'Requested equipment',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (items.isEmpty)
                    const Text('No equipment details available.')
                  else
                    ...items.map((item) {
                      final quantity = item['quantity'] ?? 0;
                      final unitPrice = item['unit_price'] ?? 0;
                      final q = quantity is num ? quantity : 0;
                      final p = unitPrice is num ? unitPrice : 0;

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.inventory_2_outlined,
                          color: AppColors.primaryBlue,
                        ),
                        title: Text(_bookingItemName(item)),
                        subtitle: Text('Quantity: $quantity'),
                        trailing: Text(
                          _money(q * p),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 10),
                  const Text(
                    'Customer notes',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    booking['notes']?.toString().trim().isNotEmpty == true
                        ? booking['notes'].toString()
                        : 'No additional notes.',
                  ),
                  const SizedBox(height: 20),

                  if (status == 'pending') ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isUpdating
                                ? null
                                : () {
                                    _trace(
                                      'UI',
                                      'REJECT BOOKING tapped: ${booking['id']}',
                                    );
                                    Navigator.pop(sheetContext);
                                    _rejectBooking(booking);
                                  },
                            child: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isUpdating ||
                                    !_hasVerifiedPayment(booking)
                                ? null
                                : () {
                                    _trace(
                                      'UI',
                                      'NORMAL APPROVE tapped: ${booking['id']}',
                                    );
                                    Navigator.pop(sheetContext);
                                    _approveBooking(booking);
                                  },
                            child: const Text('Approve'),
                          ),
                        ),
                      ],
                    ),
                    if (!_hasVerifiedPayment(booking)) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isUpdating
                              ? null
                              : () {
                                  _trace(
                                    'UI',
                                    'ALTERNATIVE PAYMENT APPROVAL tapped: '
                                    '${booking['id']}',
                                  );
                                  Navigator.pop(sheetContext);
                                  _approveWithoutProof(booking);
                                },
                          icon: const Icon(Icons.money_outlined),
                          label: const Text(
                            'Approve with alternative payment',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryBlue,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Only use this when an alternative payment arrangement '
                        'has been agreed with the customer. A reason is required.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ],

                  if (status == 'approved')
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isUpdating
                            ? null
                            : () {
                                _trace(
                                  'UI',
                                  'CONFIRM DISPATCH tapped: ${booking['id']}',
                                );
                                Navigator.pop(sheetContext);
                                _confirmDispatch(booking);
                              },
                        icon: const Icon(Icons.local_shipping_outlined),
                        label: const Text('Confirm equipment dispatch'),
                      ),
                    ),

                  if (status == 'dispatched')
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isUpdating
                            ? null
                            : () {
                                _trace(
                                  'UI',
                                  'CONFIRM RETURN tapped: ${booking['id']}',
                                );
                                Navigator.pop(sheetContext);
                                _confirmReturn(booking);
                              },
                        icon: const Icon(Icons.assignment_return_outlined),
                        label: const Text('Confirm equipment return'),
                      ),
                    ),

                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =====================================================
  // ENQUIRY DETAILS
  // =====================================================

  void _showEnquiryDetails(Map<String, dynamic> enquiry) {
    _trace('ENQUIRY_DETAILS', 'Opening enquiry ${enquiry['id']}');

    final customer = _customerFor(enquiry);
    final items = _enquiryItems(enquiry);
    final status = enquiry['status']?.toString() ?? 'open';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Enquiry ${_reference(enquiry['id'])}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(height: 8),
                _statusPill(status),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CUSTOMER CONTACT DETAILS',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _contactRow(
                        Icons.person_outline,
                        _customerName(customer),
                      ),
                      _contactRow(
                        Icons.phone_outlined,
                        _customerPhone(customer),
                      ),
                      _contactRow(
                        Icons.email_outlined,
                        _customerEmail(customer),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'What the customer is enquiring about',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The customer has requested the following equipment. '
                  'Please check availability for the dates below and '
                  'respond with suitable options.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  const Text('No equipment details available.')
                else
                  ...items.map((item) {
                    return Card(
                      elevation: 0,
                      color: AppColors.background,
                      child: ListTile(
                        leading: const Icon(
                          Icons.inventory_2_outlined,
                          color: AppColors.primaryBlue,
                        ),
                        title: Text(
                          item['item_name']?.toString() ??
                              'Unknown equipment',
                        ),
                        trailing: Text(
                          'Qty: ${item['quantity'] ?? 0}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 15),
                _detail('Enquiry received', _dateTime(enquiry['created_at'])),
                _detail('Event date', _dateTime(enquiry['event_date'])),
                _detail('Return date', _dateTime(enquiry['return_at'])),
                _detail(
                  'Event address',
                  enquiry['event_address']?.toString() ?? 'Not specified',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Customer explanation / additional notes',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    enquiry['notes']?.toString().trim().isNotEmpty == true
                        ? enquiry['notes'].toString()
                        : 'The customer did not provide additional notes.',
                  ),
                ),
                if (status == 'responded') ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Your previous response',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      enquiry['admin_response']?.toString() ??
                          'No response text available.',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Responded: ${_dateTime(enquiry['responded_at'])}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.grey,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                if (status == 'open')
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isUpdating
                          ? null
                          : () {
                              _trace(
                                'UI',
                                'RESPOND TO ENQUIRY tapped: ${enquiry['id']}',
                              );
                              Navigator.pop(sheetContext);
                              _respondToEnquiry(enquiry);
                            },
                      icon: const Icon(Icons.reply),
                      label: const Text('Respond to customer'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =====================================================
  // SMALL UI HELPERS
  // =====================================================

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactRow(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primaryBlue),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusPill(String status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _paymentStatusLabel(status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }

  // =====================================================
  // BOOKING CARD
  // =====================================================

  Widget _bookingCard(Map<String, dynamic> booking) {
    final customer = _customerFor(booking);
    final status = booking['status']?.toString() ?? 'unknown';
    final items = _bookingItems(booking);
    final verified = _hasVerifiedPayment(booking);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          _trace(
            'UI',
            'BOOKING CARD tapped: ${booking['id']}',
          );
          _showBookingDetails(booking);
        },
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _reference(booking['id']),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                  _statusPill(status),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _customerName(customer),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 5),
              Text(
                '${items.length} equipment item types',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 5),
              Text(
                'Event: ${_date(booking['event_date'])}',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 5),
              Text(
                'Total: ${_money(booking['total_amount'])}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBlue,
                ),
              ),
              if (status == 'pending') ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      verified ? Icons.verified : Icons.pending_actions,
                      size: 16,
                      color: verified ? Colors.green : Colors.orange,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        verified
                            ? 'Payment verified'
                            : 'Payment verification required',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: verified ? Colors.green : Colors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const Divider(height: 22),
              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'View booking details  ›',
                  style: TextStyle(
                    color: AppColors.primaryBlue,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // ENQUIRY CARD
  // =====================================================

  Widget _enquiryCard(Map<String, dynamic> enquiry) {
    final customer = _customerFor(enquiry);
    final status = enquiry['status']?.toString() ?? 'open';
    final items = _enquiryItems(enquiry);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(
          color: AppColors.border.withValues(alpha: 0.6),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () {
          _trace(
            'UI',
            'ENQUIRY CARD tapped: ${enquiry['id']}',
          );
          _showEnquiryDetails(enquiry);
        },
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.question_answer_outlined,
                    color: AppColors.primaryBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _reference(enquiry['id']),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                  _statusPill(status),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                _customerName(customer),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 7),
              _contactRow(
                Icons.phone_outlined,
                _customerPhone(customer),
              ),
              _contactRow(
                Icons.email_outlined,
                _customerEmail(customer),
              ),
              const Divider(height: 22),
              const Text(
                'Requested equipment',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(height: 7),
              if (items.isEmpty)
                const Text(
                  'Equipment details unavailable.',
                  style: TextStyle(fontSize: 12),
                )
              else
                ...items.map((item) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.inventory_2_outlined,
                          size: 15,
                          color: AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            item['item_name']?.toString() ??
                                'Unknown equipment',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Text(
                          'Qty: ${item['quantity'] ?? 0}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 10),
              Text(
                'Event: ${_date(enquiry['event_date'])}',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                'Return: ${_date(enquiry['return_at'])}',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              Text(
                enquiry['notes']?.toString().trim().isNotEmpty == true
                    ? enquiry['notes'].toString()
                    : 'No additional explanation provided.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              const Divider(height: 22),
              if (status == 'open')
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isUpdating
                        ? null
                        : () {
                            _trace(
                              'UI',
                              'VIEW AND RESPOND tapped: ${enquiry['id']}',
                            );
                            _showEnquiryDetails(enquiry);
                          },
                    icon: const Icon(Icons.reply),
                    label: const Text('View and respond'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                )
              else
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'View enquiry and response  ›',
                    style: TextStyle(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // FILTER CHIPS
  // =====================================================

  Widget _filterChips({
    required String selected,
    required List<String> values,
    required ValueChanged<String> onSelected,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: values.map((value) {
          final isSelected = selected == value;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(
                value == 'all'
                    ? 'All'
                    : value[0].toUpperCase() + value.substring(1),
              ),
              selected: isSelected,
              selectedColor: AppColors.primaryBlue,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : AppColors.primaryBlue,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) => onSelected(value),
            ),
          );
        }).toList(),
      ),
    );
  }

  // =====================================================
  // MAIN SCREEN
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final openCount =
        _enquiries.where((e) => e['status'] == 'open').length;

    final pendingCount =
        _bookings.where((b) => b['status'] == 'pending').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Management'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading
                ? null
                : () {
                    _trace('UI', 'Manual refresh tapped.');
                    _loadData();
                  },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadData,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.event_available,
                      color: Colors.white,
                      size: 32,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'PHUTHI Booking Management',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$pendingCount pending bookings  •  '
                      '$openCount open enquiries',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'bookings',
                    label: Text('Bookings'),
                    icon: Icon(Icons.calendar_month),
                  ),
                  ButtonSegment(
                    value: 'enquiries',
                    label: Text('Enquiries'),
                    icon: Icon(Icons.question_answer_outlined),
                  ),
                ],
                selected: {_section},
                onSelectionChanged: (selection) {
                  _trace(
                    'UI',
                    'Section changed to: ${selection.first}',
                  );
                  setState(() => _section = selection.first);
                },
              ),
              const SizedBox(height: 20),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(45),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryBlue,
                    ),
                  ),
                )
              else if (_errorMessage != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: AppColors.primaryRed,
                          size: 35,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadData,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_section == 'bookings') ...[
                const Text(
                  'Customer bookings',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(height: 10),
                _filterChips(
                  selected: _bookingFilter,
                  values: const [
                    'all',
                    'pending',
                    'approved',
                    'dispatched',
                    'completed',
                    'rejected',
                    'expired',
                    'cancelled',
                  ],
                  onSelected: (value) {
                    _trace('UI', 'Booking filter changed: $value');
                    setState(() => _bookingFilter = value);
                  },
                ),
                const SizedBox(height: 15),
                if (_filteredBookings.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),
                      child: Text('No bookings found.'),
                    ),
                  )
                else
                  ..._filteredBookings.map(_bookingCard),
              ] else ...[
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Customer enquiries',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ),
                    Text(
                      '$openCount awaiting response',
                      style: const TextStyle(
                        color: Colors.orange,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _filterChips(
                  selected: _enquiryFilter,
                  values: const ['all', 'open', 'responded'],
                  onSelected: (value) {
                    _trace('UI', 'Enquiry filter changed: $value');
                    setState(() => _enquiryFilter = value);
                  },
                ),
                const SizedBox(height: 15),
                if (_filteredEnquiries.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),
                      child: Column(
                        children: [
                          Icon(
                            Icons.mark_email_read_outlined,
                            size: 45,
                            color: AppColors.primaryBlue,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'No enquiries found.',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Customer enquiries will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ..._filteredEnquiries.map(_enquiryCard),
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
              const SizedBox(height: 7),
              const Center(
                child: Text(
                  'Those who trust in the lord like fowls',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
