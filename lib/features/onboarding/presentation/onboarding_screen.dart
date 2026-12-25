import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';

class OnboardingPageData {
  const OnboardingPageData({
    required this.titleKey,
    required this.subtitleKey,
    required this.image,
    required this.accentColor,
    required this.buttonLabelKey,
  });

  final String titleKey;
  final String subtitleKey;
  final String image;
  final Color accentColor;
  final String buttonLabelKey;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.onFinished});

  final VoidCallback? onFinished;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final PageController _controller;
  final ValueNotifier<int> _pageNotifier = ValueNotifier(0);

  static const pages = [
    OnboardingPageData(
      titleKey: 'onboarding_title_1',
      subtitleKey: 'onboarding_subtitle_1',
      image: 'assets/onboarding_assets.png',
      accentColor: AppColors.primary,
      buttonLabelKey: 'onboarding_next',
    ),
    OnboardingPageData(
      titleKey: 'onboarding_title_2',
      subtitleKey: 'onboarding_subtitle_2',
      image: 'assets/onboarding_analytics.png',
      accentColor: Color(0xFF4C6CF0),
      buttonLabelKey: 'onboarding_next',
    ),
    OnboardingPageData(
      titleKey: 'onboarding_title_3',
      subtitleKey: 'onboarding_subtitle_3',
      image: 'assets/onboarding_scanning.png',
      accentColor: Color(0xFFFFC400),
      buttonLabelKey: 'onboarding_start',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void dispose() {
    _controller.dispose();
    _pageNotifier.dispose();
    super.dispose();
  }

  void _handleNext() {
    final current = _pageNotifier.value;
    if (current == pages.length - 1) {
      // Persist onboarding completed status locally
      Hive.box('settings_box').put('onboarding_completed', true);
      widget.onFinished?.call();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Expanded(
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: pages.length,
                  onPageChanged: (index) => _pageNotifier.value = index,
                  itemBuilder: (context, index) {
                    final page = pages[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Spacer(flex: 3),
                          Image.asset(
                            page.image,
                            height: screenHeight * 0.35,
                            fit: BoxFit.contain,
                          ),
                          const Spacer(flex: 2),
                          Text(
                            localizations.translate(page.titleKey),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.playfairDisplay(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 28,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            localizations.translate(page.subtitleKey),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.playfairDisplay(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 15,
                              height: 1.5,
                            ),
                          ),
                          const Spacer(flex: 4),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          ValueListenableBuilder<int>(
            valueListenable: _pageNotifier,
            builder: (context, index, _) {
              final page = pages[index];
              return Container(
                color: Colors.white,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Left: page indicator dots
                        Row(
                          children: List.generate(
                            pages.length,
                            (i) => AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: i == index ? 24 : 8,
                              height: 6,
                              decoration: BoxDecoration(
                                color: i == index
                                    ? AppColors.primary
                                    : const Color(0xFFFFD54F),
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                          ),
                        ),
                        // Right: white card next button
                        ElevatedButton(
                          onPressed: _handleNext,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.primary,
                            elevation: 2,
                            shadowColor: Colors.black.withValues(alpha: 0.1),
                            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: Color(0xFFF2F4F7)),
                            ),
                          ),
                          child: Text(
                            localizations.translate(page.buttonLabelKey),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

