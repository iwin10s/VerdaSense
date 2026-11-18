import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_typography.dart';

class MyAppBar extends StatelessWidget implements PreferredSizeWidget {
  final dynamic title;
  final bool centerTitle;
  final Color? backgroundColor;
  final Gradient? backgroundGradient;
  final Color? dividerColor;
  final List<Widget>? actions;
  final Widget? leading; // leftmost widget (e.g., profile/menu)

  const MyAppBar({
    super.key,
    required this.title,
    this.centerTitle = true,
    this.backgroundColor,
    this.backgroundGradient,
    this.dividerColor,
    this.actions,
    this.leading,
    this.subtitle,
  });

  /// A second line under a String [title], e.g. "Step 3 of 4" in the upload
  /// flow (decision AU). The bar keeps its height ([preferredSize]); text
  /// scales at most 1.3× inside it so both lines fit.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leading: leading,
      scrolledUnderElevation: 0,
      // App Bar's title
      title: title is String
          ? _titleText(title as String)
          : (title as dynamic), // Allow passing a Widget to title
      centerTitle: centerTitle,
      backgroundColor: Colors.transparent,
      actions: actions,

      // divider line
      // bottom: PreferredSize(
      //   preferredSize: const Size.fromHeight(1.0), //height of the divider line
      //   child: Container(
      //     color: dividerColor ?? Colors.grey.shade300,
      //     height: 1.0, //thickness of the line
      //   ),
      // ),
    );
  }

  Widget _titleText(String text) {
    final main = Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
    );
    final sub = subtitle;
    if (sub == null) return main;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: centerTitle ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          main,
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  // Required for PreferredSizeWidget
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1);
}
