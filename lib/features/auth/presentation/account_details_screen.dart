import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../app/routes/app_routes.dart';
import '../domain/repositories/auth_repository.dart';
import 'bloc/auth_bloc.dart';
import 'bloc/auth_event.dart';
import 'bloc/auth_state.dart';

class Country {
  final String name;
  final String code;
  final String isoCode;

  const Country({
    required this.name,
    required this.code,
    required this.isoCode,
  });
}

class AccountDetailsScreen extends StatefulWidget {
  const AccountDetailsScreen({super.key, this.onFinish});

  final VoidCallback? onFinish;

  @override
  State<AccountDetailsScreen> createState() => _AccountDetailsScreenState();
}

class _AccountDetailsScreenState extends State<AccountDetailsScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  String _uid = '';
  bool _isSavingProfile = false;

  String _selectedJobTitle = 'Technician';
  final List<String> _jobTitles = [
    'Technician',
    'Manager',
    'Analyst',
    'Administrator',
    'Engineer',
    'Director',
    'Other',
  ];

  Country _selectedCountry = _countries[0];

  static const List<Country> _countries = [
    Country(name: 'United Kingdom', code: '+44', isoCode: 'gb'),
    Country(name: 'United States', code: '+1', isoCode: 'us'),
    Country(name: 'Canada', code: '+1', isoCode: 'ca'),
    Country(name: 'Australia', code: '+61', isoCode: 'au'),
    Country(name: 'Germany', code: '+49', isoCode: 'de'),
    Country(name: 'France', code: '+33', isoCode: 'fr'),
    Country(name: 'Egypt', code: '+20', isoCode: 'eg'),
    Country(name: 'Saudi Arabia', code: '+966', isoCode: 'sa'),
    Country(name: 'UAE', code: '+971', isoCode: 'ae'),
    Country(name: 'India', code: '+91', isoCode: 'in'),
  ];

  @override
  void initState() {
    super.initState();
    // Capture the current user's UID when the screen opens
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      _uid = authState.user.id;
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _saveProfile() {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final localizations = AppLocalizations.of(context)!;

    if (firstName.isEmpty || lastName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(localizations.translate('save_profile_error')),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() {
      _isSavingProfile = true;
    });

    context.read<AuthBloc>().add(
      AuthProfileUpdateRequested(
        uid: _uid,
        firstName: firstName,
        lastName: lastName,
        jobTitle: _selectedJobTitle,
        phone: '${_selectedCountry.code}${_phoneController.text.trim()}',
      ),
    );
  }

  void _showSecureAccountBottomSheet(BuildContext context, String uid) {
    final localizations = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Icon(
                Icons.shield_outlined,
                color: AppColors.primary,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                localizations.translate('secure_account_title'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                localizations.translate('secure_account_subtitle'),
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(sheetContext); // Close bottom sheet
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    AppRoutes.secureAccount,
                    (route) => false,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  localizations.translate('create_password_title'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () async {
                  Navigator.pop(sheetContext); // Close bottom sheet
                  try {
                    final authRepository = GetIt.instance<AuthRepository>();
                    await authRepository.skipSecureAccountPrompt(uid: uid);
                    if (context.mounted) {
                      context.read<AuthBloc>().add(AuthCheckRequested());
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        AppRoutes.dashboard,
                        (route) => false,
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        AppRoutes.dashboard,
                        (route) => false,
                      );
                    }
                  }
                },
                child: Text(
                  localizations.translate('skip_for_now'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is Authenticated && _isSavingProfile) {
          setState(() {
            _isSavingProfile = false;
          });
          final user = state.user;
          final firebaseUser = FirebaseAuth.instance.currentUser;
          final hasPasswordLink = firebaseUser?.providerData.any((p) => p.providerId == 'password') ?? false;
          final hasPassword = user.passwordConfigured || hasPasswordLink;
          final needsPrompt = !hasPassword && !user.passwordPromptCompleted;

          if (needsPrompt) {
            _showSecureAccountBottomSheet(context, user.id);
          } else {
            widget.onFinish?.call();
          }
        } else if (state is AuthError) {
          if (_isSavingProfile) {
            setState(() {
              _isSavingProfile = false;
            });
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: AppColors.danger,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        }
      },
      builder: (context, state) {
        final isLoading = state is AuthLoading;
        final localizations = AppLocalizations.of(context)!;

        return Scaffold(
          backgroundColor: AppColors.primary,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'WorldAssets',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          localizations.translate('account_details_title'),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          localizations.translate('tell_us_about_yourself'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 28),
                        _buildTextField(
                          controller: _firstNameController,
                          hint: localizations.translate('first_name'),
                          icon: Icons.person_outline,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _lastNameController,
                          hint: localizations.translate('last_name'),
                          icon: Icons.person_outline,
                        ),
                        const SizedBox(height: 16),
                        // Job title dropdown
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _selectedJobTitle,
                            decoration: InputDecoration(
                              hintText: localizations.translate('job_title'),
                              prefixIcon: const Icon(
                                Icons.work_outline,
                                color: AppColors.textSecondary,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 18,
                              ),
                            ),
                            items: _jobTitles
                                .map(
                                  (title) => DropdownMenuItem<String>(
                                    value: title,
                                    child: Text(
                                      localizations.translate('job_$title'),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _selectedJobTitle = value);
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                        _PhoneNumberField(
                          controller: _phoneController,
                          selectedCountry: _selectedCountry,
                          countries: _countries,
                          onCountryChanged: (country) {
                            setState(() => _selectedCountry = country);
                          },
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          height: 54,
                          child: ElevatedButton(
                            onPressed: isLoading ? null : _saveProfile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                            child: isLoading
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    localizations.translate('finish'),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
      ),
      child: TextField(
        controller: controller,
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            color: AppColors.textMuted,
          ),
          prefixIcon: Icon(icon, color: AppColors.textSecondary),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
        ),
      ),
    );
  }
}

class _PhoneNumberField extends StatelessWidget {
  const _PhoneNumberField({
    required this.controller,
    required this.selectedCountry,
    required this.countries,
    required this.onCountryChanged,
  });

  final TextEditingController controller;
  final Country selectedCountry;
  final List<Country> countries;
  final ValueChanged<Country> onCountryChanged;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => _showCountryPicker(context),
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(15)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CountryFlag(isoCode: selectedCountry.isoCode),
                  const SizedBox(width: 8),
                  Text(
                    selectedCountry.code,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          Container(width: 1, height: 24, color: AppColors.border),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.phone,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: localizations.translate('phone_number'),
                hintStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textMuted,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCountryPicker(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              localizations.translate('select_country'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: countries
                      .map(
                        (country) => ListTile(
                          leading: _CountryFlag(isoCode: country.isoCode),
                          title: Text(country.name),
                          trailing: Text(
                            country.code,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          onTap: () {
                            onCountryChanged(country);
                            Navigator.pop(context);
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountryFlag extends StatelessWidget {
  const _CountryFlag({required this.isoCode});

  final String isoCode;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 22,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Image.network(
          'https://flagcdn.com/w40/${isoCode.toLowerCase()}.png',
          width: 32,
          height: 22,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Container(
            color: Colors.grey.shade300,
            child: const Icon(Icons.flag, size: 14, color: Colors.grey),
          ),
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              color: Colors.grey.shade200,
              child: const Center(
                child: SizedBox(
                  width: 10,
                  height: 10,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.grey),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
