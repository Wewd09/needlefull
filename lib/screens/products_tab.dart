import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/garment_product.dart';
import '../services/product_service.dart';
import '../widgets/ui_bits.dart';

/// Garments & products catalog tab.
///
/// Admins can post, edit, and delete garments with images and details.
/// Customers have read-only access to browse posted products.
class ProductsTab extends StatefulWidget {
  final bool isAdmin;
  final ProductBackend? productBackend;
  final Future<String?> Function()? onPickImageBase64;

  const ProductsTab({
    super.key,
    this.isAdmin = false,
    this.productBackend,
    this.onPickImageBase64,
  });

  @override
  State<ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<ProductsTab> {
  final _searchCtrl = TextEditingController();
  String _selectedCategory = 'All';

  static const _categories = [
    'All',
    'Suits',
    'Dresses',
    'Shirts',
    'Alterations',
    'Custom',
  ];

  ProductBackend get _backend =>
      widget.productBackend ?? FirebaseProductBackend.instance;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCreateSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _ProductFormSheet(
        onPickImageBase64: widget.onPickImageBase64,
        onSave: ({
          required String name,
          required String category,
          required double price,
          required String description,
          required String garmentInfo,
          required String imageBase64,
          required bool isAvailable,
        }) async {
          await _backend.createProduct(
            name: name,
            category: category,
            price: price,
            description: description,
            garmentInfo: garmentInfo,
            imageBase64: imageBase64,
            isAvailable: isAvailable,
          );
        },
      ),
    );
  }

  Future<void> _openEditSheet(GarmentProduct product) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _ProductFormSheet(
        existing: product,
        onPickImageBase64: widget.onPickImageBase64,
        onSave: ({
          required String name,
          required String category,
          required double price,
          required String description,
          required String garmentInfo,
          required String imageBase64,
          required bool isAvailable,
        }) async {
          await _backend.updateProduct(
            product,
            name: name,
            category: category,
            price: price,
            description: description,
            garmentInfo: garmentInfo,
            imageBase64: imageBase64,
            isAvailable: isAvailable,
          );
        },
        onDelete: () => _confirmDelete(product),
      ),
    );
  }

  Future<void> _confirmDelete(GarmentProduct product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete product'),
        content: Text('Remove "${product.name}" from the catalog?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogCtx).colorScheme.error,
              foregroundColor: Theme.of(dialogCtx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _backend.deleteProduct(product.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete product: $e')),
      );
    }
  }

  void _openDetailSheet(GarmentProduct product) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _ProductDetailSheet(product: product),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _searchCtrl.text.trim().toLowerCase();

    return StreamBuilder<List<GarmentProduct>>(
      stream: _backend.watchProducts(),
      builder: (context, snapshot) {
        final products = snapshot.data ?? const <GarmentProduct>[];
        final filtered = products.where((p) {
          if (_selectedCategory != 'All' &&
              p.category.toLowerCase() != _selectedCategory.toLowerCase()) {
            return false;
          }
          if (query.isEmpty) return true;
          return p.name.toLowerCase().contains(query) ||
              p.category.toLowerCase().contains(query) ||
              p.description.toLowerCase().contains(query) ||
              p.garmentInfo.toLowerCase().contains(query);
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Garments & Products',
                        style: theme.textTheme.titleLarge,
                      ),
                      Text(
                        widget.isAdmin
                            ? 'Post and manage garments for customers.'
                            : 'Browse bespoke garments and tailoring products.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (widget.isAdmin)
                  FilledButton.icon(
                    key: const ValueKey('add-product-button'),
                    onPressed: _openCreateSheet,
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                    label: const Text('Post garment'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search garments, fabrics, or descriptions',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = _categories[index];
                  return ChoiceChip(
                    label: Text(cat),
                    selected: _selectedCategory == cat,
                    onSelected: (_) =>
                        setState(() => _selectedCategory = cat),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Could not load products.\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.storefront_outlined,
                        size: 40,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        products.isEmpty
                            ? 'No garments posted yet'
                            : 'No matching garments',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.isAdmin && products.isEmpty
                            ? 'Tap "Post garment" to showcase a product to customers.'
                            : 'Check back soon for new garments.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final product in filtered)
                _ProductCard(
                  product: product,
                  isAdmin: widget.isAdmin,
                  onTap: () => _openDetailSheet(product),
                  onEdit: widget.isAdmin ? () => _openEditSheet(product) : null,
                  onDelete:
                      widget.isAdmin ? () => _confirmDelete(product) : null,
                ),
          ],
        );
      },
    );
  }
}

class _ProductCard extends StatelessWidget {
  final GarmentProduct product;
  final bool isAdmin;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _ProductCard({
    required this.product,
    required this.isAdmin,
    required this.onTap,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (product.hasImage)
              _ProductImage(base64Data: product.imageBase64, height: 180)
            else
              Container(
                height: 120,
                width: double.infinity,
                color: theme.colorScheme.surfaceContainerHighest,
                child: Icon(
                  Icons.checkroom_outlined,
                  size: 44,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TagChip(product.category),
                      const SizedBox(width: 8),
                      TagChip(
                        product.isAvailable ? 'Available' : 'Unavailable',
                        filled: product.isAvailable,
                      ),
                      const Spacer(),
                      Text(
                        '₱${product.price.toStringAsFixed(2)}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      if (isAdmin)
                        PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'edit') onEdit?.call();
                            if (v == 'delete') onDelete?.call();
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(
                                'Delete',
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    product.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (product.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      product.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  if (product.garmentInfo.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      product.garmentInfo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductDetailSheet extends StatelessWidget {
  final GarmentProduct product;

  const _ProductDetailSheet({required this.product});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) {
        return ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    product.name,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (product.hasImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _ProductImage(
                  base64Data: product.imageBase64,
                  height: 240,
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                TagChip(product.category),
                const SizedBox(width: 8),
                TagChip(
                  product.isAvailable ? 'Available' : 'Unavailable',
                  filled: product.isAvailable,
                ),
                const Spacer(),
                Text(
                  '₱${product.price.toStringAsFixed(2)}',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const SectionLabel('Description'),
            Text(
              product.description.isNotEmpty
                  ? product.description
                  : 'No description provided.',
              style: theme.textTheme.bodyMedium,
            ),
            if (product.garmentInfo.isNotEmpty) ...[
              const SizedBox(height: 16),
              const SectionLabel('Garment information'),
              Text(product.garmentInfo, style: theme.textTheme.bodyMedium),
            ],
          ],
        );
      },
    );
  }
}

typedef _SaveProductCallback = Future<void> Function({
  required String name,
  required String category,
  required double price,
  required String description,
  required String garmentInfo,
  required String imageBase64,
  required bool isAvailable,
});

class _ProductFormSheet extends StatefulWidget {
  final GarmentProduct? existing;
  final _SaveProductCallback onSave;
  final Future<void> Function()? onDelete;
  final Future<String?> Function()? onPickImageBase64;

  const _ProductFormSheet({
    this.existing,
    required this.onSave,
    this.onDelete,
    this.onPickImageBase64,
  });

  @override
  State<_ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends State<_ProductFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _infoCtrl;
  late String _category;
  late String _imageBase64;
  late bool _isAvailable;
  bool _saving = false;
  String? _error;

  static const _categories = [
    'Suits',
    'Dresses',
    'Shirts',
    'Alterations',
    'Custom',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _priceCtrl = TextEditingController(
      text: e != null ? e.price.toStringAsFixed(2) : '',
    );
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _infoCtrl = TextEditingController(text: e?.garmentInfo ?? '');
    _category = (e != null && _categories.contains(e.category))
        ? e.category
        : 'Custom';
    _imageBase64 = e?.imageBase64 ?? '';
    _isAvailable = e?.isAvailable ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    _infoCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      String? encoded;
      if (widget.onPickImageBase64 != null) {
        encoded = await widget.onPickImageBase64!();
      } else {
        final source = await showModalBottomSheet<ImageSource>(
          context: context,
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from gallery'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Take a photo'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
                ),
              ],
            ),
          ),
        );
        if (source == null) return;
        final file = await ImagePicker().pickImage(
          source: source,
          maxWidth: 1024,
          imageQuality: 65,
        );
        if (file == null) return;
        final bytes = await file.readAsBytes();
        encoded = base64Encode(bytes);
      }

      if (encoded != null && encoded.isNotEmpty) {
        if (encoded.length > 700000) {
          throw const FormatException(
            'Image is too large. Choose a smaller image.',
          );
        }
        setState(() => _imageBase64 = encoded!);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not pick image: $e')),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.onSave(
        name: _nameCtrl.text.trim(),
        category: _category,
        price: double.parse(_priceCtrl.text.trim()),
        description: _descCtrl.text.trim(),
        garmentInfo: _infoCtrl.text.trim(),
        imageBase64: _imageBase64,
        isAvailable: _isAvailable,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.existing != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEditing ? 'Edit garment' : 'Post garment',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_imageBase64.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _ProductImage(base64Data: _imageBase64, height: 160),
                ),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                key: const ValueKey('product-upload-image-button'),
                onPressed: _pickImage,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(
                  _imageBase64.isEmpty
                      ? 'Upload garment image'
                      : 'Change garment image',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('product-name-field'),
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Garment / product name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter a garment name'
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final c in _categories)
                          DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey('product-price-field'),
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Price (₱)',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed < 0) {
                          return 'Enter valid price';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('product-description-field'),
                controller: _descCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Garment description',
                  hintText: 'Describe the style, fit, and occasion...',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Enter a description'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('product-info-field'),
                controller: _infoCtrl,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Garment info (fabric, sizes, lead time)',
                  hintText: 'e.g. 100% Linen • Custom measurements • 5-7 days',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Available for customers'),
                value: _isAvailable,
                onChanged: (v) => setState(() => _isAvailable = v),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('product-save-button'),
                onPressed: _saving ? null : _submit,
                child: Text(
                  _saving
                      ? 'Saving...'
                      : isEditing
                          ? 'Save changes'
                          : 'Post garment',
                ),
              ),
              if (isEditing && widget.onDelete != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: _saving
                      ? null
                      : () async {
                          Navigator.of(context).pop();
                          await widget.onDelete!();
                        },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete garment'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  final String base64Data;
  final double height;

  const _ProductImage({required this.base64Data, required this.height});

  @override
  Widget build(BuildContext context) {
    try {
      return Image.memory(
        base64Decode(base64Data),
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => SizedBox(
          height: height,
          child: const Center(child: Text('Garment image')),
        ),
      );
    } catch (_) {
      return SizedBox(
        height: height,
        child: const Center(child: Text('Garment image')),
      );
    }
  }
}
