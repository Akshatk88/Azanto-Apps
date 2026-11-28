import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../core/utils/haptics.dart';
import '../../../data/models/category_model.dart';
import '../../branding/app_colors.dart';
import '../../common_widgets/smart_image.dart';

class CategoryList extends StatefulWidget {
  final List<CategoryModel> categories;
  final ValueChanged<String>? onCategorySelected;
  final String selectedCategoryName;

  const CategoryList({
    super.key,
    required this.categories,
    this.onCategorySelected,
    this.selectedCategoryName = 'All',
  });

  @override
  State<CategoryList> createState() => _CategoryListState();
}

class _CategoryListState extends State<CategoryList> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final seenIds = <String>{};
    final seenNames = <String>{};
    final uniqueCategories = <CategoryModel>[];

    for (final c in widget.categories) {
      final idKey = c.id.trim();
      final nameKey = c.name.trim().toLowerCase();

      final isDuplicateId = idKey.isNotEmpty && seenIds.contains(idKey);
      final isDuplicateName = nameKey.isNotEmpty && seenNames.contains(nameKey);

      if (isDuplicateId || isDuplicateName) continue;

      if (idKey.isNotEmpty) seenIds.add(idKey);
      if (nameKey.isNotEmpty) seenNames.add(nameKey);
      uniqueCategories.add(c);
    }

    // "More" leads the row (it shows every restaurant, like "All" used to);
    // the real categories follow it.
    final items = <Map<String, dynamic>>[
      const {'name': 'More', 'imageUrl': '', 'isMoreIcon': true},
      ...uniqueCategories.map((c) => {'name': c.name, 'imageUrl': c.imageUrl}),
    ];

    // Derived from content (image + gap + one label line at the user's text
    // scale) so it can never overflow on any screen or font-size setting.
    final imageSize = 60.r;
    final labelH = MediaQuery.textScalerOf(context).scale(14.sp) * 1.15;
    return SizedBox(
      height: imageSize + 6.h + labelH + 4,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 8.w),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final cat = items[index];
          final name = cat['name'] as String;
          final isSelected = widget.selectedCategoryName.toLowerCase() == name.toLowerCase() ||
              (widget.selectedCategoryName == 'All' && index == 0) ||
              (widget.selectedCategoryName == 'More' && index == 0);
          final isMore = cat['isMoreIcon'] == true;
          final isAll = cat['isAllIcon'] == true;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Haptics.light();
              widget.onCategorySelected?.call(name);
            },
            child: Container(
              width: 76.w,
              alignment: Alignment.topCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // No ring and no background: a dish on a round plate, and a
                  // transparent PNG shows as a free-standing icon.
                  ClipOval(
                    child: SizedBox(
                      width: imageSize,
                      height: imageSize,
                      child: isMore || isAll
                          ? Container(
                              color: isDark ? AppColors.surfaceDark : AppColors.secondarySurfaceLight,
                              child: Icon(
                                isMore ? Icons.grid_view_rounded : Icons.apps_rounded,
                                color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                                size: 30.sp,
                              ),
                            )
                          : SmartImage(
                              url: cat['imageUrl'] as String,
                              category: ImageCategory.category,
                              fit: BoxFit.cover,
                            ),
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark
                          ? AppColors.textPrimaryDark
                          : AppColors.textPrimaryLight,
                      fontSize: 14.sp,
                      height: 1.15,
                      // Bold is the selection mark.
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
