
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';

class CustomerBookingsScreen extends StatefulWidget {
  const CustomerBookingsScreen({super.key});

  @override
  State<CustomerBookingsScreen> createState() =>
      _CustomerBookingsScreenState();
}

class _CustomerBookingsScreenState
    extends State<CustomerBookingsScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  late Future<List<Map<String, dynamic>>> _bookingsFuture;

  final Set<String> _uploadingBookingIds = {};

  static const int _maxFileSize = 5 * 1024 * 1024;

  @override
  void initState() {
    super.initState();
    _bookingsFuture = _loadBookings();
  }

  // =====================================================
  // LOAD BOOKINGS, EQUIPMENT AND PAYMENTS
  // =====================================================

  Future<List<Map<String, dynamic>>> _loadBookings() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Please sign in to view your bookings.');
    }

    final bookingResponse = await _supabase
        .from('bookings')
        .select()
        .eq('customer_id', user.id)
        .order('booking_date', ascending: false);

    final bookings = bookingResponse
        .map((row) => Map<String, dynamic>.from(row))
        .toList();

    if (bookings.isEmpty) return [];

    final bookingIds = bookings
        .map((booking) => booking['id'].toString())
        .toList();

    final bookingItemsResponse = await _supabase
        .from('booking_items')
        .select()
        .inFilter('booking_id', bookingIds);

    final bookingItems = bookingItemsResponse
        .map((row) => Map<String, dynamic>.from(row))
        .toList();

    final itemIds = bookingItems
        .map((item) => item['item_id'].toString())
        .toSet()
        .toList();

    List<Map<String, dynamic>> inventoryItems = [];

    if (itemIds.isNotEmpty) {
      final itemResponse = await _supabase
          .from('items')
          .select('id, name, category, image_url')
          .inFilter('id', itemIds);

      inventoryItems = itemResponse
          .map((row) => Map<String, dynamic>.from(row))
          .toList();
    }

    final inventoryMap = {
      for (final item in inventoryItems)
        item['id'].toString(): item,
    };

    final paymentResponse = await _supabase
        .from('payments')
        .select(
          'id, booking_id, amount, payment_method, proof_path, '
          'status, payment_date, created_at, rejection_reason',
        )
        .inFilter('booking_id', bookingIds)
        .order('created_at', ascending: false);

    final payments = paymentResponse
        .map((row) => Map<String, dynamic>.from(row))
        .toList();

    for (final booking in bookings) {
      final bookingId = booking['id'].toString();

      final lines = bookingItems
          .where(
            (line) =>
                line['booking_id'].toString() == bookingId,
          )
          .map((line) {
        final inventory = inventoryMap[line['item_id'].toString()];

        return {
          ...line,
          'item_name': inventory?['name'] ??
              'Equipment details unavailable',
          'category': inventory?['category'] ?? '',
          'image_url': inventory?['image_url'],
        };
      }).toList();

      booking['booking_items'] = lines;

      booking['payments'] = payments
          .where(
            (payment) =>
                payment['booking_id'].toString() == bookingId,
          )
          .toList();
    }

    return bookings;
  }

  // =====================================================
  // REFRESH
  // =====================================================

  Future<void> _refresh() async {
    final future = _loadBookings();

    setState(() {
      _bookingsFuture = future;
    });

    await future;
  }

  // =====================================================
  // DATE FORMATTING
  // =====================================================

  String _formatDate(dynamic value) {
    if (value == null) return 'Not specified';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'Not available';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}';
  }

  String _formatDateTime(dynamic value) {
    if (value == null) return 'Not specified';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'Not available';

    final local = date.toLocal();

    return '${_formatDate(value)} at '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  // =====================================================
  // MONEY FORMATTING
  // =====================================================

  String _formatMoney(dynamic value) {
    final amount = double.tryParse(value.toString()) ?? 0;
    return 'R ${amount.toStringAsFixed(2)}';
  }

  // =====================================================
  // BOOKING STATUS
  // =====================================================

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'rejected':
      case 'expired':
        return AppColors.primaryRed;
      case 'completed':
        return Colors.blue;
      case 'dispatched':
        return Colors.teal;
      case 'cancelled':
        return Colors.grey;
      default:
        return AppColors.primaryBlue;
    }
  }

  // =====================================================
  // PAYMENT STATUS
  // =====================================================

  Color _paymentStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
        return Colors.green;
      case 'submitted':
        return Colors.orange;
      case 'rejected':
        return AppColors.primaryRed;
      default:
        return Colors.grey;
    }
  }

  String _paymentStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'verified':
        return 'PAYMENT VERIFIED';
      case 'submitted':
        return 'AWAITING ADMIN REVIEW';
      case 'rejected':
        return 'PAYMENT PROOF REJECTED';
      case 'pending':
        return 'PAYMENT NOT YET SUBMITTED';
      default:
        return status.toUpperCase();
    }
  }

  // =====================================================
  // BOOKING REFERENCE
  // =====================================================

  String _bookingReference(dynamic id) {
    final value = id.toString();

    final shortId = value.length >= 8
        ? value.substring(0, 8)
        : value;

    return 'PHU-${shortId.toUpperCase()}';
  }

  // =====================================================
  // EQUIPMENT SUMMARY
  // =====================================================

  String _equipmentSummary(List<Map<String, dynamic>> lines) {
    if (lines.isEmpty) {
      return 'Equipment details unavailable';
    }

    return lines.map((line) {
      final quantity =
          int.tryParse(line['quantity'].toString()) ?? 0;

      final name = line['item_name']?.toString() ??
          'Unknown equipment';

      return '$quantity × $name';
    }).join(', ');
  }

  // =====================================================
  // PAYMENT UPLOAD AVAILABILITY
  // =====================================================

  bool _canUploadPayment(Map<String, dynamic> booking) {
    final payments =
        (booking['payments'] as List?) ?? [];

    if (payments.isEmpty) return true;

    final hasVerifiedPayment = payments.any(
      (payment) =>
          payment['status'].toString().toLowerCase() ==
          'verified',
    );

    if (hasVerifiedPayment) return false;

    final latestPayment =
        Map<String, dynamic>.from(payments.first as Map);

    final latestStatus =
        latestPayment['status'].toString().toLowerCase();

    return latestStatus != 'submitted';
  }

  // =====================================================
  // CHOOSE FILE AND UPLOAD PAYMENT PROOF
  // =====================================================

  Future<void> _uploadPaymentProof(
    Map<String, dynamic> booking,
  ) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      _showMessage('Please sign in again.');
      return;
    }

    final bookingId = booking['id'].toString();

    if (!_canUploadPayment(booking)) {
      _showMessage(
        'A payment is already awaiting review or has been verified.',
      );
      return;
    }

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final bytes = file.bytes;
      final extension = (file.extension ?? '').toLowerCase();

      if (bytes == null || bytes.isEmpty) {
        _showMessage('Unable to read the selected file.');
        return;
      }

      if (bytes.length > _maxFileSize) {
        _showMessage('File must not exceed 5 MB.');
        return;
      }

      const allowedExtensions = [
        'jpg',
        'jpeg',
        'png',
        'webp',
        'pdf',
      ];

      if (!allowedExtensions.contains(extension)) {
        _showMessage('Please select a JPG, PNG, WebP or PDF file.');
        return;
      }

      final amount = await _requestPaymentAmount(booking);

      if (amount == null) return;

      if (!mounted) return;

      setState(() {
        _uploadingBookingIds.add(bookingId);
      });

      final mimeTypes = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
        'pdf': 'application/pdf',
      };

      final timestamp = DateTime.now().microsecondsSinceEpoch;
      final fileName = '${timestamp}_deposit_slip.$extension';

      final proofPath =
          '${user.id}/$bookingId/$fileName';

      // Upload into the existing private Supabase bucket.
      await _supabase.storage
          .from('payment-proofs')
          .uploadBinary(
            proofPath,
            bytes,
            fileOptions: FileOptions(
              contentType: mimeTypes[extension],
              upsert: false,
            ),
          );

      try {
        // Create a submitted payment record after successful upload.
        await _supabase.from('payments').insert({
          'booking_id': bookingId,
          'customer_id': user.id,
          'amount': amount,
          'payment_method': 'bank_transfer',
          'proof_path': proofPath,
          'status': 'submitted',
          'payment_date': DateTime.now().toIso8601String(),
        });
      } catch (_) {
        // Remove the uploaded file if the database insert fails.
        await _supabase.storage
            .from('payment-proofs')
            .remove([proofPath]);

        rethrow;
      }

      if (!mounted) return;

      _showMessage('Payment proof submitted successfully.');

      await _refresh();
    } catch (error) {
      if (mounted) {
        _showMessage('Payment upload failed: $error');
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploadingBookingIds.remove(bookingId);
        });
      }
    }
  }

  // =====================================================
  // PAYMENT AMOUNT
  // =====================================================

  
Future<double?> _requestPaymentAmount(
  Map<String, dynamic> booking,
) async {
  final total = double.tryParse(
        booking['total_amount']?.toString() ?? '',
      ) ??
      0;

  final controller = TextEditingController(
    text: total > 0 ? total.toStringAsFixed(2) : '',
  );

  try {
    if (!mounted) return null;

    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Payment amount'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter the amount paid as shown on your deposit slip.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount paid (R)',
                  prefixText: 'R ',
                  border: OutlineInputBorder(),
                ),
              ),
              if (total > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Total booking amount: ${_formatMoney(total)}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final value = double.tryParse(
                  controller.text.trim(),
                );

                if (value == null || value <= 0) {
                  return;
                }

                Navigator.pop(dialogContext, value);
              },
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );

    return amount;
  } finally {
    // Allow the dialog dismissal transition to finish.
    await Future<void>.delayed(
      const Duration(milliseconds: 300),
    );
    controller.dispose();
  }
}

  // =====================================================
  // MESSAGE
  // =====================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // =====================================================
  // PAYMENT SECTION
  // =====================================================

  Widget _paymentSection(Map<String, dynamic> booking) {
    final payments =
        (booking['payments'] as List?) ?? [];

    final bookingId = booking['id'].toString();
    final uploading = _uploadingBookingIds.contains(bookingId);
    final canUpload = _canUploadPayment(booking);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),

        const Text(
          'Payment and deposit slip',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.primaryBlue,
          ),
        ),

        const SizedBox(height: 10),

        if (payments.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.orange.withValues(alpha: 0.3),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: Colors.orange,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No payment proof has been submitted for this booking.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          )
        else
          ...payments.map((payment) {
            final status =
                payment['status']?.toString() ?? 'pending';

            final color = _paymentStatusColor(status);

            final proofPath =
                payment['proof_path']?.toString() ?? '';

            final fileName = proofPath.isEmpty
                ? 'No proof file'
                : proofPath.split('/').last;

            final rejectionReason =
                payment['rejection_reason']?.toString() ?? '';

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        color: color,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _formatMoney(payment['amount']),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Text(
                    _paymentStatusLabel(status),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    'Submitted: ${_formatDateTime(payment['payment_date'] ?? payment['created_at'])}',
                    style: const TextStyle(fontSize: 11),
                  ),

                  const SizedBox(height: 6),

                  Row(
                    children: [
                      const Icon(
                        Icons.attach_file,
                        size: 15,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          fileName,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),

                  if (status.toLowerCase() == 'rejected' &&
                      rejectionReason.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryRed.withValues(
                          alpha: 0.07,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Admin rejection reason:\n$rejectionReason',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.primaryRed,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),

        const SizedBox(height: 8),

        if (canUpload)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: uploading
                  ? null
                  : () => _uploadPaymentProof(booking),
              icon: uploading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.upload_file),
              label: Text(
                uploading
                    ? 'Uploading payment proof...'
                    : payments.any(
                        (payment) =>
                            payment['status'].toString() ==
                            'rejected',
                      )
                        ? 'Upload corrected proof'
                        : 'Upload deposit slip',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(
                  vertical: 13,
                ),
              ),
            ),
          )
        else if (payments.any(
          (payment) =>
              payment['status'].toString().toLowerCase() ==
              'verified',
        ))
          const Text(
            'Your payment has been verified. Thank you.',
            style: TextStyle(
              color: Colors.green,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          )
        else
          const Text(
            'Your payment proof is awaiting admin review.',
            style: TextStyle(
              color: Colors.orange,
              fontSize: 12,
            ),
          ),

        const SizedBox(height: 8),

        const Text(
          'Accepted files: JPG, PNG, WebP or PDF. Maximum size: 5 MB.',
          style: TextStyle(
            fontSize: 10,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  // =====================================================
  // MAIN SCREEN
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.white,
        elevation: 0,
        centerTitle: true,
        title: const Column(
          children: [
            Text(
              'MY BOOKINGS',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
                letterSpacing: 1.5,
              ),
            ),
            Text(
              'PHUTHI TENT AND TOILET HIRE',
              style: TextStyle(
                fontSize: 9,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _bookingsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppColors.primaryBlue,
              ),
            );
          }

          if (snapshot.hasError) {
            return _buildError(snapshot.error.toString());
          }

          final bookings = snapshot.data ?? [];

          if (bookings.isEmpty) {
            return _buildEmpty();
          }

          final pending = bookings.where(
            (booking) =>
                booking['status'].toString().toLowerCase() ==
                'pending',
          ).length;

          final approved = bookings.where(
            (booking) =>
                booking['status'].toString().toLowerCase() ==
                'approved',
          ).length;

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SummaryCard(
                        title: 'Total bookings',
                        count: bookings.length,
                        color: AppColors.primaryBlue,
                        icon: Icons.calendar_month,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SummaryCard(
                        title: 'Pending',
                        count: pending,
                        color: Colors.orange,
                        icon: Icons.hourglass_top,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SummaryCard(
                        title: 'Approved',
                        count: approved,
                        color: Colors.green,
                        icon: Icons.check_circle_outline,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                const Text(
                  'Booking history',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryBlue,
                  ),
                ),

                const SizedBox(height: 14),

                ...bookings.map(
                  (booking) => _buildBookingCard(booking),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // =====================================================
  // ERROR DISPLAY
  // =====================================================

  Widget _buildError(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: AppColors.primaryRed,
              size: 50,
            ),
            const SizedBox(height: 15),
            const Text(
              'Unable to load your bookings.',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: AppColors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // EMPTY BOOKINGS
  // =====================================================

  Widget _buildEmpty() {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 130),
          Icon(
            Icons.event_busy_outlined,
            size: 75,
            color: AppColors.primaryBlue,
          ),
          SizedBox(height: 18),
          Text(
            'No bookings yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: AppColors.primaryBlue,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Your booking requests will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // BOOKING CARD
  // =====================================================

  Widget _buildBookingCard(Map<String, dynamic> booking) {
    final status = booking['status'].toString();
    final color = _statusColor(status);

    final lines = (booking['booking_items'] as List)
        .cast<Map<String, dynamic>>();

    return Card(
      color: AppColors.white,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(
          color: AppColors.border.withValues(alpha: 0.6),
        ),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(
          16, 0, 16, 16,
        ),
        iconColor: AppColors.primaryBlue,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'BOOKING REFERENCE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _bookingReference(booking['id']),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.primaryBlue,
                fontSize: 17,
              ),
            ),
          ],
        ),

        subtitle: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 15,
                    color: AppColors.primaryBlue,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _equipmentSummary(lines),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.event_outlined,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Event date: ${_formatDate(booking['event_date'])}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.circle,
                    size: 10,
                    color: color,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'Booking status: ${status.toUpperCase()}',
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        trailing: const Icon(
          Icons.keyboard_arrow_down,
          color: AppColors.primaryRed,
        ),

        children: [
          const Divider(),

          _detailRow(
            'Booking reference',
            _bookingReference(booking['id']),
          ),

          _detailRow(
            'Request date',
            _formatDate(booking['booking_date']),
          ),

          _detailRow(
            'Event date',
            _formatDateTime(booking['event_date']),
          ),

          _detailRow(
            'Return date',
            _formatDateTime(booking['return_at']),
          ),

          _detailRow(
            'Booking status',
            status.toUpperCase(),
          ),

          _detailRow(
            'Event address',
            booking['event_address']?.toString() ?? '',
          ),

          if (booking['notes'] != null &&
              booking['notes'].toString().trim().isNotEmpty)
            _detailRow(
              'Notes',
              booking['notes'].toString(),
            ),

          const SizedBox(height: 12),

          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Equipment booked',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryBlue,
              ),
            ),
          ),

          const SizedBox(height: 10),

          if (lines.isEmpty)
            const Text('No equipment details available.')
          else
            ...lines.map((line) {
              final quantity =
                  int.tryParse(line['quantity'].toString()) ?? 0;

              final price =
                  double.tryParse(line['unit_price'].toString()) ?? 0;

              return Container(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.inventory_2_outlined,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            line['item_name'].toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Quantity: $quantity',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      _formatMoney(price * quantity),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
              );
            }),

          const Divider(),

          _detailRow(
            'Total booking amount',
            _formatMoney(booking['total_amount']),
            bold: true,
          ),

          const SizedBox(height: 12),

          _paymentSection(booking),

          const SizedBox(height: 8),

          const Text(
            'For payment assistance, please contact PHUTHI.',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // BOOKING DETAILS ROW
  // =====================================================

  Widget _detailRow(
    String label,
    String value, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: bold
                    ? FontWeight.bold
                    : FontWeight.w500,
                color: AppColors.primaryBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// SUMMARY CARD
// =====================================================

class _SummaryCard extends StatelessWidget {
  final String title;
  final int count;
  final Color color;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(13),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 7,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: color,
            size: 23,
          ),
          const SizedBox(height: 8),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
