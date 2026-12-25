import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_event.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../../assets/presentation/bloc/assets_bloc.dart';
import '../../assets/presentation/bloc/assets_event.dart';
import '../../../core/services/storage/storage_service.dart';
import '../../../core/utils/image_compressor.dart';
import '../domain/repositories/organization_repository.dart';
import '../domain/entities/organization_entity.dart';
import '../../../injection_container.dart';
import 'language_screen.dart';
import 'security_screen.dart';
import 'user_management_screen.dart';
import 'enterprise_config_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Profile Controllers
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _positionController = TextEditingController();
  final _emailController = TextEditingController();
  String _profileCountryCode = '+254';
  final _profilePhoneNumController = TextEditingController();
  String? _photoUrl;
  bool _isUploadingPhoto = false;
  
  // Business Settings Controllers
  final _thresholdController = TextEditingController();
  String _selectedCurrency = 'EGP';

  // Organization profile controllers
  final _orgNameController = TextEditingController();
  final _orgIndustryController = TextEditingController();
  final _orgLocationController = TextEditingController();
  final _orgEmailController = TextEditingController();
  String _orgCountryCode = '+254';
  final _orgPhoneNumController = TextEditingController();
  final _orgValuationController = TextEditingController();
  String? _orgLogoUrl;
  bool _isUploadingLogo = false;
  bool _isLoadingOrg = true;
  OrganizationEntity? _orgEntity;
  int _dynamicEmployeeCount = 0;

  final List<String> _currencies = [
    'EGP',
    'USD',
    'EUR',
    'SAR',
    'AED',
    'GBP',
  ];

  @override
  void initState() {
    super.initState();
    _loadInitialSettings();
  }

  void _loadInitialSettings() {
    // 1. Profile Details from AuthBloc
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final user = authState.user;
      _firstNameController.text = user.firstName ?? '';
      _lastNameController.text = user.lastName ?? '';
      
      // Parse phone
      final phone = user.phone ?? '';
      String code = '+254';
      String num = '';
      for (final c in ['+254', '+20', '+966', '+971', '+1', '+44']) {
        if (phone.startsWith(c)) {
          code = c;
          num = phone.substring(c.length);
          break;
        }
      }
      if (num.isEmpty && phone.isNotEmpty) {
        num = phone;
      }
      _profileCountryCode = code;
      _profilePhoneNumController.text = num;

      _emailController.text = user.email;
      _photoUrl = user.photoUrl;
      _positionController.text = user.jobTitle ?? '';

      // Load organization profile using user orgId
      _loadOrganizationProfile(user.orgId ?? 'default_org');
    }
  }

  Future<void> _loadOrganizationProfile(String orgId) async {
    final result = await sl<OrganizationRepository>().getOrganization(orgId);
    result.fold(
      (failure) {
        if (mounted) {
          setState(() => _isLoadingOrg = false);
        }
      },
      (org) {
        if (mounted) {
          setState(() {
            _orgEntity = org;
            _orgNameController.text = org.name;
            _orgIndustryController.text = org.industry;
            _orgLocationController.text = org.location;
            _orgEmailController.text = org.email;
            
            // Parse business phone
            final bPhone = org.phone;
            String code = '+254';
            String num = '';
            for (final c in ['+254', '+20', '+966', '+971', '+1', '+44']) {
              if (bPhone.startsWith(c)) {
                code = c;
                num = bPhone.substring(c.length);
                break;
              }
            }
            if (num.isEmpty && bPhone.isNotEmpty) {
              num = bPhone;
            }
            _orgCountryCode = code;
            _orgPhoneNumController.text = num;

            _orgValuationController.text = org.valuation > 0 ? org.valuation.toStringAsFixed(0) : '';
            _thresholdController.text = org.capitalizationThreshold > 0 ? org.capitalizationThreshold.toStringAsFixed(0) : '';
            _orgLogoUrl = org.logoUrl;
            if (_currencies.contains(org.currency)) {
              _selectedCurrency = org.currency;
            }
            _isLoadingOrg = false;
          });
        }
      },
    );

    // Dynamic employee count loading
    final membersResult = await sl<OrganizationRepository>().getWorkspaceMembers(orgId);
    membersResult.fold(
      (failure) => null,
      (members) {
        if (mounted) {
          setState(() {
            _dynamicEmployeeCount = members.length;
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _positionController.dispose();
    _emailController.dispose();
    _profilePhoneNumController.dispose();
    _thresholdController.dispose();
    _orgNameController.dispose();
    _orgIndustryController.dispose();
    _orgLocationController.dispose();
    _orgEmailController.dispose();
    _orgPhoneNumController.dispose();
    _orgValuationController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadPhoto() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) return;

      final path = result.files.first.path;
      if (path == null) return;

      final file = File(path);
      
      setState(() => _isUploadingPhoto = true);

      // Native compression
      final compressedBytes = await ImageCompressor.compressImage(file);

      // Enforce 2MB size limit
      if (compressedBytes.length > 2 * 1024 * 1024) {
        setState(() => _isUploadingPhoto = false);
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.translate('image_size_error')),
              backgroundColor: AppColors.danger,
            ),
          );
        }
        return;
      }

      if (!mounted) return;
      final authBloc = context.read<AuthBloc>();
      final authState = authBloc.state;
      if (authState is Authenticated) {
        final uid = authState.user.id;
        
        final tempDir = await getTemporaryDirectory();
        final tempFile = File('${tempDir.path}/temp_profile_upload.png');
        await tempFile.writeAsBytes(compressedBytes);

        final destination = 'users/$uid/profile.png';
        final uploadUrl = await sl<StorageService>().uploadFile(
          filePath: tempFile.path,
          destinationPath: destination,
        );

        setState(() {
          _photoUrl = uploadUrl;
          _isUploadingPhoto = false;
        });

        // Trigger immediate save so profile picture is saved automatically
        final phone = _profileCountryCode + _profilePhoneNumController.text.trim();
        authBloc.add(
          AuthProfileUpdateRequested(
            uid: uid,
            firstName: _firstNameController.text.trim(),
            lastName: _lastNameController.text.trim(),
            jobTitle: _positionController.text.trim(),
            phone: phone,
            photoUrl: uploadUrl,
          ),
        );

        await tempFile.delete();
      }
    } catch (e) {
      setState(() => _isUploadingPhoto = false);
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.translate('upload_failed').replaceAll('{error}', e.toString())),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _pickAndUploadLogo() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) return;

      final path = result.files.first.path;
      if (path == null) return;

      final file = File(path);
      
      setState(() => _isUploadingLogo = true);

      // Native compression
      final compressedBytes = await ImageCompressor.compressImage(file);

      // Enforce 2MB size limit
      if (compressedBytes.length > 2 * 1024 * 1024) {
        setState(() => _isUploadingLogo = false);
        if (mounted) {
          final l10n = AppLocalizations.of(context)!;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.translate('logo_size_error')),
              backgroundColor: AppColors.danger,
            ),
          );
        }
        return;
      }

      if (_orgEntity != null) {
        final orgId = _orgEntity!.id;
        
        final tempDir = await getTemporaryDirectory();
        final tempFile = File('${tempDir.path}/temp_logo_upload.png');
        await tempFile.writeAsBytes(compressedBytes);

        final destination = 'organizations/$orgId/logo.png';
        final uploadUrl = await sl<StorageService>().uploadFile(
          filePath: tempFile.path,
          destinationPath: destination,
        );

        setState(() {
          _orgLogoUrl = uploadUrl;
          _isUploadingLogo = false;
        });

        await tempFile.delete();
      }
    } catch (e) {
      setState(() => _isUploadingLogo = false);
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.translate('upload_failed').replaceAll('{error}', e.toString())),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  void _saveProfile() {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final localizations = AppLocalizations.of(context)!;
      final firstName = _firstNameController.text.trim();
      final lastName = _lastNameController.text.trim();
      final phone = _profileCountryCode + _profilePhoneNumController.text.trim();

      if (firstName.isEmpty || lastName.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(localizations.translate('save_profile_error')),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }

      context.read<AuthBloc>().add(
        AuthProfileUpdateRequested(
          uid: authState.user.id,
          firstName: firstName,
          lastName: lastName,
          jobTitle: _positionController.text.trim(),
          phone: phone,
          photoUrl: _photoUrl,
        ),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(localizations.translate('profile_saved_success')),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  bool _isOwnerOrAdmin() {
    final authState = context.read<AuthBloc>().state;
    if (authState is Authenticated) {
      final role = authState.user.role?.toLowerCase() ?? '';
      return role == 'owner' || role == 'admin' || role == 'administrator' || role == 'director';
    }
    return false;
  }

  void _saveBusinessSettings() async {
    final localizations = AppLocalizations.of(context)!;
    if (!_isOwnerOrAdmin()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(localizations.translate('unauthorized_org_settings')),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final thresholdVal = double.tryParse(_thresholdController.text.trim()) ?? 0.0;
    final valuationVal = double.tryParse(_orgValuationController.text.trim()) ?? 0.0;
    final phone = _orgCountryCode + _orgPhoneNumController.text.trim();

    if (_orgEntity == null) return;

    setState(() => _isLoadingOrg = true);

    final updatedOrg = _orgEntity!.copyWith(
      name: _orgNameController.text.trim(),
      industry: _orgIndustryController.text.trim(),
      location: _orgLocationController.text.trim(),
      email: _orgEmailController.text.trim(),
      phone: phone,
      valuation: valuationVal,
      capitalizationThreshold: thresholdVal,
      currency: _selectedCurrency,
      logoUrl: _orgLogoUrl,
    );

    final result = await sl<OrganizationRepository>().saveOrganization(updatedOrg);
    result.fold(
      (failure) {
        if (mounted) {
          setState(() => _isLoadingOrg = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(failure.message),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      },
      (_) {
        if (mounted) {
          setState(() {
            _orgEntity = updatedOrg;
            _isLoadingOrg = false;
          });

          // Refresh Bloc data so all lists and charts repaint with updated currency/depreciation config
          context.read<AssetsBloc>().add(FetchAssets());

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(localizations.translate('settings_saved_success')),
              backgroundColor: AppColors.success,
            ),
          );
        }
      },
    );
  }

  Widget _buildFieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Color(0xFF667085),
        ),
      ),
    );
  }

  Widget _buildCustomInputField({
    required TextEditingController controller,
    required String label,
    TextInputType keyboardType = TextInputType.text,
    bool readOnly = false,
    String? hintText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: readOnly ? const Color(0xFFF2F4F7) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        readOnly: readOnly,
        style: TextStyle(
          color: readOnly ? AppColors.textSecondary : AppColors.textPrimary,
          fontSize: 15,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.transparent, height: 0),
          hintText: hintText,
          hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 15),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          border: InputBorder.none,
          isDense: true,
        ),
      ),
    );
  }

  Widget _buildPhoneInputField({
    required String label,
    required String selectedCountryCode,
    required TextEditingController phoneController,
    required ValueChanged<String?>? onCountryCodeChanged,
    bool readOnly = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label),
        Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: readOnly ? const Color(0xFFF2F4F7) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE4E7EC)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: selectedCountryCode,
                  icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF667085), size: 20),
                  style: TextStyle(color: readOnly ? AppColors.textSecondary : AppColors.textPrimary, fontSize: 15),
                  onChanged: readOnly ? null : onCountryCodeChanged,
                  items: ['+254', '+20', '+966', '+971', '+1', '+44'].map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: readOnly ? const Color(0xFFF2F4F7) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE4E7EC)),
                ),
                child: TextFormField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  readOnly: readOnly,
                  style: TextStyle(
                    color: readOnly ? AppColors.textSecondary : AppColors.textPrimary,
                    fontSize: 15,
                  ),
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSaveCheckmarkButton(VoidCallback onPressed, Key key) {
    return GestureDetector(
      key: key,
      onTap: onPressed,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF1E3BEA), width: 2),
        ),
        child: const Center(
          child: Icon(
            Icons.check,
            color: Color(0xFF1E3BEA),
            size: 24,
          ),
        ),
      ),
    );
  }

  Widget _buildAccountTab(AppLocalizations localizations) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final fields = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFieldLabel(localizations.translate('first_name')),
                  _buildCustomInputField(
                    controller: _firstNameController,
                    label: localizations.translate('first_name'),
                  ),
                  const SizedBox(height: 16),
                  _buildFieldLabel(localizations.translate('last_name')),
                  _buildCustomInputField(
                    controller: _lastNameController,
                    label: localizations.translate('last_name'),
                  ),
                  const SizedBox(height: 16),
                  _buildFieldLabel(localizations.translate('current_position')),
                  _buildCustomInputField(
                    controller: _positionController,
                    label: localizations.translate('current_position'),
                  ),
                ],
              );
              final photo = Column(
                children: [
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTap: _pickAndUploadPhoto,
                    child: SizedBox(
                      width: 120,
                      height: 120,
                      child: CustomPaint(
                        painter: DashedBorderPainter(
                          color: const Color(0xFFCBD5F5),
                          borderRadius: 12,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            color: Colors.white,
                            child: _isUploadingPhoto
                                ? const Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2),
                                    ),
                                  )
                                : (_photoUrl != null && _photoUrl!.isNotEmpty)
                                    ? Image.network(_photoUrl!, fit: BoxFit.cover)
                                    : const Center(
                                        child: Icon(
                                          Icons.person,
                                          size: 64,
                                          color: Color(0xFFFBB03B),
                                        ),
                                      ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _pickAndUploadPhoto,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      localizations.translate('add_profile_photo'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFFBB03B),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    fields,
                    const SizedBox(height: 20),
                    Center(child: photo),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: fields),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: photo),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _buildFieldLabel(localizations.translate('email')),
          _buildCustomInputField(
            controller: _emailController,
            label: localizations.translate('email'),
            readOnly: true,
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _buildPhoneInputField(
                  label: localizations.translate('phone_number'),
                  selectedCountryCode: _profileCountryCode,
                  phoneController: _profilePhoneNumController,
                  onCountryCodeChanged: (val) {
                    if (val != null) {
                      setState(() => _profileCountryCode = val);
                    }
                  },
                ),
              ),
              const SizedBox(width: 16),
              _buildSaveCheckmarkButton(_saveProfile, const Key('save_profile_button')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBusinessTab(AppLocalizations localizations) {
    if (_isLoadingOrg) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    final canEdit = _isOwnerOrAdmin();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel(localizations.translate('business_name')),
                    _buildCustomInputField(
                      controller: _orgNameController,
                      label: localizations.translate('business_name'),
                      readOnly: !canEdit,
                    ),
                    const SizedBox(height: 16),
                    _buildFieldLabel(localizations.translate('industry')),
                    _buildCustomInputField(
                      controller: _orgIndustryController,
                      label: localizations.translate('industry'),
                      readOnly: !canEdit,
                    ),
                    const SizedBox(height: 16),
                    _buildFieldLabel(localizations.translate('location')),
                    _buildCustomInputField(
                      controller: _orgLocationController,
                      label: localizations.translate('location'),
                      readOnly: !canEdit,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: GestureDetector(
                        onTap: canEdit ? _pickAndUploadLogo : null,
                        child: SizedBox(
                          width: 120,
                          height: 120,
                          child: CustomPaint(
                            painter: DashedBorderPainter(
                              color: const Color(0xFFCBD5F5),
                              borderRadius: 12,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                color: Colors.white,
                                child: _isUploadingLogo
                                    ? const Center(
                                        child: SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2),
                                        ),
                                      )
                                    : (_orgLogoUrl != null && _orgLogoUrl!.isNotEmpty)
                                        ? Image.network(_orgLogoUrl!, fit: BoxFit.cover)
                                        : const Center(
                                            child: Icon(
                                              Icons.image_outlined,
                                              size: 64,
                                              color: Color(0xFFFBB03B),
                                            ),
                                          ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: canEdit ? _pickAndUploadLogo : null,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          localizations.translate('company_logo'),
                          style: TextStyle(
                            color: canEdit ? const Color(0xFFFBB03B) : AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildFieldLabel(localizations.translate('valuation')),
                    _buildCustomInputField(
                      controller: _orgValuationController,
                      label: localizations.translate('valuation'),
                      keyboardType: TextInputType.number,
                      readOnly: !canEdit,
                    ),
                    const SizedBox(height: 16),
                    _buildFieldLabel(localizations.translate('employees')),
                    _buildCustomInputField(
                      controller: TextEditingController(text: _dynamicEmployeeCount.toString()),
                      label: localizations.translate('employees'),
                      readOnly: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildFieldLabel(localizations.translate('business_email')),
          _buildCustomInputField(
            controller: _orgEmailController,
            label: localizations.translate('business_email'),
            keyboardType: TextInputType.emailAddress,
            readOnly: !canEdit,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel(localizations.translate('cap_threshold')),
                    _buildCustomInputField(
                      controller: _thresholdController,
                      label: localizations.translate('cap_threshold'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      readOnly: !canEdit,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel(localizations.translate('workspace_currency')),
                    Container(
                      decoration: BoxDecoration(
                        color: !canEdit ? const Color(0xFFF2F4F7) : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE4E7EC)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: _selectedCurrency,
                          icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF667085), size: 20),
                          style: TextStyle(color: !canEdit ? AppColors.textSecondary : AppColors.textPrimary, fontSize: 15),
                          onChanged: canEdit ? (val) {
                            if (val != null) {
                              setState(() => _selectedCurrency = val);
                            }
                          } : null,
                          items: _currencies.map((String value) {
                            return DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _buildPhoneInputField(
                  label: localizations.translate('business_number'),
                  selectedCountryCode: _orgCountryCode,
                  phoneController: _orgPhoneNumController,
                  onCountryCodeChanged: canEdit ? (val) {
                    if (val != null) {
                      setState(() => _orgCountryCode = val);
                    }
                  } : null,
                  readOnly: !canEdit,
                ),
              ),
              const SizedBox(width: 16),
              if (canEdit)
                _buildSaveCheckmarkButton(_saveBusinessSettings, const Key('save_business_button'))
              else
                const SizedBox(width: 48, height: 48),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGeneralTab(AppLocalizations localizations) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFF2F4F7)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.people_alt_outlined, color: AppColors.primary),
                ),
                title: Text(
                  localizations.translate('workspace_members'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.textSecondary),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const UserManagementScreen(),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1, color: AppColors.divider),
            Builder(
              builder: (ctx) {
                final authState = ctx.watch<AuthBloc>().state;
                final isAdmin = authState is Authenticated &&
                    _isOwnerOrAdmin();
                if (!isAdmin) return const SizedBox.shrink();
                return Column(
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: ListTile(
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF4E5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.business_outlined, color: Color(0xFFFBB03B)),
                        ),
                        title: Text(
                          localizations.translate('settings_enterprise_title'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          localizations.translate('settings_enterprise_subtitle'),
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.textSecondary),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const EnterpriseConfigScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.divider),
                  ],
                );
              },
            ),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.language_rounded, color: AppColors.primary),
                ),
                title: Text(
                  localizations.translate('language_settings'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.textSecondary),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const LanguageScreen(),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1, color: AppColors.divider),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.shield_outlined, color: AppColors.primary),
                ),
                title: Text(
                  localizations.translate('security_settings'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.textSecondary),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const SecurityScreen(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.menu, color: Color(0xFF1E3BEA)),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xFFFFF4E5),
                backgroundImage: (_photoUrl != null && _photoUrl!.isNotEmpty)
                    ? NetworkImage(_photoUrl!)
                    : null,
                child: (_photoUrl == null || _photoUrl!.isEmpty)
                    ? const Icon(Icons.person, size: 18, color: Color(0xFFFBB03B))
                    : null,
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  child: Text(
                    localizations.translate('settings'),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 32,
                    ),
                  ),
                ),
                Container(
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Color(0xFFE4E7EC),
                        width: 1,
                      ),
                    ),
                  ),
                  child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: AppColors.primary,
                    unselectedLabelColor: const Color(0xFF667085),
                    indicator: BoxDecoration(
                      color: const Color(0xFFE8EFFF),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicatorPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    dividerColor: Colors.transparent,
                    labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
                    tabs: [
                      Tab(text: localizations.translate('account')),
                      Tab(text: localizations.translate('business')),
                      Tab(text: localizations.translate('general')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              _buildAccountTab(localizations),
              _buildBusinessTab(localizations),
              _buildGeneralTab(localizations),
            ],
          ),
        ),
      ),
    );
  }
}

class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;
  final double borderRadius;

  DashedBorderPainter({
    this.color = const Color(0xFF98A2B3),
    this.strokeWidth = 1,
    this.dashWidth = 4,
    this.dashSpace = 4,
    this.borderRadius = 12,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final RRect rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(borderRadius),
    );

    final Path path = Path()..addRRect(rrect);
    final Path dashedPath = Path();

    double distance = 0.0;
    for (final measurePath in path.computeMetrics()) {
      while (distance < measurePath.length) {
        dashedPath.addPath(
          measurePath.extractPath(distance, distance + dashWidth),
          Offset.zero,
        );
        distance += dashWidth + dashSpace;
      }
    }
    canvas.drawPath(dashedPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
