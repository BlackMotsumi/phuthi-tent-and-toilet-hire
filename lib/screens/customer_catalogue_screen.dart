
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';

class CustomerCatalogueScreen extends StatefulWidget {
  final String initialCategory;

  const CustomerCatalogueScreen({
    super.key,
    required this.initialCategory,
  });

  @override
  State<CustomerCatalogueScreen> createState() =>
      _CustomerCatalogueScreenState();
}

class _CustomerCatalogueScreenState
    extends State<CustomerCatalogueScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  String _selectedCategory = 'all';
  List<Map<String, dynamic>> _items = [];
  final Map<String, int> _cart = {};

  bool _isLoading = true;
  String? _loadError;

  final List<Map<String, String>> _categories = [
    {'id': 'all', 'label': 'All'},
    {'id': 'tent', 'label': 'Tents'},
    {'id': 'toilet', 'label': 'Toilets'},
    {'id': 'chair', 'label': 'Chairs'},
    {'id': 'extra', 'label': 'Extras'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory.toLowerCase();
    _loadItems();
  }

  // ----------------------------------------------------------
  // LOAD EQUIPMENT
  // ----------------------------------------------------------

  Future<void> _loadItems() async {
    try {
      final response = await _supabase
          .from('items')
          .select()
          .eq('is_active', true)
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        _items = List<Map<String, dynamic>>.from(response);
        _isLoading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = error.toString();
      });
    }
  }

  // ----------------------------------------------------------
  // IMAGE URL
  // ----------------------------------------------------------

  String _imageUrl(Map<String, dynamic> item) {
    final imagePath = item['image_url']?.toString().trim() ?? '';

    if (imagePath.isEmpty) {
      return '';
    }

    // Support existing complete URLs.
    if (imagePath.startsWith('https://') ||
        imagePath.startsWith('http://')) {
      return imagePath;
    }

    var storagePath = imagePath.startsWith('/')
        ? imagePath.substring(1)
        : imagePath;

    // Remove bucket name if it is already included.
    if (storagePath.startsWith('product-images/')) {
      storagePath =
          storagePath.substring('product-images/'.length);
    }

    // Generate the public URL from Supabase Storage.
    return _supabase.storage
        .from('product-images')
        .getPublicUrl(storagePath);
  }

  // ----------------------------------------------------------
  // CATALOGUE HELPERS
  // ----------------------------------------------------------

  List<Map<String, dynamic>> get _filteredItems {
    if (_selectedCategory == 'all') return _items;

    return _items.where((item) {
      return item['category']?.toString().toLowerCase() ==
          _selectedCategory;
    }).toList();
  }

  int _quantity(Map<String, dynamic> item) {
    return _cart[item['id'].toString()] ?? 0;
  }

  double _price(Map<String, dynamic> item) {
    final value = item['price'];

    if (value is num) return value.toDouble();

    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  int get _cartCount {
    return _cart.values.fold(
      0,
      (total, quantity) => total + quantity,
    );
  }

  double get _cartTotal {
    double total = 0;

    for (final item in _items) {
      total += _quantity(item) * _price(item);
    }

    return total;
  }

  void _changeQuantity(
    Map<String, dynamic> item,
    int change,
  ) {
    final id = item['id'].toString();
    final next = _quantity(item) + change;

    if (next < 0) return;

    setState(() {
      if (next == 0) {
        _cart.remove(id);
      } else {
        _cart[id] = next;
      }
    });
  }

  String _formatPrice(double amount) {
    return 'R ${amount.toStringAsFixed(2)}';
  }

  String _categoryLabel(String category) {
    switch (category.toLowerCase()) {
      case 'tent':
        return 'Tent';
      case 'toilet':
        return 'Toilet';
      case 'chair':
        return 'Chair';
      case 'extra':
        return 'Extra equipment';
      default:
        return category;
    }
  }

  // ----------------------------------------------------------
  // IMAGE PLACEHOLDER
  // ----------------------------------------------------------

  Widget _imagePlaceholder() {
    return Container(
      color: Colors.grey.shade100,
      child: const Center(
        child: Icon(
          Icons.image_outlined,
          size: 48,
          color: Colors.grey,
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // ENLARGED EQUIPMENT PHOTO PREVIEW
  // ----------------------------------------------------------

  void _showImagePreview(String imageUrl, String itemName) {
    if (imageUrl.trim().isEmpty) return;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        final screenHeight =
            MediaQuery.of(dialogContext).size.height;

        return Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        itemName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close photo',
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                      },
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: screenHeight * 0.65,
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4,
                    child: Center(
                      child: Image.network(
                        imageUrl,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;

                          return const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white,
                                  size: 55,
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'This photo could not be loaded.',
                                  style: TextStyle(
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Pinch or use your mouse wheel to zoom.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ----------------------------------------------------------
  // AVAILABILITY MESSAGE
  // ----------------------------------------------------------

  String _availabilityMessage(
    String error,
    List<Map<String, dynamic>> selectedItems,
  ) {
    final pattern = RegExp(
      r'Insufficient availability for item ([0-9a-fA-F-]+)\. '
      r'Requested: (\d+), available for these dates: (\d+)',
      caseSensitive: false,
    );

    final match = pattern.firstMatch(error);

    if (match == null) {
      return 'Unfortunately, the selected equipment is not available '
          'in the quantities requested for your chosen dates. '
          'Please send an enquiry to PHUTHI so we can assist you.';
    }

    final itemId = match.group(1);
    final requested = int.tryParse(match.group(2) ?? '') ?? 0;
    final available = int.tryParse(match.group(3) ?? '') ?? 0;

    final item = selectedItems.firstWhere(
      (selectedItem) =>
          selectedItem['id']?.toString() == itemId,
      orElse: () => <String, dynamic>{},
    );

    final itemName =
        item['name']?.toString() ?? 'this equipment';

    return 'Unfortunately, you requested $requested '
        '${requested == 1 ? 'unit' : 'units'} of $itemName, '
        'but only $available '
        '${available == 1 ? 'unit is' : 'units are'} available '
        'for your selected dates.\n\n'
        'You can reduce the quantity or send an enquiry to PHUTHI. '
        'Our team will review your request and see how we can assist.';
  }

  // ----------------------------------------------------------
  // DATE AND TIME HELPERS
  // ----------------------------------------------------------

  Future<DateTime?> _pickDateTime(
    BuildContext context, {
    DateTime? initialDate,
    DateTime? firstDate,
  }) async {
    final now = DateTime.now();

    final earliest =
        firstDate ?? DateTime(now.year, now.month, now.day);

    final proposed = initialDate ?? earliest;

    final safeInitial =
        proposed.isBefore(earliest) ? earliest : proposed;

    final date = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: earliest,
      lastDate: DateTime(now.year + 5),
    );

    if (date == null || !context.mounted) return null;

    final time = await showTimePicker(
      context: context,
      initialTime: initialDate != null
          ? TimeOfDay.fromDateTime(initialDate)
          : const TimeOfDay(hour: 10, minute: 0),
    );

    if (time == null) return null;

    return DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
  }

  String _formatDateTime(DateTime? date) {
    if (date == null) return 'Select date and time';

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year;
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$day/$month/$year at $hour:$minute';
  }

  // ----------------------------------------------------------
  // SHOPPING CART AND BOOKING
  // ----------------------------------------------------------

  void _showCart() {
    final selectedItems = _items.where((item) {
      return _quantity(item) > 0;
    }).toList();

    if (selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one item.'),
          backgroundColor: AppColors.primaryRed,
        ),
      );
      return;
    }

    final addressController = TextEditingController();
    final notesController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    DateTime? eventDate;
    DateTime? returnAt;

    bool isSubmitting = false;
    bool bookingSubmitted = false;
    bool enquirySubmitted = false;
    bool availabilityIssue = false;

    String? dateError;
    String? submitError;
    String? bookingReference;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      isDismissible: true,
      enableDrag: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            // ------------------------------------------------
            // SUBMIT BOOKING
            // ------------------------------------------------

            Future<void> submitBooking() async {
              if (isSubmitting ||
                  bookingSubmitted ||
                  enquirySubmitted) {
                return;
              }

              if (selectedItems.isEmpty) {
                setSheetState(() {
                  submitError = 'Please select at least one item.';
                });
                return;
              }

              if (eventDate == null) {
                setSheetState(() {
                  dateError =
                      'Please select your event date and time.';
                  submitError = null;
                });
                return;
              }

              if (returnAt == null) {
                setSheetState(() {
                  dateError =
                      'Please select your return date and time.';
                  submitError = null;
                });
                return;
              }

              if (!eventDate!.isAfter(DateTime.now())) {
                setSheetState(() {
                  dateError =
                      'Your event date and time must be in the future.';
                });
                return;
              }

              if (!returnAt!.isAfter(eventDate!)) {
                setSheetState(() {
                  dateError =
                      'Your return date and time must be after your event.';
                });
                return;
              }

              if (!(formKey.currentState?.validate() ?? false)) {
                return;
              }

              for (final item in selectedItems) {
                final id = item['id']?.toString() ?? '';
                final quantity = _quantity(item);

                if (id.isEmpty || quantity < 1) {
                  setSheetState(() {
                    submitError =
                        'One of your selected items is invalid. '
                        'Please review your selection.';
                  });
                  return;
                }
              }

              setSheetState(() {
                isSubmitting = true;
                dateError = null;
                submitError = null;
                availabilityIssue = false;
              });

              try {
                final bookingItems = selectedItems.map((item) {
                  return {
                    'item_id': item['id'].toString(),
                    'quantity': _quantity(item),
                  };
                }).toList();

                debugPrint(
                  'PHUTHI: Submitting booking request...',
                );
                debugPrint('PHUTHI: Items: $bookingItems');

                final result = await _supabase.rpc(
                  'create_customer_booking',
                  params: {
                    'p_event_date':
                        eventDate!.toUtc().toIso8601String(),
                    'p_return_at':
                        returnAt!.toUtc().toIso8601String(),
                    'p_event_address':
                        addressController.text.trim(),
                    'p_notes':
                        notesController.text.trim().isEmpty
                            ? null
                            : notesController.text.trim(),
                    'p_items': bookingItems,
                  },
                );

                debugPrint('PHUTHI RPC RESULT: $result');

                if (result is! Map) {
                  throw Exception(
                    'The booking response was not in the expected '
                    'format. Please contact PHUTHI before trying again.',
                  );
                }

                final response =
                    Map<String, dynamic>.from(result);

                if (response['success'] != true) {
                  throw Exception(
                    response['message']?.toString() ??
                        'The booking could not be submitted.',
                  );
                }

                final reference =
                    response['booking_id']?.toString() ?? '';

                if (reference.isEmpty) {
                  throw Exception(
                    'The server did not return a booking reference. '
                    'Please check My Bookings before submitting again.',
                  );
                }

                debugPrint(
                  'PHUTHI: BOOKING SUCCESS: $reference',
                );

                if (!mounted || !sheetContext.mounted) return;

                setState(() {
                  _cart.clear();
                });

                setSheetState(() {
                  isSubmitting = false;
                  bookingSubmitted = true;
                  bookingReference = reference;
                  submitError = null;
                  dateError = null;
                  availabilityIssue = false;
                });
              } catch (error, stackTrace) {
                debugPrint('PHUTHI BOOKING ERROR: $error');
                debugPrint('PHUTHI BOOKING STACK: $stackTrace');

                if (!mounted || !sheetContext.mounted) return;

                final errorMessage = error
                    .toString()
                    .replaceFirst('Exception: ', '');

                final lowerError = errorMessage.toLowerCase();

                final isUnavailable =
                    lowerError.contains('insufficient availability');

                setSheetState(() {
                  isSubmitting = false;
                  availabilityIssue = isUnavailable;

                  submitError = isUnavailable
                      ? _availabilityMessage(
                          errorMessage,
                          selectedItems,
                        )
                      : errorMessage;
                });
              }
            }

            // ------------------------------------------------
            // SUBMIT EQUIPMENT ENQUIRY
            // ------------------------------------------------

            Future<void> submitEnquiry() async {
              if (isSubmitting ||
                  enquirySubmitted ||
                  bookingSubmitted) {
                return;
              }

              if (eventDate == null || returnAt == null) {
                setSheetState(() {
                  dateError =
                      'Please select your event and return dates.';
                });
                return;
              }

              if (!eventDate!.isAfter(DateTime.now())) {
                setSheetState(() {
                  dateError =
                      'Your event date and time must be in the future.';
                });
                return;
              }

              if (!returnAt!.isAfter(eventDate!)) {
                setSheetState(() {
                  dateError =
                      'Your return date must be after your event.';
                });
                return;
              }

              if (!(formKey.currentState?.validate() ?? false)) {
                return;
              }

              setSheetState(() {
                isSubmitting = true;
                submitError = null;
                dateError = null;
              });

              try {
                final enquiryItems = selectedItems.map((item) {
                  return {
                    'item_id': item['id'].toString(),
                    'quantity': _quantity(item),
                  };
                }).toList();

                debugPrint(
                  'PHUTHI: Submitting equipment enquiry...',
                );
                debugPrint(
                  'PHUTHI ENQUIRY ITEMS: $enquiryItems',
                );

                final result = await _supabase.rpc(
                  'submit_booking_enquiry',
                  params: {
                    'p_event_date':
                        eventDate!.toUtc().toIso8601String(),
                    'p_return_at':
                        returnAt!.toUtc().toIso8601String(),
                    'p_event_address':
                        addressController.text.trim(),
                    'p_notes':
                        notesController.text.trim().isEmpty
                            ? null
                            : notesController.text.trim(),
                    'p_items': enquiryItems,
                  },
                );

                debugPrint('PHUTHI ENQUIRY RESULT: $result');

                if (result is! Map) {
                  throw Exception(
                    'Unexpected enquiry response from server.',
                  );
                }

                final response =
                    Map<String, dynamic>.from(result);

                if (response['success'] != true) {
                  throw Exception(
                    response['message']?.toString() ??
                        'Your enquiry could not be submitted.',
                  );
                }

                final reference =
                    response['enquiry_id']?.toString() ?? '';

                if (reference.isEmpty) {
                  throw Exception(
                    'The server did not return an enquiry reference.',
                  );
                }

                if (!mounted || !sheetContext.mounted) return;

                setState(() {
                  _cart.clear();
                });

                setSheetState(() {
                  isSubmitting = false;
                  enquirySubmitted = true;
                  bookingReference = reference;
                  submitError = null;
                  availabilityIssue = false;
                });

                debugPrint(
                  'PHUTHI: ENQUIRY SUCCESS: $reference',
                );
              } catch (error, stackTrace) {
                debugPrint('PHUTHI ENQUIRY ERROR: $error');
                debugPrint('PHUTHI ENQUIRY STACK: $stackTrace');

                if (!mounted || !sheetContext.mounted) return;

                setSheetState(() {
                  isSubmitting = false;
                  submitError = error
                      .toString()
                      .replaceFirst('Exception: ', '');
                });
              }
            }

            // ------------------------------------------------
            // SUCCESS SCREEN
            // ------------------------------------------------

            if (bookingSubmitted || enquirySubmitted) {
              return SafeArea(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight:
                        MediaQuery.of(sheetContext).size.height * 0.75,
                  ),
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        24, 20, 24, 24,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            height: 72,
                            width: 72,
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(
                                alpha: 0.12,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                              size: 54,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            enquirySubmitted
                                ? 'Enquiry submitted successfully!'
                                : 'Booking submitted successfully!',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            enquirySubmitted
                                ? 'Your equipment enquiry has been sent '
                                    'to PHUTHI. Our administrator will '
                                    'review your request and respond.'
                                : 'Your booking request has been received '
                                    'by PHUTHI. It is now waiting for '
                                    'administrator approval.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(
                                alpha: 0.08,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.green.withValues(
                                  alpha: 0.3,
                                ),
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  enquirySubmitted
                                      ? 'YOUR ENQUIRY REFERENCE'
                                      : 'YOUR BOOKING REFERENCE',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                SelectableText(
                                  bookingReference ?? '',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  enquirySubmitted
                                      ? 'This number identifies your enquiry. '
                                          'Keep it safe and quote it when '
                                          'contacting PHUTHI about your request.'
                                      : 'This number identifies your booking '
                                          'request. Keep it safe and quote it '
                                          'when contacting PHUTHI about this booking.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.grey.shade800,
                                    fontSize: 12,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryBlue,
                                foregroundColor: AppColors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'DONE',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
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

            // ------------------------------------------------
            // BOOKING FORM
            // ------------------------------------------------

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  MediaQuery.of(sheetContext).viewInsets.bottom + 20,
                ),
                child: SizedBox(
                  height: MediaQuery.of(sheetContext).size.height * 0.82,
                  child: Form(
                    key: formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Complete your booking',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: isSubmitting
                                  ? null
                                  : () => Navigator.pop(sheetContext),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        const Divider(),
                        const Text(
                          'Selected equipment',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView(
                            children: [
                              ...selectedItems.map((item) {
                                final quantity = _quantity(item);
                                final imageUrl = _imageUrl(item);
                                final itemName =
                                    item['name']?.toString() ?? 'Equipment';

                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: GestureDetector(
                                    onTap: imageUrl.isNotEmpty
                                        ? () => _showImagePreview(
                                              imageUrl,
                                              itemName,
                                            )
                                        : null,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: SizedBox(
                                        width: 62,
                                        height: 62,
                                        child: imageUrl.isNotEmpty
                                            ? Image.network(
                                                imageUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (
                                                  context,
                                                  error,
                                                  stackTrace,
                                                ) {
                                                  return _imagePlaceholder();
                                                },
                                              )
                                            : _imagePlaceholder(),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    itemName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '$quantity × '
                                    '${_formatPrice(_price(item))}',
                                  ),
                                  trailing: Text(
                                    _formatPrice(
                                      quantity * _price(item),
                                    ),
                                    style: const TextStyle(
                                      color: AppColors.primaryBlue,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                );
                              }),
                              const Divider(),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  Icons.event,
                                  color: AppColors.primaryBlue,
                                ),
                                title: const Text(
                                  'Event date and time *',
                                ),
                                subtitle: Text(
                                  _formatDateTime(eventDate),
                                ),
                                onTap: isSubmitting
                                    ? null
                                    : () async {
                                        final selected =
                                            await _pickDateTime(
                                          sheetContext,
                                          initialDate: eventDate,
                                        );

                                        if (selected != null &&
                                            sheetContext.mounted) {
                                          setSheetState(() {
                                            eventDate = selected;
                                            dateError = null;

                                            if (returnAt != null &&
                                                !returnAt!.isAfter(selected)) {
                                              returnAt = null;
                                            }
                                          });
                                        }
                                      },
                              ),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  Icons.assignment_return_outlined,
                                  color: AppColors.primaryBlue,
                                ),
                                title: const Text(
                                  'Return date and time *',
                                ),
                                subtitle: Text(
                                  _formatDateTime(returnAt),
                                ),
                                onTap: isSubmitting
                                    ? null
                                    : () async {
                                        if (eventDate == null) {
                                          setSheetState(() {
                                            dateError =
                                                'Please select the event date first.';
                                          });
                                          return;
                                        }

                                        final selected =
                                            await _pickDateTime(
                                          sheetContext,
                                          initialDate: returnAt ??
                                              eventDate!.add(
                                                const Duration(hours: 8),
                                              ),
                                          firstDate: DateTime(
                                            eventDate!.year,
                                            eventDate!.month,
                                            eventDate!.day,
                                          ),
                                        );

                                        if (selected != null &&
                                            sheetContext.mounted) {
                                          setSheetState(() {
                                            returnAt = selected;
                                            dateError = null;
                                          });
                                        }
                                      },
                              ),
                              if (dateError != null)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 12,
                                    right: 12,
                                    bottom: 10,
                                  ),
                                  child: Text(
                                    dateError!,
                                    style: const TextStyle(
                                      color: AppColors.primaryRed,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: addressController,
                                enabled: !isSubmitting,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: const InputDecoration(
                                  labelText: 'Event address *',
                                  hintText: 'Enter the delivery address',
                                  prefixIcon: Icon(
                                    Icons.location_on_outlined,
                                  ),
                                  border: OutlineInputBorder(),
                                ),
                                validator: (value) {
                                  if (value == null ||
                                      value.trim().isEmpty) {
                                    return 'Please enter your event address.';
                                  }

                                  if (value.trim().length < 5) {
                                    return 'Please enter a complete event address.';
                                  }

                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: notesController,
                                enabled: !isSubmitting,
                                maxLines: 2,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: const InputDecoration(
                                  labelText:
                                      'Additional notes (optional)',
                                  hintText:
                                      'Any special instructions?',
                                  prefixIcon: Icon(Icons.notes),
                                  border: OutlineInputBorder(),
                                ),
                              ),

                              // BOOKING ERROR
                              if (submitError != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: availabilityIssue
                                          ? Colors.orange.withValues(
                                              alpha: 0.09,
                                            )
                                          : AppColors.primaryRed.withValues(
                                              alpha: 0.08,
                                            ),
                                      borderRadius:
                                          BorderRadius.circular(12),
                                      border: Border.all(
                                        color: availabilityIssue
                                            ? Colors.orange.shade700
                                                .withValues(alpha: 0.4)
                                            : AppColors.primaryRed
                                                .withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          availabilityIssue
                                              ? Icons.info_outline
                                              : Icons.error_outline,
                                          color: availabilityIssue
                                              ? Colors.orange.shade800
                                              : AppColors.primaryRed,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            submitError!,
                                            style: TextStyle(
                                              color: availabilityIssue
                                                  ? Colors.orange.shade900
                                                  : AppColors.primaryRed,
                                              fontSize: 13,
                                              height: 1.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                              // SEND ENQUIRY OPTION
                              if (availabilityIssue)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 12,
                                    bottom: 12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const Text(
                                        'Would you still like PHUTHI '
                                        'to consider your request? '
                                        'Send an enquiry to the administrator.',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: AppColors.primaryBlue,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      SizedBox(
                                        height: 50,
                                        child: OutlinedButton.icon(
                                          onPressed: isSubmitting
                                              ? null
                                              : submitEnquiry,
                                          icon: const Icon(
                                            Icons.mark_email_unread_outlined,
                                          ),
                                          label: const Text(
                                            'SEND ENQUIRY INSTEAD',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                AppColors.primaryBlue,
                                            side: const BorderSide(
                                              color: AppColors.primaryBlue,
                                              width: 1.5,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Estimated total',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              _formatPrice(_cartTotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 19,
                                color: AppColors.primaryRed,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 52,
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed:
                                isSubmitting ? null : submitBooking,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: AppColors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: isSubmitting
                                ? const Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        height: 21,
                                        width: 21,
                                        child:
                                            CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.white,
                                        ),
                                      ),
                                      SizedBox(width: 12),
                                      Text('SUBMITTING...'),
                                    ],
                                  )
                                : const Text(
                                    'SUBMIT BOOKING REQUEST',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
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
          },
        );
      },
    ).whenComplete(() {
      addressController.dispose();
      notesController.dispose();
    });
  }

  // ----------------------------------------------------------
  // EQUIPMENT CARD
  // ----------------------------------------------------------

  Widget _buildEquipmentCard(Map<String, dynamic> item) {
    final name = item['name']?.toString() ?? 'Equipment';
    final description = item['description']?.toString() ?? '';
    final category = item['category']?.toString() ?? '';
    final imageUrl = _imageUrl(item);
    final quantity = _quantity(item);

    return Card(
      elevation: 2,
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: GestureDetector(
              onTap: imageUrl.isNotEmpty
                  ? () => _showImagePreview(imageUrl, name)
                  : null,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  imageUrl.isNotEmpty
                      ? Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;

                            return const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primaryBlue,
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            debugPrint(
                              'PHUTHI IMAGE ERROR for $name: $error',
                            );
                            debugPrint(
                              'PHUTHI IMAGE URL: $imageUrl',
                            );
                            return _imagePlaceholder();
                          },
                        )
                      : _imagePlaceholder(),
                  if (imageUrl.isNotEmpty)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.zoom_in,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: AppColors.primaryBlue,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              _categoryLabel(category),
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          if (description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Text(
              _formatPrice(_price(item)),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.primaryRed,
                fontSize: 15,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: quantity > 0
                      ? () => _changeQuantity(item, -1)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                  color: AppColors.primaryBlue,
                ),
                Text(
                  '$quantity',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                IconButton(
                  onPressed: () => _changeQuantity(item, 1),
                  icon: const Icon(Icons.add_circle_outline),
                  color: AppColors.primaryBlue,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // MAIN SCREEN
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Equipment Catalogue',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.white,
          ),
        ),
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.white,
        centerTitle: true,
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                tooltip: 'View selection',
                onPressed: _cartCount > 0 ? _showCart : null,
                icon: const Icon(
                  Icons.shopping_cart_outlined,
                ),
              ),
              if (_cartCount > 0)
                Positioned(
                  right: 4,
                  top: 5,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: const BoxDecoration(
                      color: AppColors.primaryRed,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$_cartCount',
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 60,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              children: _categories.map((category) {
                final selected =
                    _selectedCategory == category['id'];

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(category['label']!),
                    selected: selected,
                    selectedColor: AppColors.primaryBlue,
                    backgroundColor: AppColors.white,
                    labelStyle: TextStyle(
                      color: selected
                          ? AppColors.white
                          : AppColors.primaryBlue,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedCategory = category['id']!;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryBlue,
                    ),
                  )
                : _loadError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 48,
                                color: AppColors.primaryRed,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Could not load equipment.',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _loadError!,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: () {
                                  setState(() {
                                    _isLoading = true;
                                  });
                                  _loadItems();
                                },
                                child: const Text('Try again'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _filteredItems.isEmpty
                        ? Center(
                            child: Text(
                              _items.isEmpty
                                  ? 'No equipment is currently available.'
                                  : 'No equipment found in this category.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 15,
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadItems,
                            color: AppColors.primaryBlue,
                            child: GridView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: _filteredItems.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 0.62,
                              ),
                              itemBuilder: (context, index) {
                                return _buildEquipmentCard(
                                  _filteredItems[index],
                                );
                              },
                            ),
                          ),
          ),
          if (_cartCount > 0)
            SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                    16, 10, 16, 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$_cartCount item(s) selected',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                            Text(
                              _formatPrice(_cartTotal),
                              style: const TextStyle(
                                color: AppColors.primaryRed,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: _showCart,
                            icon: const Icon(
                              Icons.shopping_cart_checkout,
                              size: 18,
                            ),
                            label: const Text(
                              'View selection',
                              textAlign: TextAlign.center,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: AppColors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
