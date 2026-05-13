import 'package:flutter/material.dart';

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
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leading: leading,
      scrolledUnderElevation: 0,
      // App Bar's title
      title: title is String ? Text(
        title as String,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
      ) : (title as dynamic), // Allow passing a Widget to title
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

  // Required for PreferredSizeWidget
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1);
}
