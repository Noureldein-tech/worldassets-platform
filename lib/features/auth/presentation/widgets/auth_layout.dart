import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/app_responsive.dart';

class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.action,
    this.isCardLayout = false,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? action;
  final bool isCardLayout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = AppResponsive.of(context);
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: isCardLayout ? Colors.white : AppColors.primary,
      systemNavigationBarIconBrightness:
          isCardLayout ? Brightness.dark : Brightness.light,
      systemNavigationBarDividerColor: Colors.transparent,
    );

    if (isCardLayout) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          backgroundColor: AppColors.primary,
          body: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Responsive header padding
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: r.horizontalPadding,
                    vertical: r.dp(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WorldAssets',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: r.sp(22),
                        ),
                      ),
                      SizedBox(height: r.dp(20)),
                      Text(
                        title,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontSize: r.sp(26),
                        ),
                      ),
                      if (subtitle != null) ...[
                        SizedBox(height: r.dp(8)),
                        Text(
                          subtitle!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white70,
                            fontSize: r.sp(14),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(r.isTablet ? 40 : 32),
                        topRight: Radius.circular(r.isTablet ? 40 : 32),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        r.horizontalPadding,
                        r.dp(32),
                        r.horizontalPadding,
                        r.bottomPadding + r.dp(40),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          // On tablets, center the form in the middle
                          constraints: BoxConstraints(maxWidth: r.maxContentWidth),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...children,
                              if (action != null) ...[
                                SizedBox(height: r.dp(16)),
                                action!,
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Non-card layout
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: r.horizontalPadding,
              vertical: r.dp(32),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: r.maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: r.dp(20)),
                    Center(
                      child: Text(
                        'WorldAssets',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                          fontSize: r.sp(26),
                        ),
                      ),
                    ),
                    SizedBox(height: r.dp(48)),
                    Text(
                      title,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: r.sp(26),
                      ),
                    ),
                    if (subtitle != null) ...[
                      SizedBox(height: r.dp(8)),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: r.sp(14),
                        ),
                      ),
                    ],
                    SizedBox(height: r.dp(32)),
                    ...children,
                    if (action != null) ...[
                      SizedBox(height: r.dp(16)),
                      action!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
