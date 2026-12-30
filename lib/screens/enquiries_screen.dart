
import 'package:flutter/material.dart';

import '../services/supabase_service.dart';
import '../theme/app_colors.dart';

class EnquiriesScreen extends StatefulWidget {
  const EnquiriesScreen({super.key});

  @override
  State<EnquiriesScreen> createState() => _EnquiriesScreenState();
}

class _EnquiriesScreenState extends State<EnquiriesScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  List<Map<String, dynamic>> _enquiries = [];
  Map<String, Map<String, dynamic>> _customers = {};

  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    _loadEnquiries();
  }

  Future<void> _loadEnquiries() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final response = await SupabaseService.client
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
            booking_enquiry_items (
              item_name,
              quantity
            )
          ''')
          .order('created_at', ascending: false);

      final enquiries = List<Map<String, dynamic>>.from(
        (response as List).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );

      final customerIds = enquiries
          .map((item) => item['customer_id']?.toString())
          .whereType<String>()
          .toSet()
          .toList();

      final Map<String, Map<String, dynamic>> customers = {};

      if (customerIds.isNotEmpty) {
        final profiles = await SupabaseService.client
            .from('profiles')
            .select('id, full_name, email, phone_number')
            .inFilter('id', customerIds);

        for (final profile in profiles) {
          final customer = Map<String, dynamic>.from(profile);
          final id = customer['id']?.toString();

          if (id != null) {
            customers[id] = customer;
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _enquiries = enquiries;
        _customers = customers;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  List<Map<String, dynamic>> get _filteredEnquiries {
    if (_filter == 'All') return _enquiries;

    return _enquiries.where((enquiry) {
      final status = enquiry['status']?.toString().toLowerCase();

      if (_filter == 'Open') return status == 'open';
      if (_filter == 'Responded') return status == 'responded';

      return true;
    }).toList();
  }

  int get _openCount {
    return _enquiries.where(
      (item) => item['status']?.toString().toLowerCase() == 'open',
    ).length;
  }

  int get _respondedCount {
    return _enquiries.where(
      (item) => item['status']?.toString().toLowerCase() == 'responded',
    ).length;
  }

  Future<void> _respondToEnquiry(
    Map<String, dynamic> enquiry,
  ) async {
    final responseText = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _EnquiryResponseDialog(),
    );

    if (responseText == null || responseText.trim().isEmpty) return;

    try {
      await SupabaseService.client.rpc(
        'respond_to_booking_enquiry',
        params: {
          'p_enquiry_id': enquiry['id'],
          'p_response': responseText.trim(),
        },
      );

      if (!mounted) return;

      await _loadEnquiries();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your response has been sent to the customer.'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to send response: $error'),
          backgroundColor: AppColors.primaryRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Not provided';

    try {
      final date = DateTime.parse(value.toString()).toLocal();

      final day = date.day.toString().padLeft(2, '0');
      final month = date.month.toString().padLeft(2, '0');
      final year = date.year.toString();

      final hour = date.hour.toString().padLeft(2, '0');
      final minute = date.minute.toString().padLeft(2, '0');

      return '$day/$month/$year at $hour:$minute';
    } catch (_) {
      return value.toString();
    }
  }

  String _shortReference(dynamic id) {
    if (id == null) return 'N/A';

    final value = id.toString();

    if (value.length <= 8) return value;

    return value.substring(0, 8).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Customer Enquiries',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh enquiries',
            onPressed: _isLoading ? null : _loadEnquiries,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 50,
                color: Colors.red,
              ),
              const SizedBox(height: 12),
              const Text(
                'Unable to load enquiries',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadEnquiries,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadEnquiries,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSummaryCards(),
          const SizedBox(height: 22),
          const Text(
            'Manage customer enquiries',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Review what customers need, then respond to help them '
            'complete their booking.',
            style: TextStyle(
              color: Colors.grey.shade700,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          _buildFilters(),
          const SizedBox(height: 16),
          if (_filteredEnquiries.isEmpty)
            _buildEmptyState()
          else
            ..._filteredEnquiries.map(_buildEnquiryCard),
        ],
      ),
    );
  }

  Widget _buildSummaryCards() {
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            title: 'Total',
            count: _enquiries.length,
            icon: Icons.inbox_outlined,
            color: AppColors.primaryBlue,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _summaryCard(
            title: 'Open',
            count: _openCount,
            icon: Icons.mark_email_unread_outlined,
            color: Colors.orange.shade800,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _summaryCard(
            title: 'Responded',
            count: _respondedCount,
            icon: Icons.check_circle_outline,
            color: Colors.green.shade700,
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 16,
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 25),
            const SizedBox(height: 8),
            Text(
              count.toString(),
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return Wrap(
      spacing: 8,
      children: [
        _filterChip('All'),
        _filterChip('Open'),
        _filterChip('Responded'),
      ],
    );
  }

  Widget _filterChip(String value) {
    final selected = _filter == value;

    return ChoiceChip(
      label: Text(value),
      selected: selected,
      selectedColor: AppColors.primaryBlue,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: selected ? Colors.white : Colors.black87,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) {
        setState(() {
          _filter = value;
        });
      },
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 60,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 12),
          const Text(
            'No enquiries found',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _filter == 'All'
                ? 'Customer enquiries will appear here.'
                : 'There are no $_filter enquiries at the moment.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildEnquiryCard(Map<String, dynamic> enquiry) {
    final customerId = enquiry['customer_id']?.toString();
    final customer = _customers[customerId] ?? {};

    final customerName =
        customer['full_name']?.toString().trim().isNotEmpty == true
            ? customer['full_name'].toString()
            : 'Customer';

    final phone = customer['phone_number']?.toString();
    final email = customer['email']?.toString();

    final status = enquiry['status']?.toString().toLowerCase() ?? 'open';
    final isResponded = status == 'responded';

    final items = enquiry['booking_enquiry_items'];

    final enquiryItems = items is List
        ? List<Map<String, dynamic>>.from(
            items.map((item) => Map<String, dynamic>.from(item as Map)),
          )
        : <Map<String, dynamic>>[];

    return Card(
      color: Colors.white,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customerName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Enquiry #${_shortReference(enquiry['id'])}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                _statusBadge(isResponded),
              ],
            ),
            const Divider(height: 25),
            _sectionTitle('Customer contact details'),
            const SizedBox(height: 8),
            _DetailLine(
              icon: Icons.phone_outlined,
              label: 'Phone',
              value: phone?.isNotEmpty == true ? phone! : 'Not provided',
            ),
            _DetailLine(
              icon: Icons.email_outlined,
              label: 'Email',
              value: email?.isNotEmpty == true ? email! : 'Not provided',
            ),
            const SizedBox(height: 14),
            _sectionTitle('Equipment requested'),
            const SizedBox(height: 8),
            if (enquiryItems.isEmpty)
              const Text('No equipment details available.')
            else
              ...enquiryItems.map((item) {
                final name = item['item_name']?.toString() ?? 'Equipment';
                final quantity = item['quantity']?.toString() ?? '0';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.inventory_2_outlined,
                        size: 18,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(name)),
                      Text(
                        'Qty: $quantity',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 14),
            _sectionTitle('Event information'),
            const SizedBox(height: 8),
            _DetailLine(
              icon: Icons.event_outlined,
              label: 'Event date',
              value: _formatDate(enquiry['event_date']),
            ),
            _DetailLine(
              icon: Icons.event_available_outlined,
              label: 'Return date',
              value: _formatDate(enquiry['return_at']),
            ),
            _DetailLine(
              icon: Icons.location_on_outlined,
              label: 'Address',
              value: enquiry['event_address']?.toString().isNotEmpty == true
                  ? enquiry['event_address'].toString()
                  : 'Not provided',
            ),
            _DetailLine(
              icon: Icons.access_time,
              label: 'Received',
              value: _formatDate(enquiry['created_at']),
            ),
            const SizedBox(height: 14),
            _sectionTitle('Why did the customer send this enquiry?'),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.blue.shade100),
              ),
              child: Text(
                enquiry['notes']?.toString().trim().isNotEmpty == true
                    ? enquiry['notes'].toString()
                    : 'The customer did not provide additional details.',
                style: const TextStyle(height: 1.45),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.orange,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This is an enquiry, not a confirmed booking. '
                      'The customer is asking for information or clarification '
                      'before proceeding. No equipment stock is reserved '
                      'when an enquiry is submitted. After receiving your '
                      'response, the customer can proceed with a booking.',
                      style: TextStyle(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            if (isResponded) ...[
              const SizedBox(height: 16),
              _sectionTitle('Your response to the customer'),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Text(
                  enquiry['admin_response']?.toString().isNotEmpty == true
                      ? enquiry['admin_response'].toString()
                      : 'Response recorded.',
                  style: const TextStyle(height: 1.45),
                ),
              ),
              if (enquiry['responded_at'] != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Responded: ${_formatDate(enquiry['responded_at'])}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ] else ...[
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _respondToEnquiry(enquiry),
                  icon: const Icon(Icons.reply),
                  label: const Text('Respond to customer'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: AppColors.primaryBlue,
      ),
    );
  }

  Widget _statusBadge(bool isResponded) {
    final color = isResponded ? Colors.green : Colors.orange.shade800;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isResponded ? 'Responded' : 'Open',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 18,
            color: Colors.grey.shade600,
          ),
          const SizedBox(width: 9),
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EnquiryResponseDialog extends StatefulWidget {
  const _EnquiryResponseDialog();

  @override
  State<_EnquiryResponseDialog> createState() =>
      _EnquiryResponseDialogState();
}

class _EnquiryResponseDialogState extends State<_EnquiryResponseDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _sendResponse() {
    final response = _controller.text.trim();

    if (response.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a response before sending.'),
        ),
      );
      return;
    }

    Navigator.of(context).pop(response);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Respond to customer',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Write a clear response to the customer. Explain '
              'availability, pricing or any information they requested.',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 4,
              maxLines: 6,
              maxLength: 1500,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Type your response here...',
                alignLabelWithHint: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _sendResponse,
          icon: const Icon(Icons.send),
          label: const Text('Send response'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
