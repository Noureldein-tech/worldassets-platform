import 'package:flutter/material.dart';

/// Centralized responsive utility for WorldAssets.
/// Handles phones (small/medium/large), tablets, and fold devices.
/// Usage: final r = AppResponsive.of(context);
class AppResponsive {
  const AppResponsive._({
    required this.screenWidth,
    required this.screenHeight,
    required this.devicePixelRatio,
    required this.isTablet,
    required this.isSmallPhone,
    required this.isLargeTablet,
    required this.hasNotch,
    required this.topPadding,
    required this.bottomPadding,
  });

  factory AppResponsive.of(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    final h = mq.size.height;
    return AppResponsive._(
      screenWidth: w,
      screenHeight: h,
      devicePixelRatio: mq.devicePixelRatio,
      isSmallPhone: w < 360,
      isTablet: w >= 600,
      isLargeTablet: w >= 900,
      hasNotch: mq.padding.top > 40,
      topPadding: mq.padding.top,
      bottomPadding: mq.padding.bottom,
    );
  }

  final double screenWidth;
  final double screenHeight;
  final double devicePixelRatio;
  final bool isSmallPhone;
  final bool isTablet;
  final bool isLargeTablet;
  final bool hasNotch;
  final double topPadding;
  final double bottomPadding;

  /// Responsive horizontal padding: 16 for small, 20 for phone, 32 for tablet
  double get horizontalPadding {
    if (isLargeTablet) return 48;
    if (isTablet) return 32;
    if (isSmallPhone) return 16;
    return 20;
  }

  /// Responsive vertical spacing unit
  double get spacingUnit {
    if (isTablet) return 24;
    if (isSmallPhone) return 12;
    return 16;
  }

  /// Font scale factor — never too small on small screens
  double get fontScale {
    if (isSmallPhone) return 0.9;
    if (isTablet) return 1.1;
    return 1.0;
  }

  /// Max content width — centers content on large tablets/iPads
  double get maxContentWidth {
    if (isLargeTablet) return 720;
    if (isTablet) return 600;
    return double.infinity;
  }

  /// Icon size for AppBar
  double get appBarIconSize {
    if (isSmallPhone) return 22;
    if (isTablet) return 28;
    return 24;
  }

  /// Bottom navigation height: taller on tablets
  double get bottomNavHeight {
    if (isTablet) return 72;
    if (isSmallPhone) return 60;
    return 64;
  }

  /// Responsive scaled font size
  double sp(double base) {
    if (isSmallPhone) return base * 0.9;
    if (isTablet) return base * 1.1;
    return base;
  }

  /// Responsive scaled size (for padding/margins)
  double dp(double base) {
    if (isSmallPhone) return base * 0.85;
    if (isTablet) return base * 1.2;
    return base;
  }

  /// Returns a value based on screen category
  T when<T>({
    required T phone,
    T? smallPhone,
    T? tablet,
    T? largeTablet,
  }) {
    if (isLargeTablet && largeTablet != null) return largeTablet;
    if (isTablet && tablet != null) return tablet;
    if (isSmallPhone && smallPhone != null) return smallPhone;
    return phone;
  }
}

/// A wrapper that centers and constrains content width on large screens (tablets)
class ResponsiveContainer extends StatelessWidget {
  const ResponsiveContainer({
    super.key,
    required this.child,
    this.padding,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final r = AppResponsive.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: r.maxContentWidth),
        child: padding != null
            ? Padding(padding: padding!, child: child)
            : child,
      ),
    );
  }
}
