import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:azanto_vendor/config/theme/app_colors.dart';
import 'package:azanto_vendor/core/network/api_exception.dart';
import 'package:azanto_vendor/features/menu_categories/presentation/controllers/category_controller.dart';
import 'package:azanto_vendor/features/menu_items/domain/food_item_model.dart';
import 'package:azanto_vendor/features/menu_items/domain/food_variant.dart';
import 'package:azanto_vendor/features/menu_items/presentation/controllers/menu_controller.dart';
import 'package:azanto_vendor/features/registration/presentation/widgets/image_picker_tile.dart';
import 'package:azanto_vendor/features/registration/presentation/widgets/labeled_text_field.dart';
import 'package:azanto_vendor/features/registration/presentation/widgets/segmented_toggle.dart';
import 'package:azanto_vendor/features/restaurant_profile/data/restaurant_repository.dart';
import 'package:azanto_vendor/features/restaurant_profile/presentation/controllers/restaurant_profile_controller.dart';

Future<void> showFoodItemFormSheet(
  BuildContext context, {
  FoodItemModel? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // On the root navigator so the sheet covers the floating bottom nav.
    useRootNavigator: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) => FoodItemFormSheet(existing: existing),
  );
}

class FoodItemFormSheet extends ConsumerStatefulWidget {
  const FoodItemFormSheet({super.key, this.existing});

  final FoodItemModel? existing;

  @override
  ConsumerState<FoodItemFormSheet> createState() => _FoodItemFormSheetState();
}

class _FoodItemFormSheetState extends ConsumerState<FoodItemFormSheet> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _description = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late final _price = TextEditingController(
    text: widget.existing != null
        ? widget.existing!.price.toStringAsFixed(0)
        : '',
  );
  late final _otherPrice = TextEditingController(
    text: widget.existing?.otherPrice.toString() ?? '',
  );
  late final _preparationTime = TextEditingController(
    text: widget.existing?.preparationTime ?? '',
  );
  late bool _isVeg = widget.existing?.isVeg ?? true;
  late bool _isAvailable = widget.existing?.isAvailable ?? true;
  late bool _isRecommended = widget.existing?.isRecommended ?? false;
  String? _categoryId;
  String _existingImageUrl = '';
  XFile? _pickedImage;
  bool _isSaving = false;

  final List<_VariantRow> _variants = [];

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  void _addVariant() {
    setState(() => _variants.add(_VariantRow()));
  }

  void _removeVariant(int index) {
    final removed = _variants.removeAt(index);
    setState(() {});
    // The removed row's fields are still on screen until this frame is built, so
    // their controllers are disposed afterwards, not inside setState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      removed.dispose();
    });
  }

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.existing?.categoryId;
    _existingImageUrl = widget.existing?.image ?? '';
    for (final v in widget.existing?.variants ?? const <FoodVariant>[]) {
      _variants.add(
        _VariantRow(
          id: v.id,
          name: v.name,
          price: v.price > 0 ? _fmt(v.price) : '',
          otherPrice: v.otherPrice > 0 ? _fmt(v.otherPrice) : '',
        ),
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _otherPrice.dispose();
    _preparationTime.dispose();
    for (final v in _variants) {
      v.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _showError('Item name is required.');
      return;
    }
    final variants = <FoodVariant>[];
    for (var i = 0; i < _variants.length; i++) {
      final row = _variants[i];
      final vName = row.name.text.trim();
      if (vName.isEmpty) continue;
      final vPrice = double.tryParse(row.price.text.trim());
      if (vPrice == null || vPrice <= 0) {
        _showError('Enter a price greater than 0 for variant ${i + 1} ($vName).');
        return;
      }
      final vOther = double.tryParse(row.otherPrice.text.trim()) ?? 0;
      variants.add(
        FoodVariant(id: row.id, name: vName, price: vPrice, otherPrice: vOther),
      );
    }
    final hasVariants = variants.isNotEmpty;
    final hadVariants = widget.existing?.variantsEnabled == true ||
        (widget.existing?.variants.isNotEmpty ?? false);

    final double price;
    if (hasVariants) {
      price = variants.map((v) => v.price).reduce((a, b) => a < b ? a : b);
    } else {
      final parsed = double.tryParse(_price.text.trim());
      if (parsed == null || parsed < 0) {
        _showError(
          _variants.isNotEmpty
              ? 'Give each variant a name, or enter an item price.'
              : 'Enter a valid price.',
        );
        return;
      }
      price = parsed;
    }
    final List<FoodVariant>? sendVariants = hasVariants
        ? variants
        : (hadVariants ? const <FoodVariant>[] : null);
    final bool? sendEnabled = hasVariants ? true : (hadVariants ? false : null);

    setState(() => _isSaving = true);
    try {
      var imageUrl = _existingImageUrl;
      if (_pickedImage != null) {
        imageUrl = await ref
            .read(restaurantRepositoryProvider)
            .uploadAttachment(_pickedImage!, folder: 'menu');
      }
      final foodType = _isVeg ? 'Veg' : 'Non-Veg';
      final otherPrice = double.tryParse(_otherPrice.text.trim()) ?? 0;

      final FoodItemModel saved;
      if (_isEditing) {
        saved = await ref
            .read(menuControllerProvider.notifier)
            .updateFood(
              widget.existing!.id,
              name: name,
              foodType: foodType,
              description: _description.text.trim(),
              price: price,
              otherPrice: otherPrice,
              image: imageUrl,
              categoryId: _categoryId ?? '',
              isAvailable: _isAvailable,
              isRecommended: _isRecommended,
              preparationTime: _preparationTime.text.trim(),
              variants: sendVariants,
              variantsEnabled: sendEnabled,
            );
      } else {
        saved = await ref
            .read(menuControllerProvider.notifier)
            .createFood(
              name: name,
              foodType: foodType,
              description: _description.text.trim(),
              price: price,
              otherPrice: otherPrice,
              image: imageUrl,
              categoryId: _categoryId,
              isAvailable: _isAvailable,
              isRecommended: _isRecommended,
              preparationTime: _preparationTime.text.trim(),
              variants: sendVariants,
              variantsEnabled: sendEnabled,
            );
      }
      if (mounted) {
        // The saved dish's own approvalStatus is the truth: the server sets it
        // from Business Settings → Vendor → "dish approval" (published as
        // restaurant.dishApprovalRequired), and only resubmits an edit when
        // a customer-facing field changed.
        final awaitingApproval = saved.isPending;
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              awaitingApproval
                  ? (_isEditing
                        ? 'Item updated — pending re-approval.'
                        : 'Item submitted for approval.')
                  : (_isEditing ? 'Item updated.' : 'Item saved.'),
            ),
          ),
        );
      }
    } catch (e) {
      _showError(
        apiErrorMessage(e, 'Something went wrong. Please try again.'),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final restaurant = ref.watch(restaurantProfileControllerProvider).value;
    final isPureVeg = restaurant?.pureVegRestaurant ?? false;
    if (isPureVeg) _isVeg = true;

    final categoriesAsync = ref.watch(categoryControllerProvider);
    final approvedCategories = (categoriesAsync.value ?? [])
        .where(
          (c) =>
              c.isApproved &&
              c.isActive &&
              (!isPureVeg || c.foodTypeScope == 'Veg'),
        )
        .toList();

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isEditing ? 'Edit Item' : 'Add Item',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                    color: Colors.black87,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.black87),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LabeledTextField(
              label: 'Item name',
              controller: _name,
              hint: 'e.g. Paneer Tikka',
              required: true,
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: 'Description',
              controller: _description,
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            const Text(
              'Item price',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            if (_variants.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.primaryTintStrong),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Customers will see the lowest variant price first.',
                        style: TextStyle(color: AppColors.primaryDark, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_variants.isEmpty)
              Row(
                children: [
                  Expanded(
                    child: LabeledTextField(
                      label: 'Price',
                      controller: _price,
                      required: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                      ],
                      prefixText: '₹ ',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LabeledTextField(
                      label: 'Strike price (optional)',
                      controller: _otherPrice,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                      ],
                      prefixText: '₹ ',
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 16),
            _buildVariantsSection(),
            const SizedBox(height: 16),
            const Text(
              'Food type',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedToggle<bool>(
              options: const [
                SegmentedOption(true, 'Veg'),
                SegmentedOption(false, 'Non-Veg'),
              ],
              value: _isVeg,
              onChanged: isPureVeg ? (_) {} : (v) => setState(() => _isVeg = v),
            ),
            if (isPureVeg) ...[
              const SizedBox(height: 6),
              const Text(
                'Your restaurant is pure veg — all items must be Veg.',
                style: TextStyle(fontSize: 11, color: Colors.black45),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Category (optional)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.black12),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String?>(
                  menuMaxHeight: MediaQuery.sizeOf(context).height * 0.45,
                  borderRadius: BorderRadius.circular(14),
                  isExpanded: true,
                  value: approvedCategories.any((c) => c.id == _categoryId)
                      ? _categoryId
                      : null,
                  hint: const Text('No category'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No category'),
                    ),
                    ...approvedCategories.map(
                      (c) => DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(c.name),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _categoryId = value),
                ),
              ),
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: 'Preparation time (mins)',
              controller: _preparationTime,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            ImagePickerTile(
              label: 'Item photo',
              image: _pickedImage,
              height: 120,
              onPick: () async {
                final file = await pickImageWithSourceSheet(context);
                if (file != null) setState(() => _pickedImage = file);
              },
              onRemove: () => setState(() {
                _pickedImage = null;
                _existingImageUrl = '';
              }),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Available for order',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                Switch(
                  value: _isAvailable,
                  activeThumbColor: AppColors.primary,
                  onChanged: (v) => setState(() => _isAvailable = v),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Mark as recommended',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                Switch(
                  value: _isRecommended,
                  activeThumbColor: AppColors.primary,
                  onChanged: (v) => setState(() => _isRecommended = v),
                ),
              ],
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _isEditing ? 'Save' : 'Create',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static final _decimalFormatter = FilteringTextInputFormatter.allow(
    RegExp(r'^\d*\.?\d*'),
  );
  static const _fieldScrollPadding = EdgeInsets.only(bottom: 120);

  Widget _buildVariantsSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Variants',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Optional. Add sizes or portions like Half, Full, Small, Large — each with its own price.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          for (var i = 0; i < _variants.length; i++) ...[
            const SizedBox(height: 12),
            _buildVariantCard(i),
          ],
          const SizedBox(height: 12),
          ActionChip(
            onPressed: _addVariant,
            avatar: const Icon(Icons.add, color: AppColors.primary, size: 18),
            label: Text(
              _variants.isEmpty ? 'Add variant' : 'Add another variant',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            backgroundColor: AppColors.primary.withValues(alpha: 0.06),
            side: BorderSide(color: AppColors.primary.withValues(alpha: 0.4)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVariantCard(int index) {
    final row = _variants[index];
    return Container(
      key: ObjectKey(row),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        color: Colors.grey.shade50,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Variant ${index + 1}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.primary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove variant',
                icon: Icon(Icons.delete_outline, color: Colors.grey.shade600),
                onPressed: () => _removeVariant(index),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LabeledTextField(
                  label: 'Variant name',
                  controller: row.name,
                  hint: 'e.g. Half, Full, Small, Large',
                  required: true,
                  scrollPadding: _fieldScrollPadding,
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: LabeledTextField(
                        label: 'Price',
                        controller: row.price,
                        required: true,
                        hint: '0',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [_decimalFormatter],
                        prefixText: '₹ ',
                        scrollPadding: _fieldScrollPadding,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: LabeledTextField(
                        label: 'Strike price (optional)',
                        controller: row.otherPrice,
                        hint: '0',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [_decimalFormatter],
                        prefixText: '₹ ',
                        scrollPadding: _fieldScrollPadding,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Text controllers for one variant row in the form.
class _VariantRow {
  _VariantRow({this.id, String name = '', String price = '', String otherPrice = ''})
    : name = TextEditingController(text: name),
      price = TextEditingController(text: price),
      otherPrice = TextEditingController(text: otherPrice);

  final String? id;
  final TextEditingController name;
  final TextEditingController price;
  final TextEditingController otherPrice;

  void dispose() {
    name.dispose();
    price.dispose();
    otherPrice.dispose();
  }
}
