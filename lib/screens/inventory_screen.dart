
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const String _bucket = 'product-images';

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  void _logError(String operation, Object error, StackTrace stackTrace) {
    debugPrint('\n========== PHUTHI INVENTORY ERROR ==========');
    debugPrint('Operation: $operation');
    debugPrint('Error type: ${error.runtimeType}');
    debugPrint('Error details: $error');
    debugPrintStack(stackTrace: stackTrace);
    debugPrint('========== END PHUTHI INVENTORY ERROR =========\n');
  }

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final response = await _supabase
          .from('items')
          .select()
          .order('created_at', ascending: false);

      if (!mounted) return;

      setState(() {
        _items = List<Map<String, dynamic>>.from(response);
        _loading = false;
      });
    } catch (error, stackTrace) {
      _logError('Loading inventory', error, stackTrace);

      if (!mounted) return;

      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  String _imageUrl(String? imagePath) {
    if (imagePath == null || imagePath.isEmpty) return '';

    if (imagePath.startsWith('http://') ||
        imagePath.startsWith('https://')) {
      return imagePath;
    }

    var path = imagePath;

    if (path.startsWith('/')) {
      path = path.substring(1);
    }

    if (path.startsWith('product-images/')) {
      path = path.substring('product-images/'.length);
    }

    return _supabase.storage.from(_bucket).getPublicUrl(path);
  }

  Future<void> _openItemForm({Map<String, dynamic>? item}) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _ItemFormDialog(
        item: item,
        supabase: _supabase,
        bucket: _bucket,
      ),
    );

    if (result == true && mounted) {
      await _loadItems();
    }
  }

  // Permanently delete equipment when possible.
  // If booking history references the equipment, archive it instead.
  Future<void> _deleteItem(Map<String, dynamic> item) async {
    final itemName = item['name']?.toString() ?? 'this equipment';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete equipment?'),
        content: Text(
          'Are you sure you want to delete "$itemName"?\n\n'
          'If previous bookings reference this equipment, '
          'it will be archived instead to preserve booking history.',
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      var message = 'Equipment permanently deleted.';

      try {
        // Returning the deleted row lets us detect an RLS-filtered
        // deletion that otherwise might appear to succeed.
        final deletedRows = await _supabase
            .from('items')
            .delete()
            .eq('id', item['id'])
            .select('id');

        if (deletedRows.isEmpty) {
          throw Exception(
            'No equipment was deleted. Check that your account '
            'has permission to delete inventory items.',
          );
        }
      } on PostgrestException catch (error) {
        if (error.code != '23503') {
          rethrow;
        }

        // PostgreSQL foreign-key violation:
        // historical booking records reference this item.
        await _supabase
            .from('items')
            .update({'is_active': false})
            .eq('id', item['id']);

        message =
            'Equipment archived because previous bookings reference it.';
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );

      await _loadItems();
    } catch (error, stackTrace) {
      _logError('Deleting or archiving equipment', error, stackTrace);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not delete equipment: $error'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory Management'),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryRed,
        foregroundColor: Colors.white,
        onPressed: () => _openItemForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Equipment'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadItems,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? _ErrorView(
                      message: _error!,
                      onRetry: _loadItems,
                    )
                  : _items.isEmpty
                      ? _EmptyInventory(
                          onAdd: () => _openItemForm(),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(
                            16,
                            20,
                            16,
                            100,
                          ),
                          children: [
                            const Text(
                              'Your Equipment',
                              style: AppTextStyles.heading,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${_items.length} equipment item(s) registered',
                              style: AppTextStyles.caption,
                            ),
                            const SizedBox(height: 20),
                            ..._items.map((item) {
                              return _InventoryCard(
                                item: item,
                                imageUrl: _imageUrl(
                                  item['image_url']?.toString(),
                                ),
                                onEdit: () => _openItemForm(item: item),
                                onDelete: () => _deleteItem(item),
                              );
                            }),
                          ],
                        ),
        ),
      ),
    );
  }
}

class _InventoryCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final String imageUrl;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _InventoryCard({
    required this.item,
    required this.imageUrl,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final stock = item['stock_quantity'] ?? 0;
    final total = item['total_quantity'] ?? stock;
    final price = item['price'] ?? 0;
    final isActive = item['is_active'] == true;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 95,
                height: 100,
                child: imageUrl.isEmpty
                    ? _imagePlaceholder()
                    : Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _imagePlaceholder(),
                      ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name']?.toString() ?? 'Unnamed item',
                    style: const TextStyle(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    (item['category'] ?? '').toString().toUpperCase(),
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 6),
                  Text('Price: R $price'),
                  Text('Available stock: $stock'),
                  Text('Total equipment: $total'),
                  const SizedBox(height: 4),
                  Text(
                    isActive ? 'Active' : 'Archived',
                    style: TextStyle(
                      color: isActive
                          ? Colors.green.shade700
                          : AppColors.primaryRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Edit equipment',
                        onPressed: onEdit,
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete equipment',
                        onPressed: onDelete,
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.primaryRed,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: const Color(0xFFEAF0F7),
      child: const Icon(
        Icons.image_outlined,
        size: 38,
        color: AppColors.primaryBlue,
      ),
    );
  }
}

class _ItemFormDialog extends StatefulWidget {
  final Map<String, dynamic>? item;
  final SupabaseClient supabase;
  final String bucket;

  const _ItemFormDialog({
    required this.item,
    required this.supabase,
    required this.bucket,
  });

  @override
  State<_ItemFormDialog> createState() => _ItemFormDialogState();
}

class _ItemFormDialogState extends State<_ItemFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _stockController;

  late String _category;
  late String _gender;
  late bool _isActive;

  XFile? _selectedImage;
  Uint8List? _imageBytes;
  bool _saving = false;
  bool _removeExistingImage = false;

  bool get _isEditing => widget.item != null;

  @override
  void initState() {
    super.initState();

    final item = widget.item;

    _nameController = TextEditingController(
      text: item?['name']?.toString() ?? '',
    );

    _descriptionController = TextEditingController(
      text: item?['description']?.toString() ?? '',
    );

    _priceController = TextEditingController(
      text: item?['price']?.toString() ?? '',
    );

    _stockController = TextEditingController(
      text: item?['stock_quantity']?.toString() ?? '0',
    );

    _category = item?['category']?.toString() ?? 'tent';
    _gender = item?['gender']?.toString() ?? 'unisex';
    _isActive = item?['is_active'] as bool? ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (bytes.length > 5 * 1024 * 1024) {
        _showMessage('Please select an image smaller than 5 MB.');
        return;
      }

      final extension = image.name.split('.').last.toLowerCase();

      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        _showMessage('Please select a JPG, PNG or WebP image.');
        return;
      }

      if (!mounted) return;

      setState(() {
        _selectedImage = image;
        _imageBytes = bytes;
        _removeExistingImage = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Image selection error: $error');
      debugPrintStack(stackTrace: stackTrace);
      _showMessage('Could not select image: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _storageFolder() {
    switch (_category) {
      case 'tent':
        return 'tents';
      case 'toilet':
        return 'toilets';
      case 'chair':
        return 'chairs';
      default:
        return 'extras';
    }
  }

  String _contentType(String filename) {
    final extension = filename.split('.').last.toLowerCase();

    switch (extension) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  Future<String?> _uploadImage() async {
    if (_selectedImage == null || _imageBytes == null) {
      return null;
    }

    final extension =
        _selectedImage!.name.split('.').last.toLowerCase();

    final safeName = DateTime.now().microsecondsSinceEpoch;
    final path = '${_storageFolder()}/item_$safeName.$extension';

    await widget.supabase.storage.from(widget.bucket).uploadBinary(
      path,
      _imageBytes!,
      fileOptions: FileOptions(
        contentType: _contentType(_selectedImage!.name),
        upsert: false,
      ),
    );

    return path;
  }

  Future<void> _saveItem() async {
    if (!_formKey.currentState!.validate()) return;

    final enteredStock = int.tryParse(_stockController.text.trim());
    final enteredPrice = double.tryParse(_priceController.text.trim());

    if (enteredStock == null || enteredPrice == null) {
      _showMessage('Please enter valid stock and price values.');
      return;
    }

    setState(() => _saving = true);

    String? newImagePath;
    var currentOperation = 'Preparing equipment details';

    try {
      final oldImagePath =
          widget.item?['image_url']?.toString() ?? '';

      if (_selectedImage != null) {
        currentOperation = 'Uploading equipment image';
        newImagePath = await _uploadImage();
      }

      String? imagePath;

      if (newImagePath != null) {
        imagePath = newImagePath;
      } else if (_removeExistingImage) {
        imagePath = null;
      } else {
        imagePath = oldImagePath.isEmpty ? null : oldImagePath;
      }

      final data = <String, dynamic>{
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'category': _category,
        'gender': _gender,
        'price': enteredPrice,
        'stock_quantity': enteredStock,
        'image_url': imagePath,
        'is_active': _isActive,
      };

      if (_isEditing) {
        // Preserve units currently away on dispatched bookings.
        final oldStock =
            (widget.item!['stock_quantity'] as num?)?.toInt() ?? 0;

        final oldTotal =
            (widget.item!['total_quantity'] as num?)?.toInt() ??
                oldStock;

        final outstanding = oldTotal - oldStock;

        if (outstanding < 0) {
          throw Exception(
            'Inventory data is inconsistent: available stock '
            'is greater than total equipment. Please check the '
            'items table before editing this item.',
          );
        }

        final newTotal = enteredStock + outstanding;

        data['total_quantity'] = newTotal;

        currentOperation = 'Updating equipment row in public.items';

        await widget.supabase
            .from('items')
            .update(data)
            .eq('id', widget.item!['id']);
      } else {
        // Newly registered equipment is all physically available.
        data['total_quantity'] = enteredStock;

        currentOperation = 'Inserting equipment row into public.items';

        await widget.supabase.from('items').insert(data);
      }

      // Remove the old image only after the database update succeeds.
      if (newImagePath != null &&
          oldImagePath.isNotEmpty &&
          !oldImagePath.startsWith('http://') &&
          !oldImagePath.startsWith('https://')) {
        try {
          await widget.supabase.storage
              .from(widget.bucket)
              .remove([oldImagePath]);
        } catch (error) {
          debugPrint('Could not remove previous image: $error');
        }
      }

      if (_removeExistingImage &&
          oldImagePath.isNotEmpty &&
          !oldImagePath.startsWith('http://') &&
          !oldImagePath.startsWith('https://')) {
        try {
          await widget.supabase.storage
              .from(widget.bucket)
              .remove([oldImagePath]);
        } catch (error) {
          debugPrint('Could not remove previous image: $error');
        }
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (error, stackTrace) {
      debugPrint('\n========== PHUTHI INVENTORY ERROR ==========');
      debugPrint('Operation: $currentOperation');
      debugPrint('Error type: ${error.runtimeType}');
      debugPrint('Error details: $error');
      debugPrintStack(stackTrace: stackTrace);
      debugPrint('========== END PHUTHI INVENTORY ERROR =========\n');

      // Clean up an uploaded image if the database save failed.
      if (newImagePath != null) {
        try {
          await widget.supabase.storage
              .from(widget.bucket)
              .remove([newImagePath]);
        } catch (_) {}
      }

      if (!mounted) return;

      setState(() => _saving = false);
      _showMessage('Could not save equipment: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingPath =
        widget.item?['image_url']?.toString() ?? '';

    final existingUrl = existingPath.isEmpty || _removeExistingImage
        ? ''
        : existingPath.startsWith('http://') ||
                existingPath.startsWith('https://')
            ? existingPath
            : widget.supabase.storage
                .from(widget.bucket)
                .getPublicUrl(existingPath);

    return AlertDialog(
      title: Text(_isEditing ? 'Edit Equipment' : 'Add Equipment'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 150,
                          height: 125,
                          child: _imageBytes != null
                              ? Image.memory(
                                  _imageBytes!,
                                  fit: BoxFit.cover,
                                )
                              : existingUrl.isNotEmpty
                                  ? Image.network(
                                      existingUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          _imagePlaceholder(),
                                    )
                                  : _imagePlaceholder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _pickImage,
                        icon: const Icon(
                          Icons.photo_library_outlined,
                        ),
                        label: const Text('Choose Picture'),
                      ),
                      if (existingPath.isNotEmpty &&
                          !_removeExistingImage)
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () {
                                  setState(() {
                                    _removeExistingImage = true;
                                    _selectedImage = null;
                                    _imageBytes = null;
                                  });
                                },
                          child: const Text(
                            'Remove current picture',
                            style: TextStyle(
                              color: AppColors.primaryRed,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _field(
                  controller: _nameController,
                  label: 'Equipment name',
                  requiredField: true,
                ),
                const SizedBox(height: 12),
                _field(
                  controller: _descriptionController,
                  label: 'Description',
                  maxLines: 3,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'tent',
                      child: Text('Tents'),
                    ),
                    DropdownMenuItem(
                      value: 'toilet',
                      child: Text('Toilets'),
                    ),
                    DropdownMenuItem(
                      value: 'chair',
                      child: Text('Chairs'),
                    ),
                    DropdownMenuItem(
                      value: 'extra',
                      child: Text('Extras'),
                    ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _category = value);
                          }
                        },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _gender,
                  decoration: const InputDecoration(
                    labelText: 'Toilet gender / equipment type',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'unisex',
                      child: Text('Unisex / Not applicable'),
                    ),
                    DropdownMenuItem(
                      value: 'male',
                      child: Text('Male'),
                    ),
                    DropdownMenuItem(
                      value: 'female',
                      child: Text('Female'),
                    ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _gender = value);
                          }
                        },
                ),
                const SizedBox(height: 12),
                _field(
                  controller: _priceController,
                  label: 'Price (R)',
                  requiredField: true,
                  numeric: true,
                ),
                const SizedBox(height: 12),
                _field(
                  controller: _stockController,
                  label: 'Available stock quantity',
                  requiredField: true,
                  numeric: true,
                  integerOnly: true,
                ),
                const SizedBox(height: 6),
                Text(
                  _isEditing
                      ? 'When editing, equipment currently out on hire '
                          'will be preserved in the total quantity.'
                      : 'New equipment starts with all units available.',
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Available to customers'),
                  activeThumbColor: AppColors.primaryBlue,
                  value: _isActive,
                  onChanged: _saving
                      ? null
                      : (value) {
                          setState(() => _isActive = value);
                        },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
          ),
          onPressed: _saving ? null : _saveItem,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  _isEditing ? 'Save Changes' : 'Add Equipment',
                ),
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    bool requiredField = false,
    bool numeric = false,
    bool integerOnly = false,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        if (requiredField &&
            (value == null || value.trim().isEmpty)) {
          return 'This field is required.';
        }

        if (numeric && value != null && value.trim().isNotEmpty) {
          final number = integerOnly
              ? int.tryParse(value.trim())
              : double.tryParse(value.trim());

          if (number == null || number < 0) {
            return 'Enter a valid non-negative number.';
          }
        }

        return null;
      },
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: const Color(0xFFEAF0F7),
      child: const Icon(
        Icons.add_photo_alternate_outlined,
        color: AppColors.primaryBlue,
        size: 45,
      ),
    );
  }
}

class _EmptyInventory extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyInventory({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.inventory_2_outlined,
              size: 65,
              color: AppColors.primaryBlue,
            ),
            const SizedBox(height: 15),
            const Text(
              'Your inventory is empty',
              style: AppTextStyles.heading,
            ),
            const SizedBox(height: 8),
            const Text(
              'Start by adding your first tent, toilet, chair or extra equipment.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body,
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add First Equipment'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: AppColors.primaryRed,
              size: 45,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load inventory',
              style: AppTextStyles.subheading,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
