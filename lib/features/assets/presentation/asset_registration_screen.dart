import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';
import 'package:camera/camera.dart';
import 'package:geolocator/geolocator.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:dio/dio.dart';
import '../../../core/services/storage/storage_service.dart';
import '../../../injection_container.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/localization/app_localizations.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_responsive.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../../auth/data/models/user_model.dart';
import '../domain/entities/asset_entity.dart';
import 'bloc/assets_bloc.dart';
import 'bloc/assets_event.dart';

class AssetRegistrationScreen extends StatefulWidget {
  final AssetEntity? assetToEdit;
  final String? initialQrIdentifier;

  const AssetRegistrationScreen({
    super.key,
    this.assetToEdit,
    this.initialQrIdentifier,
  });

  @override
  State<AssetRegistrationScreen> createState() => _AssetRegistrationScreenState();
}

class _AssetRegistrationScreenState extends State<AssetRegistrationScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final _assetNameController = TextEditingController();
  final _valueController = TextEditingController();
  final _usefulLifeController = TextEditingController();
  final _salvagePercentController = TextEditingController();
  final _lifetimeUnitsController = TextEditingController();

  final _currencyOptions = ['KES', 'USD', 'EGP', 'EUR', 'GBP'];
  final _categoryOptions = [
    'IT Equipment',
    'Furniture',
    'Machinery',
    'Vehicles',
    'Buildings',
    'Intangibles',
    'Generators',
    'Software',
    'Licenses',
    'Patents',
    'Trademarks'
  ];
  final _methodOptions = ['Straight-line', 'Double declining balance', 'Units of Production'];
  final _usageTypeOptions = ['RUNNING_HOURS', 'PRODUCTION_UNITS', 'METER_READINGS'];
  final _statusOptions = ['Active', 'Draft', 'Under Maintenance', 'Impaired', 'Disposed'];

  String _selectedCurrency = 'EGP';
  String? _selectedCategory;
  String? _selectedDepreciationMethod;
  String? _selectedUsageType;
  String _selectedStatus = 'Active';
  bool _isStatusManuallySelected = false;
  
  // Suggested fields
  String? _suggestedMethod;
  String? _suggestedLife;
  String? _suggestedSalvage;
  String? _suggestedUsageType;

  DateTime? _acquiredDate;
  DateTime? _inServiceDate;
  DateTime? _warrantyExpiry;
  DateTime? _malfunctionDate;
  bool _hasMalfunction = false;
  bool _isSubmitting = false;

  // Camera fields
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitialized = false;
  final List<File> _capturedImages = [];

  // File Picker fields
  final List<File> _selectedFiles = [];

  // GPS fields
  double? _latitude;
  double? _longitude;
  String? _resolvedAddress;
  bool _isGettingLocation = false;

  // Enterprise dropdown items
  List<Map<String, String>> _departments = [];
  List<Map<String, String>> _costCenters = [];
  List<Map<String, String>> _locations = [];
  List<UserModel> _workspaceUsers = [];

  String? _selectedDeptId;
  String? _selectedCcId;
  String? _selectedLocId;
  String? _selectedStakeholderUserId;
  bool _isLoadingEnterpriseData = true;
  String _currentOrgId = 'default_org';
  String _currentWorkspaceId = 'default_workspace';

  DateTime? _parseDateString(String dateStr) {
    try {
      final parts = dateStr.split('/');
      if (parts.length == 3) {
        return DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
      }
    } catch (_) {}
    return DateTime.tryParse(dateStr);
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _initializeCamera();
    _loadEnterpriseData();
    _assetNameController.addListener(_onAssetNameChanged);
    
    if (widget.assetToEdit != null) {
      final a = widget.assetToEdit!;
      _assetNameController.text = a.name;
      _valueController.text = a.cost.toString();
      _usefulLifeController.text = a.usefulLifeYears.toString();
      if (a.cost > 0) {
        _salvagePercentController.text = ((a.salvageValue / a.cost) * 100).toStringAsFixed(0);
      } else {
        _salvagePercentController.text = '0';
      }
      _lifetimeUnitsController.text = a.lifetimeUnits?.toString() ?? '';
      _selectedCurrency = a.currency;
      _selectedCategory = a.category;
      _selectedDepreciationMethod = a.depreciationMethod;
      _selectedUsageType = a.usageType;
      _selectedStatus = a.status;
      _acquiredDate = _parseDateString(a.acquiredAt);
      _inServiceDate = _parseDateString(a.inServiceDate);
      _selectedDeptId = a.departmentId;
      _selectedCcId = a.costCenterId;
      _selectedLocId = a.locationId;
      _selectedStakeholderUserId = a.stakeholderUserId;
      _latitude = a.latitude;
      _longitude = a.longitude;
      _resolvedAddress = a.resolvedAddress;
    } else {
      _captureGPS();
    }
  }

  void _onAssetNameChanged() {
    if (_isStatusManuallySelected || widget.assetToEdit != null) return;
    final text = _assetNameController.text.toLowerCase();
    String? inferredStatus;
    
    if (text.contains('scrap') || text.contains('disposed') || text.contains('خردة') || text.contains('مباع') || text.contains('تخلص')) {
      inferredStatus = 'Disposed';
    } else if (text.contains('broken') || text.contains('damaged') || text.contains('تالف') || text.contains('عطلان') || text.contains('مكسور') || text.contains('impaired')) {
      inferredStatus = 'Impaired';
    } else if (text.contains('maintenance') || text.contains('repair') || text.contains('صيانة') || text.contains('تصليح')) {
      inferredStatus = 'Under Maintenance';
    } else if (text.contains('draft') || text.contains('مسودة')) {
      inferredStatus = 'Draft';
    } else if (text.isNotEmpty) {
      inferredStatus = 'Active';
    }

    if (inferredStatus != null && _selectedStatus != inferredStatus) {
      setState(() {
        _selectedStatus = inferredStatus!;
      });
    }
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isNotEmpty) {
        _cameraController = CameraController(
          _cameras.first,
          ResolutionPreset.medium,
          enableAudio: false,
        );
        await _cameraController!.initialize();
        if (mounted) {
          setState(() {
            _isCameraInitialized = true;
          });
        }
      }
    } catch (e) {
      debugPrint('Camera initialization failed: $e');
    }
  }

  Future<void> _loadEnterpriseData() async {
    try {
      final firestore = FirebaseFirestore.instance;
      final auth = FirebaseAuth.instance;
      final currentUser = auth.currentUser;

      if (currentUser != null) {
        _currentOrgId = 'org_${currentUser.uid}';
        _currentWorkspaceId = 'ws_${currentUser.uid}';
      }

      final settingsBox = Hive.box('settings_box');
      final cachedOrgId = currentUser != null ? settingsBox.get('current_user_orgId_${currentUser.uid}') as String? : null;
      final cachedWorkspaceId = currentUser != null ? settingsBox.get('current_user_workspaceId_${currentUser.uid}') as String? : null;

      if (cachedOrgId != null && cachedOrgId != 'default_org' &&
          cachedWorkspaceId != null && cachedWorkspaceId != 'default_workspace') {
        _currentOrgId = cachedOrgId;
        _currentWorkspaceId = cachedWorkspaceId;
      } else if (currentUser != null) {
        DocumentSnapshot<Map<String, dynamic>>? userDoc;
        try {
          userDoc = await firestore.collection('users').doc(currentUser.uid).get();
        } catch (_) {
          try {
            userDoc = await firestore.collection('users').doc(currentUser.uid).get(const GetOptions(source: Source.cache));
          } catch (_) {}
        }
        if (userDoc != null && userDoc.exists && userDoc.data() != null) {
          final docOrgId = userDoc.data()?['orgId'] as String?;
          _currentOrgId = (docOrgId != null && docOrgId != 'default_org') ? docOrgId : 'org_${currentUser.uid}';
          final workspaceIds = userDoc.data()?['workspaceIds'] as List<dynamic>?;
          if (workspaceIds != null && workspaceIds.isNotEmpty) {
            final docWsId = workspaceIds.first as String;
            _currentWorkspaceId = (docWsId != 'default_workspace') ? docWsId : 'ws_${currentUser.uid}';
          }
          await settingsBox.put('current_user_orgId_${currentUser.uid}', _currentOrgId);
          await settingsBox.put('current_user_workspaceId_${currentUser.uid}', _currentWorkspaceId);
        }
      }

      // Load departments scoped by organizationId and workspaceId
      try {
        final deptsQuery = await firestore
            .collection('departments')
            .where('organizationId', isEqualTo: _currentOrgId)
            .where('workspaceId', isEqualTo: _currentWorkspaceId)
            .get();
        _departments = deptsQuery.docs.map((doc) => {
          'id': doc.id,
          'code': doc.data()['code'] as String? ?? '',
          'name': doc.data()['name'] as String? ?? '',
        }).toList();
      } catch (e) {
        debugPrint('Error loading departments: $e');
        _departments = [];
      }

      // Load cost centers scoped by organizationId and workspaceId
      try {
        final ccQuery = await firestore
            .collection('cost_centers')
            .where('organizationId', isEqualTo: _currentOrgId)
            .where('workspaceId', isEqualTo: _currentWorkspaceId)
            .get();
        _costCenters = ccQuery.docs.map((doc) => {
          'id': doc.id,
          'code': doc.data()['code'] as String? ?? '',
          'name': doc.data()['name'] as String? ?? '',
        }).toList();
      } catch (e) {
        debugPrint('Error loading cost centers: $e');
        _costCenters = [];
      }

      // Load locations scoped by organizationId and workspaceId
      try {
        final locQuery = await firestore
            .collection('locations')
            .where('organizationId', isEqualTo: _currentOrgId)
            .where('workspaceId', isEqualTo: _currentWorkspaceId)
            .get();
        _locations = locQuery.docs.map((doc) => {
          'id': doc.id,
          'name': doc.data()['name'] as String? ?? '',
          'resolvedAddress': doc.data()['resolvedAddress'] as String? ?? '',
          'latitude': (doc.data()['latitude'] ?? 0.0).toString(),
          'longitude': (doc.data()['longitude'] ?? 0.0).toString(),
        }).toList();
      } catch (e) {
        debugPrint('Error loading locations: $e');
        _locations = [];
      }

      // Load workspace users
      try {
        final usersQuery = await firestore
            .collection('users')
            .where('orgId', isEqualTo: _currentOrgId)
            .get();
        // Filter workspace users in memory to ensure they belong to this workspace
        _workspaceUsers = usersQuery.docs
            .map((doc) => UserModel.fromJson(doc.data()))
            .where((userModel) {
              final docData = usersQuery.docs.firstWhere((d) => d.id == userModel.id).data();
              final wIds = docData['workspaceIds'] as List<dynamic>?;
              return wIds == null || wIds.contains(_currentWorkspaceId);
            })
            .toList();
      } catch (e) {
        debugPrint('Error loading users: $e');
        _workspaceUsers = [];
      }

      // Ensure the currently logged-in user is always added as a custodian option
      if (currentUser != null && mounted) {
        final authState = context.read<AuthBloc>().state;
        if (authState is Authenticated) {
          final currentUserModel = UserModel(
            id: authState.user.id,
            email: authState.user.email,
            isEmailVerified: authState.user.isEmailVerified,
            orgId: authState.user.orgId,
            role: authState.user.role,
            firstName: authState.user.firstName,
            lastName: authState.user.lastName,
            jobTitle: authState.user.jobTitle,
            phone: authState.user.phone,
            profileComplete: authState.user.profileComplete,
            photoUrl: authState.user.photoUrl,
            passwordConfigured: authState.user.passwordConfigured,
            passwordPromptCompleted: authState.user.passwordPromptCompleted,
          );
          if (!_workspaceUsers.any((u) => u.id == currentUserModel.id)) {
            _workspaceUsers.add(currentUserModel);
          }
        }
      }

      // Pre-fill default custodian if it matches current user AND they exist in database
      if (currentUser != null && _selectedStakeholderUserId == null) {
        if (_workspaceUsers.any((u) => u.id == currentUser.uid)) {
          _selectedStakeholderUserId = currentUser.uid;
        }
      }

      setState(() {
        _isLoadingEnterpriseData = false;
      });
    } catch (e) {
      debugPrint('Error loading enterprise metadata: $e');
      _departments = [];
      _costCenters = [];
      _locations = [];
      _workspaceUsers = [];
      setState(() {
        _isLoadingEnterpriseData = false;
      });
    }
  }

  Future<void> _capturePhoto() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    try {
      final image = await _cameraController!.takePicture();
      setState(() {
        _capturedImages.add(File(image.path));
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error capturing photo: $e')),
      );
    }
  }

  Future<void> _selectPhotoFromFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image);
      if (result != null && result.files.single.path != null) {
        setState(() {
          _capturedImages.add(File(result.files.single.path!));
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking photo file: $e')),
      );
    }
  }

  Future<void> _pickAttachmentFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.any);
      if (result != null && result.files.single.path != null) {
        setState(() {
          _selectedFiles.add(File(result.files.single.path!));
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking attachment file: $e')),
      );
    }
  }

  Future<void> _captureGPS() async {
    setState(() => _isGettingLocation = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw 'Location services are disabled.';
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw 'Location permissions are denied.';
        }
      }
      if (permission == LocationPermission.deniedForever) {
        throw 'Location permissions are permanently denied.';
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });

      final connectivityResult = await Connectivity().checkConnectivity();
      final isOnline = connectivityResult.any((r) => r != ConnectivityResult.none);

      if (isOnline) {
        try {
          final client = HttpClient();
          client.userAgent = 'assets_management_app';
          final request = await client.getUrl(Uri.parse(
            'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}'
          ));
          final response = await request.close();
          final responseBody = await response.transform(utf8.decoder).join();
          final data = jsonDecode(responseBody);
          setState(() {
            _resolvedAddress = data['display_name'] as String?;
          });
        } catch (geocodingError) {
          debugPrint('Online Nominatim address lookup failed: $geocodingError');
          setState(() {
            _resolvedAddress = 'Coordinates: ${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
          });
        }
      } else {
        setState(() {
          _resolvedAddress = null; // Save only numeric coords offline
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('GPS capturing failed: $e')),
      );
    } finally {
      setState(() => _isGettingLocation = false);
    }
  }

  void _enterLocationManually() {
    final localizations = AppLocalizations.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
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
              Text(
                localizations?.translate('choose_manual_method') ?? 'Choose Manual Location Method',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE3F2FD),
                  child: Icon(Icons.map_outlined, color: AppColors.primary),
                ),
                title: Text(
                  localizations?.translate('select_on_map') ?? 'Select on Map',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(localizations?.translate('select_on_map_subtitle') ?? 'Pick point visually from interactive map'),
                onTap: () {
                  Navigator.pop(context);
                  _openMapPicker();
                },
              ),
              const Divider(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE8F5E9),
                  child: Icon(Icons.edit_location_alt_rounded, color: AppColors.success),
                ),
                title: Text(
                  localizations?.translate('enter_coordinates_manually') ?? 'Enter Coordinates Manually',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(localizations?.translate('enter_coords_subtitle') ?? 'Type Lat, Lon, and Address manually'),
                onTap: () {
                  Navigator.pop(context);
                  _showTextLocationFieldsDialog();
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openMapPicker() async {
    final LatLng? result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MapPickerScreen(
          initialLatitude: _latitude,
          initialLongitude: _longitude,
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
        _isGettingLocation = true;
      });

      // Automatically reverse geocode the selected coordinate
      try {
        final connectivityResult = await Connectivity().checkConnectivity();
        final isOnline = connectivityResult.any((r) => r != ConnectivityResult.none);

        if (isOnline) {
          final client = HttpClient();
          client.userAgent = 'assets_management_app';
          final request = await client.getUrl(Uri.parse(
            'https://nominatim.openstreetmap.org/reverse?format=json&lat=${result.latitude}&lon=${result.longitude}'
          ));
          final response = await request.close();
          final responseBody = await response.transform(utf8.decoder).join();
          final data = jsonDecode(responseBody);
          setState(() {
            _resolvedAddress = data['display_name'] as String?;
          });
        } else {
          setState(() {
            _resolvedAddress = 'Coordinates: ${result.latitude.toStringAsFixed(4)}, ${result.longitude.toStringAsFixed(4)}';
          });
        }
      } catch (e) {
        setState(() {
          _resolvedAddress = 'Coordinates: ${result.latitude.toStringAsFixed(4)}, ${result.longitude.toStringAsFixed(4)}';
        });
      } finally {
        setState(() {
          _isGettingLocation = false;
        });
      }
    }
  }

  void _showTextLocationFieldsDialog() {
    final localizations = AppLocalizations.of(context);
    final latController = TextEditingController(text: _latitude?.toString() ?? '');
    final lonController = TextEditingController(text: _longitude?.toString() ?? '');
    final addrController = TextEditingController(text: _resolvedAddress ?? '');

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            localizations?.translate('enter_location_manually') ?? 'Enter Location Manually',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: latController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: localizations?.translate('latitude_label') ?? 'Latitude',
                    hintText: 'e.g. 30.0444',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: lonController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: localizations?.translate('longitude_label') ?? 'Longitude',
                    hintText: 'e.g. 31.2357',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: addrController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: localizations?.translate('address_location_name') ?? 'Address / Location Name',
                    hintText: 'e.g. Cairo Office, Building B',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(localizations?.translate('cancel') ?? 'Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final lat = double.tryParse(latController.text);
                final lon = double.tryParse(lonController.text);
                final addr = addrController.text.trim();

                setState(() {
                  _latitude = lat;
                  _longitude = lon;
                  _resolvedAddress = addr.isNotEmpty ? addr : null;
                });
                Navigator.pop(context);
              },
              child: Text(localizations?.translate('save') ?? 'Save'),
            ),
          ],
        );
      },
    );
  }

  String? _validateCategoryNameMismatch(String name, String category) {
    final nameLower = name.toLowerCase();
    final catLower = category.toLowerCase().replaceAll(' ', '_');
    
    final mappings = {
      'it_equipment': ['laptop', 'computer', 'server', 'pc', 'monitor', 'keyboard', 'printer', 'mouse', 'screen', 'phone', 'desktop'],
      'furniture': ['desk', 'chair', 'table', 'sofa', 'cupboard', 'cabinet', 'shelf', 'furniture', 'credenza'],
      'machinery': ['forklift', 'drill', 'lathe', 'conveyor', 'pump', 'milling', 'compressor', 'turbine', 'machinery'],
      'vehicles': ['car', 'truck', 'van', 'vehicle', 'motorcycle', 'bike', 'bus', 'suv', 'sedan'],
      'buildings': ['office', 'warehouse', 'factory', 'building', 'tower', 'facility', 'apartment', 'house'],
      'generators': ['generator', 'alternator', 'dynamo'],
      'software': ['software', 'app', 'application', 'program', 'system', 'license', 'subscription'],
      'licenses': ['license', 'permit', 'subscription'],
      'patents': ['patent', 'invention', 'design'],
      'trademarks': ['trademark', 'brand', 'logo', 'copyright'],
      'intangibles': ['intangible', 'goodwill', 'franchise', 'software', 'license', 'patent', 'trademark'],
    };

    String? matchedCategoryKey;
    for (var entry in mappings.entries) {
      for (var keyword in entry.value) {
        if (nameLower.contains(keyword)) {
          matchedCategoryKey = entry.key;
          break;
        }
      }
      if (matchedCategoryKey != null) break;
    }

    if (matchedCategoryKey != null) {
      final catMap = {
        'it_equipment': 'IT Equipment',
        'furniture': 'Furniture',
        'machinery': 'Machinery',
        'vehicles': 'Vehicles',
        'buildings': 'Buildings',
        'generators': 'Generators',
        'software': 'Software',
        'licenses': 'Licenses',
        'patents': 'Patents',
        'trademarks': 'Trademarks',
        'intangibles': 'Intangibles',
      };
      
      final expectedCategory = catMap[matchedCategoryKey];
      final isIntangibleGroup = ['software', 'licenses', 'patents', 'trademarks', 'intangibles'];
      final isCurrentIntangible = isIntangibleGroup.contains(catLower);
      final isExpectedIntangible = isIntangibleGroup.contains(matchedCategoryKey);
      
      if (matchedCategoryKey != catLower && !(isCurrentIntangible && isExpectedIntangible)) {
        return 'The asset name suggests category "$expectedCategory" instead of "$category". Please verify your selection.';
      }
    }
    return null;
  }

  void _onCategoryChanged(String? category) {
    if (category == null) return;
    setState(() {
      _selectedCategory = category;
      if (category == 'IT Equipment') {
        _suggestedMethod = 'Straight-line';
        _suggestedLife = '3';
        _suggestedSalvage = '5';
        _suggestedUsageType = null;
      } else if (category == 'Furniture') {
        _suggestedMethod = 'Straight-line';
        _suggestedLife = '5';
        _suggestedSalvage = '10';
        _suggestedUsageType = null;
      } else if (category == 'Machinery') {
        _suggestedMethod = 'Double declining balance';
        _suggestedLife = '8';
        _suggestedSalvage = '5';
        _suggestedUsageType = 'PRODUCTION_UNITS';
      } else if (category == 'Vehicles') {
        _suggestedMethod = 'Double declining balance';
        _suggestedLife = '5';
        _suggestedSalvage = '15';
        _suggestedUsageType = 'METER_READINGS';
      } else if (category == 'Buildings') {
        _suggestedMethod = 'Straight-line';
        _suggestedLife = '25';
        _suggestedSalvage = '10';
        _suggestedUsageType = null;
      } else if (category == 'Generators') {
        _suggestedMethod = 'Units of Production';
        _suggestedLife = '7';
        _suggestedSalvage = '5';
        _suggestedUsageType = 'RUNNING_HOURS';
      } else {
        _suggestedMethod = 'Straight-line';
        _suggestedLife = '4';
        _suggestedSalvage = '0';
        _suggestedUsageType = null;
      }
    });
  }

  void _applySuggestions() {
    if (_suggestedMethod == null) return;
    setState(() {
      _selectedDepreciationMethod = _suggestedMethod;
      _usefulLifeController.text = _suggestedLife ?? '';
      _salvagePercentController.text = _suggestedSalvage ?? '';
      _selectedUsageType = _suggestedUsageType;
      if (_suggestedMethod == 'Units of Production' && _selectedUsageType == null) {
        _selectedUsageType = 'RUNNING_HOURS';
      }
    });
  }

  void _submitAsset() {
    final name = _assetNameController.text.trim();
    final valueText = _valueController.text.trim();
    final cost = double.tryParse(valueText) ?? 0.0;
    final category = _selectedCategory ?? 'Software';
    final localizations = AppLocalizations.of(context);

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizations?.translate('val_enter_asset_name') ?? 'Please enter asset name')),
      );
      return;
    }

    if (_selectedStakeholderUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizations?.translate('val_assign_custodian') ?? 'Please assign a stakeholder custodian')),
      );
      return;
    }

    if (cost <= 0.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizations?.translate('val_enter_valid_cost') ?? 'Please enter a valid cost/value')),
      );
      return;
    }

    if (_acquiredDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizations?.translate('val_select_acquired_date') ?? 'Please select acquired date')),
      );
      return;
    }

    if (_inServiceDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizations?.translate('val_select_in_service_date') ?? 'Please select in-service date')),
      );
      return;
    }

    final salvagePct = double.tryParse(_salvagePercentController.text) ?? 0.0;
    final salvageVal = cost * (salvagePct / 100.0);
    if (salvageVal >= cost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizations?.translate('val_salvage_less_cost') ?? 'Salvage value must be less than the asset cost')),
      );
      return;
    }

    final categoryMismatch = _validateCategoryNameMismatch(name, category);
    if (categoryMismatch != null) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(localizations?.translate('cat_mismatch_title') ?? 'Categorization Mismatch'),
          content: Text(categoryMismatch),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(localizations?.translate('cancel_button') ?? 'Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _submitAssetAfterCategoryValidation(name, cost, category);
              },
              child: Text(localizations?.translate('proceed_anyway') ?? 'Proceed Anyway'),
            ),
          ],
        ),
      );
      return;
    }

    _submitAssetAfterCategoryValidation(name, cost, category);
  }

  void _submitAssetAfterCategoryValidation(String name, double cost, String category) {
    final settingsBox = Hive.box('settings_box');
    final threshold = settingsBox.get('capitalization_threshold', defaultValue: 5000.0) as double;
    final localizations = AppLocalizations.of(context);

    if (cost >= threshold) {
      if (_selectedDepreciationMethod == null || _usefulLifeController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(localizations?.translate('val_capitalized_assets') ?? 'Please select Depreciation Method and Useful Life for capitalized assets.')),
        );
        return;
      }
    }

    if (cost < threshold) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(localizations?.translate('cap_threshold_warning_title') ?? 'Capitalization Threshold Warning'),
          content: Text(
            (localizations?.translate('cap_threshold_warning_desc') ?? 'The asset value ({cost}) is below the configured capitalization threshold of {threshold}. It will be immediately expensed and will not accrue depreciation. Do you wish to proceed?')
                .replaceFirst('{cost}', cost.toString())
                .replaceFirst('{threshold}', threshold.toString()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(localizations?.translate('cancel_button') ?? 'Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _doSubmit(name, cost, category, isExpensed: true);
              },
              child: Text(localizations?.translate('proceed_as_expense') ?? 'Proceed as Expense'),
            ),
          ],
        ),
      );
    } else {
      _doSubmit(name, cost, category, isExpensed: false);
    }
  }

  Future<void> _doSubmit(String name, double cost, String category, {required bool isExpensed}) async {
    setState(() => _isSubmitting = true);

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      final settingsBox = Hive.box('settings_box');
      if (currentUser != null) {
        final cachedOrgId = settingsBox.get('current_user_orgId_${currentUser.uid}') as String?;
        final cachedWorkspaceId = settingsBox.get('current_user_workspaceId_${currentUser.uid}') as String?;
        if (cachedOrgId != null && cachedOrgId != 'default_org') {
          _currentOrgId = cachedOrgId;
        } else {
          _currentOrgId = 'org_${currentUser.uid}';
        }
        if (cachedWorkspaceId != null && cachedWorkspaceId != 'default_workspace') {
          _currentWorkspaceId = cachedWorkspaceId;
        } else {
          _currentWorkspaceId = 'ws_${currentUser.uid}';
        }
      }

      final authState = context.read<AuthBloc>().state;
      String orgId = _currentOrgId;
      String workspaceId = _currentWorkspaceId;
      if (authState is Authenticated) {
        orgId = (authState.user.orgId != null && authState.user.orgId != 'default_org') ? authState.user.orgId! : _currentOrgId;
      }


      final now = DateTime.now();
      final dateStr = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

      final lifeYears = int.tryParse(_usefulLifeController.text) ?? 0;
      final salvagePct = double.tryParse(_salvagePercentController.text) ?? 0.0;
      final salvageVal = cost * (salvagePct / 100.0);
      final lifetimeUnits = double.tryParse(_lifetimeUnitsController.text);

      final acquiredDateStr = _acquiredDate != null 
          ? '${_acquiredDate!.day.toString().padLeft(2, '0')}/${_acquiredDate!.month.toString().padLeft(2, '0')}/${_acquiredDate!.year}'
          : dateStr;
      final inServiceDateStr = _inServiceDate != null 
          ? '${_inServiceDate!.day.toString().padLeft(2, '0')}/${_inServiceDate!.month.toString().padLeft(2, '0')}/${_inServiceDate!.year}'
          : dateStr;

      final assetId = widget.assetToEdit?.id ?? now.millisecondsSinceEpoch.toString();
      final qrIdentifier =
          widget.assetToEdit?.qrIdentifier ?? widget.initialQrIdentifier ?? assetId;

      // Check internet status for storage uploads
      final connectivityResult = await Connectivity().checkConnectivity();
      final isOnline = connectivityResult.any((r) => r != ConnectivityResult.none);
      
      final List<String> uploadedUrls = [];
      if (widget.assetToEdit?.photoUrls != null) {
        uploadedUrls.addAll(widget.assetToEdit!.photoUrls!);
      }
      String? primaryUrl = widget.assetToEdit?.primaryPhotoUrl;

      if (isOnline) {
        // Upload images
        final List<String> newUrls = [];
        for (int i = 0; i < _capturedImages.length; i++) {
          final file = _capturedImages[i];
          final url = await sl<StorageService>().uploadFile(
            filePath: file.path,
            destinationPath: 'assets/$assetId/photos/photo_${now.millisecondsSinceEpoch}_$i.jpg',
          );
          newUrls.add(url);
        }
        if (newUrls.isNotEmpty) {
          primaryUrl = newUrls.first;
          uploadedUrls.addAll(newUrls);
        }

        // Upload picked document files
        for (int i = 0; i < _selectedFiles.length; i++) {
          final file = _selectedFiles[i];
          final fileName = file.path.split('/').last;
          final url = await sl<StorageService>().uploadFile(
            filePath: file.path,
            destinationPath: 'assets/$assetId/attachments/${now.millisecondsSinceEpoch}_$fileName',
          );
          uploadedUrls.add(url);
        }
      } else {
        // Offline: save local paths as cache references
        final List<String> newUrls = [];
        for (var image in _capturedImages) {
          newUrls.add('file://${image.path}');
        }
        if (newUrls.isNotEmpty) {
          primaryUrl = newUrls.first;
          uploadedUrls.addAll(newUrls);
        }
        for (var file in _selectedFiles) {
          uploadedUrls.add('file://${file.path}');
        }
      }

      // Scoped counter-based asset code generation (Firestore Transaction online, TEMP offline)
      String assetCode;
      if (widget.assetToEdit != null) {
        assetCode = widget.assetToEdit!.assetCode;
      } else if (isOnline) {
        try {
          final firestore = FirebaseFirestore.instance;
          final counterDocRef = firestore.collection('counters').doc('${orgId}_$workspaceId');
          
          final int newCount = await firestore.runTransaction<int>((transaction) async {
            final snapshot = await transaction.get(counterDocRef);
            if (!snapshot.exists) {
              transaction.set(counterDocRef, {'assetCounter': 1});
              return 1;
            } else {
              final data = snapshot.data();
              final currentCounter = (data?['assetCounter'] as num?)?.toInt() ?? 0;
              final updatedCounter = currentCounter + 1;
              transaction.update(counterDocRef, {'assetCounter': updatedCounter});
              return updatedCounter;
            }
          });
          assetCode = 'AST-${newCount.toString().padLeft(5, '0')}';
        } catch (e) {
          // If transaction fails (e.g. timeout, network drop), fallback to TEMP code
          debugPrint('Online transaction failed, falling back to temporary code: $e');
          final now = DateTime.now();
          final datePart = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
          final timePart = '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
          final rand = math.Random();
          const chars = '0123456789ABCDEF';
          final suffix = List.generate(4, (_) => chars[rand.nextInt(16)]).join();
          assetCode = 'TEMP-AST-$datePart-$timePart-$suffix';
        }
      } else {
        // Offline: Generate unique high-entropy temporary code
        final now = DateTime.now();
        final datePart = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
        final timePart = '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
        final rand = math.Random();
        const chars = '0123456789ABCDEF';
        final suffix = List.generate(4, (_) => chars[rand.nextInt(16)]).join();
        assetCode = 'TEMP-AST-$datePart-$timePart-$suffix';
      }

      final asset = AssetEntity(
        id: assetId,
        assetCode: assetCode,
        name: name,
        category: category,
        categoryId: category.toLowerCase().replaceAll(' ', '_'),
        cost: cost,
        salvageValue: salvageVal,
        acquiredAt: acquiredDateStr,
        inServiceDate: inServiceDateStr,
        usefulLifeYears: lifeYears,
        depreciationMethod: _selectedDepreciationMethod ?? 'Straight-line',
        status: isExpensed ? 'Expensed' : _selectedStatus,
        organizationId: orgId,
        workspaceId: workspaceId,
        lifetimeUnits: _selectedDepreciationMethod == 'Units of Production' ? lifetimeUnits : null,
        usageType: _selectedDepreciationMethod == 'Units of Production' ? _selectedUsageType : null,
        currency: _selectedCurrency,
        departmentId: _selectedDeptId,
        costCenterId: _selectedCcId,
        locationId: _selectedLocId,
        stakeholderUserId: _selectedStakeholderUserId,
        latitude: _latitude,
        longitude: _longitude,
        resolvedAddress: _resolvedAddress,
        primaryPhotoUrl: primaryUrl,
        photoUrls: uploadedUrls.isNotEmpty ? uploadedUrls : null,
        ghostFlag: false,
        qrIdentifier: qrIdentifier,
      );

      if (!mounted) return;
      context.read<AssetsBloc>().add(AddAssetRequested(asset));
      setState(() => _isSubmitting = false);
      _showSuccessDialog(asset);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final localizations = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (localizations?.translate('failed_submit_asset') ?? 'Failed to submit asset: {error}')
                .replaceFirst('{error}', e.toString()),
          ),
        ),
      );
    }
  }

  void _showSuccessDialog(AssetEntity asset) {
    final localizations = AppLocalizations.of(context);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: Color(0xFFE8F5E9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_outline, size: 36, color: AppColors.success),
              ),
              const SizedBox(height: 16),
              Text(
                widget.assetToEdit != null
                    ? (localizations?.translate('update_complete') ?? 'Update Complete')
                    : (localizations?.translate('registration_complete') ?? 'Registration Complete'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 8),
              Text(
                widget.assetToEdit != null
                    ? (localizations?.translate('asset_updated_success') ?? 'Asset "{name}" updated successfully.').replaceFirst('{name}', asset.name)
                    : (localizations?.translate('asset_registered_success') ?? 'Asset "{name}" registered successfully.').replaceFirst('{name}', asset.name),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: QrImageView(
                  data: 'assets_management://asset?id=${asset.qrIdentifier ?? asset.id}',
                  version: QrVersions.auto,
                  size: 160.0,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                (localizations?.translate('scan_code') ?? 'Scan Code: {code}').replaceFirst('{code}', asset.assetCode),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.primary),
              ),
              const SizedBox(height: 4),
              Text(
                (localizations?.translate('qr_id') ?? 'QR ID: {id}').replaceFirst('{id}', asset.qrIdentifier ?? asset.id),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 16),
              _buildDialogDetailsRow(
                localizations?.translate('location_label') ?? 'Location',
                asset.resolvedAddress ?? (localizations?.translate('offline_mode_location') ?? 'Offline Mode (location stored offline)')
              ),
              _buildDialogDetailsRow(
                localizations?.translate('coordinates_label') ?? 'Coordinates',
                asset.latitude != null ? '${asset.latitude!.toStringAsFixed(4)}, ${asset.longitude!.toStringAsFixed(4)}' : (localizations?.translate('coordinates_not_recorded') ?? 'Not recorded')
              ),
              _buildDialogDetailsRow(
                localizations?.translate('stakeholder_id_label') ?? 'Stakeholder ID',
                asset.stakeholderUserId ?? (localizations?.translate('none_assigned') ?? 'None assigned')
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    Navigator.pop(context); // Close dialog
                    Navigator.pop(context, asset); // Return to list screen with updated asset
                  },
                  child: Text(
                    localizations?.translate('done') ?? 'Done',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDialogDetailsRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary, fontSize: 12)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(color: AppColors.textPrimary, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _assetNameController.dispose();
    _valueController.dispose();
    _usefulLifeController.dispose();
    _salvagePercentController.dispose();
    _lifetimeUnitsController.dispose();
    _tabController.dispose();
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _pickDate(
    BuildContext context, {
    required DateTime? initialDate,
    required ValueChanged<DateTime?> onSelected,
  }) async {
    final now = DateTime.now();
    final result = await showDatePicker(
      context: context,
      initialDate: initialDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );
    onSelected(result);
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.primary,
          ),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          widget.assetToEdit != null
              ? (localizations?.translate('edit_asset_title') ?? 'Edit Asset')
              : (localizations?.translate('register_asset_title') ?? 'Register Asset'),
          style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: _isLoadingEnterpriseData
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: AppResponsive.of(context).maxContentWidth),
                child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                MediaQuery.sizeOf(context).width < 360 ? 16 : 20,
                16,
                MediaQuery.sizeOf(context).width < 360 ? 16 : 20,
                16 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Progress Indicator
                  _buildProgressHeader(),
                  const SizedBox(height: 20),

                  // Step 1: Capture Photo & Identification
                  _buildWorkflowStepCard(
                    stepNumber: 1,
                    title: localizations?.translate('visual_identification') ?? 'Visual Identification',
                    subtitle: localizations?.translate('visual_identification_desc') ?? 'Capture asset snap and categorize correctly',
                    icon: Icons.camera_alt_outlined,
                    children: [
                      _buildCameraSnapshotSection(),
                      const SizedBox(height: 20),
                      Text(
                        '${localizations?.translate('asset_name') ?? 'Asset Name'} *',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      _RoundedInputField(
                        controller: _assetNameController,
                        hintText: localizations?.translate('asset_name_hint') ?? 'e.g. Dell Latitude Laptop',
                      ),
                      const SizedBox(height: 16),
                      Text(
                        localizations?.translate('asset_category') ?? 'Asset Category *',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      _DropdownField(
                        hintText: localizations?.translate('select_category') ?? 'Select category',
                        value: _selectedCategory,
                        items: _categoryOptions,
                        onChanged: _onCategoryChanged,
                        itemLabelBuilder: (val) => localizations?.localizeCategory(val) ?? val,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        localizations?.translate('asset_status') ?? 'Asset Status *',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      _DropdownField(
                        hintText: localizations?.translate('select_status') ?? 'Select status',
                        value: _selectedStatus,
                        items: _statusOptions,
                        onChanged: (val) => setState(() {
                          _selectedStatus = val ?? 'Active';
                          _isStatusManuallySelected = true;
                        }),
                        itemLabelBuilder: (val) => localizations?.translate('status_$val') ?? val,
                      ),
                    ],
                  ),

                  // Step 2: Custodian & Financial Valuation
                  _buildWorkflowStepCard(
                    stepNumber: 2,
                    title: localizations?.translate('custodian_valuation') ?? 'Custodian & Valuation',
                    subtitle: localizations?.translate('custodian_valuation_desc') ?? 'Assign responsible person and register asset value',
                    icon: Icons.person_outline_rounded,
                    children: [
                      Text(
                        localizations?.translate('assign_custodian') ?? 'Assign Custodian *',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        // ignore: deprecated_member_use
                        value: _selectedStakeholderUserId,
                        hint: Text(
                          _workspaceUsers.isEmpty
                              ? (localizations?.translate('no_custodians_configured') ?? 'No custodians configured')
                              : (localizations?.translate('select_custodian') ?? 'Select Custodian'),
                          overflow: TextOverflow.ellipsis,
                        ),
                        items: _workspaceUsers.isEmpty
                            ? null
                            : _workspaceUsers.map((u) {
                                return DropdownMenuItem(
                                  value: u.id,
                                  child: Text(
                                    u.email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                        onChanged: _workspaceUsers.isEmpty ? null : (value) => setState(() => _selectedStakeholderUserId = value),
                        decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 18)),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        localizations?.translate('asset_acquisition_cost') ?? 'Asset Acquisition Cost',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final isNarrow = constraints.maxWidth < 340;
                          final currency = SizedBox(
                            width: isNarrow ? double.infinity : 95,
                            child: _DropdownField(
                              hintText: localizations?.translate('currency') ?? 'Currency',
                              value: _selectedCurrency,
                              items: _currencyOptions,
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() => _selectedCurrency = value);
                                }
                              },
                            ),
                          );
                          final value = _RoundedInputField(
                            controller: _valueController,
                            hintText: 'e.g. 15000',
                            keyboardType: TextInputType.number,
                            onChanged: (val) => setState(() {}),
                          );
                          if (isNarrow) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                currency,
                                const SizedBox(height: 12),
                                value,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              currency,
                              const SizedBox(width: 12),
                              Expanded(child: value),
                            ],
                          );
                        },
                      ),
                    ],
                  ),

                  // Step 3: Physical Location Audit
                  _buildWorkflowStepCard(
                    stepNumber: 3,
                    title: localizations?.translate('physical_location_audit') ?? 'Physical Location Audit',
                    subtitle: localizations?.translate('gps_auto_acquired') ?? 'GPS coordinates auto-acquired for compliance',
                    icon: Icons.location_on_outlined,
                    children: [
                      _buildGPSLocationStatusCard(),
                      const SizedBox(height: 20),
                      Text(
                        localizations?.translate('location_site_optional') ?? 'Location / Site (Optional)',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        // ignore: deprecated_member_use
                        value: _selectedLocId,
                        hint: Text(
                          _locations.isEmpty
                              ? (localizations?.translate('no_locations_configured') ?? 'No locations configured')
                              : (localizations?.translate('select_location_site') ?? 'Select Location / Site'),
                          overflow: TextOverflow.ellipsis,
                        ),
                        items: _locations.isEmpty
                            ? null
                            : _locations.map((loc) {
                                return DropdownMenuItem(
                                  value: loc['id'],
                                  child: Text(
                                    loc['name'] ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                        onChanged: _locations.isEmpty ? null : (value) => setState(() => _selectedLocId = value),
                        decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 18)),
                      ),
                    ],
                  ),

                  // Collapsible Optional allocations and accounting sections
                  _buildCollapsibleSections(),

                  const SizedBox(height: 24),

                  // Save Action
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      elevation: 2,
                    ),
                      onPressed: _isSubmitting ? null : _submitAsset,
                      child: _isSubmitting
                          ? const Center(child: CircularProgressIndicator(color: Colors.white))
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                localizations?.translate('register_and_generate_qr') ?? 'Register & Generate QR',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
    );
  }

  Widget _buildProgressHeader() {
    final localizations = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          const Icon(Icons.assignment_turned_in_outlined, color: AppColors.primary, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizations?.translate('asset_registration_workflow') ?? 'Asset Registration Workflow',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  localizations?.translate('asset_registration_workflow_desc') ?? 'Fill in visual and custodian details. Accounting defaults are preset automatically.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkflowStepCard({
    required int stepNumber,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 20),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.border, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '$stepNumber',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(icon, color: AppColors.primary.withValues(alpha: 0.6), size: 22),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(color: AppColors.border, height: 1),
            ),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildCollapsibleSections() {
    final localizations = AppLocalizations.of(context);
    return Column(
      children: [
        // Optional Enterprise Mappings
        _CollapsibleSection(
          title: localizations?.translate('optional_enterprise_allocation') ?? 'Optional Enterprise Allocation',
          icon: Icons.business_outlined,
          initiallyExpanded: false,
          children: [
            Text(
              localizations?.translate('assign_department') ?? 'Assign Department',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              isExpanded: true,
              // ignore: deprecated_member_use
              value: _selectedDeptId,
              hint: Text(
                _departments.isEmpty
                    ? (localizations?.translate('no_departments_configured') ?? 'No departments configured')
                    : (localizations?.translate('select_department') ?? 'Select Department'),
                overflow: TextOverflow.ellipsis,
              ),
              items: _departments.isEmpty
                  ? null
                  : _departments.map((dept) {
                      return DropdownMenuItem(
                        value: dept['id'],
                        child: Text(
                          '${dept['code']} - ${dept['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
              onChanged: _departments.isEmpty ? null : (value) => setState(() => _selectedDeptId = value),
              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 18)),
            ),
            const SizedBox(height: 16),
            Text(
              localizations?.translate('assign_cost_center') ?? 'Assign Cost Center',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              isExpanded: true,
              // ignore: deprecated_member_use
              value: _selectedCcId,
              hint: Text(
                _costCenters.isEmpty
                    ? (localizations?.translate('no_cost_centers_configured') ?? 'No cost centers configured')
                    : (localizations?.translate('select_cost_center') ?? 'Select Cost Center'),
                overflow: TextOverflow.ellipsis,
              ),
              items: _costCenters.isEmpty
                  ? null
                  : _costCenters.map((cc) {
                      return DropdownMenuItem(
                        value: cc['id'],
                        child: Text(
                          '${cc['code']} - ${cc['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
              onChanged: _costCenters.isEmpty ? null : (value) => setState(() => _selectedCcId = value),
              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 18)),
            ),
          ],
        ),

        // Advanced Accounting Settings
        _CollapsibleSection(
          title: localizations?.translate('advanced_accounting_settings') ?? 'Advanced Accounting Settings (Auto-computed)',
          icon: Icons.account_balance_outlined,
          initiallyExpanded: false,
          children: [
            if (_suggestedMethod != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.primary.withValues(alpha: 0.12),
                      AppColors.primary.withValues(alpha: 0.04),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_outline_rounded, color: AppColors.primary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            localizations?.translate('suggested_by_category') ?? 'Suggested by category',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            (localizations?.translate('suggested_details_format') ?? 'Method: {method}\nUseful Life: {life} yrs | Salvage: {salvage}%')
                                .replaceFirst('{method}', _suggestedMethod ?? '')
                                .replaceFirst('{life}', _suggestedLife ?? '')
                                .replaceFirst('{salvage}', _suggestedSalvage ?? ''),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textPrimary,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: _applySuggestions,
                      child: Text(
                        localizations?.translate('apply_button') ?? 'Apply',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Text(
              localizations?.translate('depreciation_method_label') ?? 'Depreciation Method',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 6),
            _DropdownField(
              hintText: localizations?.translate('select_depreciation_method') ?? 'Select depreciation method',
              value: _selectedDepreciationMethod,
              items: _methodOptions,
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _selectedDepreciationMethod = value;
                    if (value == 'Units of Production' && _selectedUsageType == null) {
                      _selectedUsageType = 'RUNNING_HOURS';
                    }
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final usefulLifeField = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localizations?.translate('useful_life_years_label') ?? 'Useful Life (Years)',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    _RoundedInputField(
                      controller: _usefulLifeController,
                      hintText: localizations?.translate('years_hint') ?? 'Years',
                      keyboardType: TextInputType.number,
                    ),
                  ],
                );
                final salvageField = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      localizations?.translate('salvage_percent_label') ?? 'Salvage Percent (%)',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    _RoundedInputField(
                      controller: _salvagePercentController,
                      hintText: localizations?.translate('percent_hint') ?? 'Percent',
                      keyboardType: TextInputType.number,
                      onChanged: (val) => setState(() {}),
                    ),
                  ],
                );
                if (constraints.maxWidth < 360) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      usefulLifeField,
                      const SizedBox(height: 16),
                      salvageField,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: usefulLifeField),
                    const SizedBox(width: 12),
                    Expanded(child: salvageField),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            if ((double.tryParse(_valueController.text) ?? 0.0) > 0 &&
                (double.tryParse(_salvagePercentController.text) ?? 0.0) > 0)
              Padding(
                padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
                child: Text(
                  (localizations?.translate('calculated_salvage_value_format') ?? 'Calculated Salvage Value: {currency} {value} ({percent}%)')
                      .replaceFirst('{currency}', _selectedCurrency)
                      .replaceFirst('{value}', ((double.tryParse(_valueController.text) ?? 0.0) * (double.tryParse(_salvagePercentController.text) ?? 0.0) / 100.0).toStringAsFixed(0))
                      .replaceFirst('{percent}', (double.tryParse(_salvagePercentController.text) ?? 0.0).toString()),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            if (_selectedDepreciationMethod == 'Units of Production') ...[
              const SizedBox(height: 16),
              Text(
                localizations?.translate('lifetime_units_label') ?? 'Lifetime Units',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 6),
              _RoundedInputField(
                controller: _lifetimeUnitsController,
                hintText: localizations?.translate('lifetime_units_hint') ?? 'Lifetime units',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              Text(
                localizations?.translate('usage_metric_type_label') ?? 'Usage Metric Type',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 6),
              _DropdownField(
                hintText: localizations?.translate('usage_metric_type_hint') ?? 'Usage metric type',
                value: _selectedUsageType,
                items: _usageTypeOptions,
                onChanged: (value) => setState(() => _selectedUsageType = value),
              ),
            ],
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final acquired = _DatePickerField(
                  label: localizations?.translate('acquired_date_label') ?? 'Acquired Date',
                  date: _acquiredDate,
                  onTap: () => _pickDate(
                    context,
                    initialDate: _acquiredDate,
                    onSelected: (value) => setState(() => _acquiredDate = value),
                  ),
                );
                final inService = _DatePickerField(
                  label: localizations?.translate('in_service_date_label') ?? 'In Service Date',
                  date: _inServiceDate,
                  onTap: () => _pickDate(
                    context,
                    initialDate: _inServiceDate,
                    onSelected: (value) => setState(() => _inServiceDate = value),
                  ),
                );
                if (constraints.maxWidth < 360) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      acquired,
                      const SizedBox(height: 12),
                      inService,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: acquired),
                    const SizedBox(width: 12),
                    Expanded(child: inService),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            _DatePickerField(
              label: localizations?.translate('warranty_expiry_date_label') ?? 'Warranty expiry date',
              date: _warrantyExpiry,
              onTap: () => _pickDate(
                context,
                initialDate: _warrantyExpiry,
                onSelected: (value) => setState(() => _warrantyExpiry = value),
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final dateField = _DatePickerField(
                  label: localizations?.translate('malfunction_date_label') ?? 'Malfunction date',
                  date: _malfunctionDate,
                  enabled: _hasMalfunction,
                  onTap: () {
                    if (!_hasMalfunction) return;
                    _pickDate(
                      context,
                      initialDate: _malfunctionDate,
                      onSelected: (value) => setState(() => _malfunctionDate = value),
                    );
                  },
                );
                final toggle = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      localizations?.translate('malfunction_label') ?? 'Malfunction',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                    Switch(
                      value: _hasMalfunction,
                      activeThumbColor: AppColors.primary,
                      onChanged: (value) {
                        setState(() {
                          _hasMalfunction = value;
                          if (!value) {
                            _malfunctionDate = null;
                          }
                        });
                      },
                    ),
                  ],
                );
                if (constraints.maxWidth < 390) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      dateField,
                      const SizedBox(height: 12),
                      toggle,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: dateField),
                    const SizedBox(width: 12),
                    toggle,
                  ],
                );
              },
            ),
          ],
        ),

        // Evidence & Invoices
        _CollapsibleSection(
          title: localizations?.translate('evidence_invoices_optional') ?? 'Evidence & Invoices (Optional)',
          icon: Icons.attach_file_rounded,
          initiallyExpanded: false,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.surface,
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _pickAttachmentFile,
              icon: const Icon(Icons.attach_file),
              label: Text(localizations?.translate('select_invoice_receipt_file') ?? 'Select Invoice / Receipt File'),
            ),
            if (_selectedFiles.isNotEmpty) ...[
              const SizedBox(height: 12),
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _selectedFiles.length,
                itemBuilder: (context, index) {
                  final file = _selectedFiles[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.insert_drive_file, color: AppColors.primary),
                    title: Text(file.path.split('/').last, style: const TextStyle(fontSize: 13)),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => setState(() => _selectedFiles.removeAt(index)),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildCameraSnapshotSection() {
    final localizations = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          localizations?.translate('asset_image_snapshot') ?? 'Asset Image Snapshot',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 8),
        if (_isCameraInitialized)
          Container(
            height: 220,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CameraPreview(_cameraController!),
                  Positioned(
                    bottom: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: FloatingActionButton.small(
                        backgroundColor: AppColors.primary,
                        onPressed: _capturePhoto,
                        child: const Icon(Icons.camera_alt, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: AppColors.background,
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.camera_alt_outlined, size: 40, color: AppColors.textSecondary),
                const SizedBox(height: 8),
                Text(
                  localizations?.translate('device_camera_not_active') ?? 'Device camera not active',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _selectPhotoFromFile,
                  icon: const Icon(Icons.upload),
                  label: Text(localizations?.translate('upload_photo_file') ?? 'Upload Photo File'),
                ),
              ],
            ),
          ),
        if (_capturedImages.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            localizations?.translate('captured_snapshots') ?? 'Captured Snapshots',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 80,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _capturedImages.length,
              itemBuilder: (context, index) {
                return Stack(
                  children: [
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.file(_capturedImages[index], fit: BoxFit.cover),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: GestureDetector(
                        onTap: () => setState(() => _capturedImages.removeAt(index)),
                        child: Container(
                          decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                          padding: const EdgeInsets.all(2),
                          child: const Icon(Icons.close, size: 12, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGPSLocationStatusCard() {
    final localizations = AppLocalizations.of(context);
    final hasCoords = _latitude != null && _longitude != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasCoords ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasCoords ? const Color(0xFFC8E6C9) : const Color(0xFFFFE0B2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasCoords ? Icons.check_circle : Icons.warning_amber_rounded,
                color: hasCoords ? AppColors.success : const Color(0xFFE65100),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                hasCoords
                    ? (localizations?.translate('gps_acquired') ?? 'GPS Location Acquired')
                    : (localizations?.translate('acquiring_location') ?? 'Acquiring Location...'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: hasCoords ? AppColors.success : const Color(0xFFE65100),
                ),
              ),
              if (_isGettingLocation) ...[
                const SizedBox(width: 12),
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (hasCoords) ...[
            Row(
              children: [
                const Text('Lat: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.textSecondary)),
                Text(_latitude!.toStringAsFixed(6), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textPrimary)),
                const SizedBox(width: 16),
                const Text('Lon: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.textSecondary)),
                Text(_longitude!.toStringAsFixed(6), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textPrimary)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _resolvedAddress ?? (localizations?.translate('offline_mode_location') ?? 'Offline Mode (location stored offline)'),
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.4),
                  ),
                ),
              ],
            ),
          ] else ...[
            Text(
              localizations?.translate('location_services_fetching') ?? 'Location services are fetching coordinates automatically.',
              style: const TextStyle(fontSize: 12, color: Color(0xFFE65100)),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onPressed: _isGettingLocation ? null : _captureGPS,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(
                    _isGettingLocation
                        ? (localizations?.translate('refreshing') ?? 'Refreshing...')
                        : (localizations?.translate('force_refresh_coordinates') ?? 'Force Refresh'),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onPressed: _enterLocationManually,
                  icon: const Icon(Icons.edit_location_alt_rounded, size: 16),
                  label: Text(
                    localizations?.translate('enter_manually_btn') ?? 'Enter Manually',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CollapsibleSection extends StatefulWidget {
  const _CollapsibleSection({
    required this.title,
    required this.icon,
    required this.children,
    this.initiallyExpanded = false,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  State<_CollapsibleSection> createState() => _CollapsibleSectionState();
}

class _CollapsibleSectionState extends State<_CollapsibleSection> {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Column(
        children: [
          ListTile(
            leading: Icon(widget.icon, color: AppColors.primary),
            title: Text(
              widget.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary),
            ),
            trailing: Icon(
              _isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              color: AppColors.textSecondary,
            ),
            onTap: () => setState(() => _isExpanded = !_isExpanded),
          ),
          if (_isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.children,
              ),
            ),
        ],
      ),
    );
  }
}

class _RoundedInputField extends StatelessWidget {
  const _RoundedInputField({
    required this.hintText,
    this.controller,
    this.keyboardType,
    this.onChanged,
  });

  final String hintText;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hintText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 18,
        ),
      ),
    );
  }
}

class _DropdownField extends StatelessWidget {
  const _DropdownField({
    required this.hintText,
    required this.items,
    this.value,
    this.onChanged,
    this.itemLabelBuilder,
  });

  final String hintText;
  final List<String> items;
  final String? value;
  final ValueChanged<String?>? onChanged;
  final String Function(String)? itemLabelBuilder;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      // ignore: deprecated_member_use
      value: value,
      onChanged: onChanged,
      items: items
          .map((item) => DropdownMenuItem(
                value: item,
                child: Text(
                  itemLabelBuilder != null ? itemLabelBuilder!(item) : item,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ))
          .toList(),
      decoration: InputDecoration(
        hintText: hintText,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  const _DatePickerField({
    required this.label,
    required this.date,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final DateTime? date;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final hasValue = date != null;
    final displayText = hasValue ? _formatDate(date!) : '';
    final textColor = hasValue
        ? AppColors.textPrimary
        : AppColors.textSecondary;

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: InputDecorator(
        isEmpty: !hasValue,
        decoration: InputDecoration(
          hintText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 18,
          ),
          enabled: enabled,
        ),
        child: hasValue
            ? Text(
                displayText,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: enabled ? textColor : AppColors.textSecondary,
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

class MapPickerScreen extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;

  const MapPickerScreen({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  });

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  late LatLng _selectedLatLng;
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final Dio _dio = Dio();
  
  List<dynamic> _searchResults = [];
  bool _isSearching = false;
  bool _isLocatingUser = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _selectedLatLng = LatLng(
      widget.initialLatitude ?? 30.0444,
      widget.initialLongitude ?? 31.2357,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchAddress(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    try {
      final response = await _dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'q': query,
          'format': 'json',
          'limit': 5,
          'accept-language': 'en,ar',
        },
        options: Options(
          headers: {
            'User-Agent': 'com.worldassets.management',
          },
        ),
      );

      if (response.statusCode == 200 && response.data is List) {
        setState(() {
          _searchResults = response.data;
          _isSearching = false;
        });
      } else {
        setState(() {
          _isSearching = false;
        });
      }
    } catch (e) {
      debugPrint('Error searching address: $e');
      setState(() {
        _isSearching = false;
      });
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce != null) {
      _debounce!.cancel();
    }
    // Simple delay implementation using Future
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted && _searchController.text == query) {
        _searchAddress(query);
      }
    });
  }

  Future<void> _getUserLocation() async {
    setState(() {
      _isLocatingUser = true;
    });

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        final userLatLng = LatLng(position.latitude, position.longitude);
        
        setState(() {
          _selectedLatLng = userLatLng;
          _isLocatingUser = false;
        });

        _mapController.move(userLatLng, 16.0);
      } else {
        setState(() {
          _isLocatingUser = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Location permission denied.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error getting user location: $e');
      setState(() {
        _isLocatingUser = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          localizations?.translate('select_on_map') ?? 'Select on Map',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.textPrimary),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.primary),
          onPressed: () => Navigator.pop(context),
        ),
        elevation: 0,
        backgroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // The Map
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedLatLng,
              initialZoom: 13.0,
              onTap: (tapPosition, point) {
                setState(() {
                  _selectedLatLng = point;
                  // Close search results on map tap
                  _searchResults = [];
                  FocusScope.of(context).unfocus();
                });
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png',
                subdomains: const ['a', 'b', 'c', 'd'],
                userAgentPackageName: 'com.worldassets.management',
              ),
              MarkerLayer(
                markers: [
                  // Pulsing background effect
                  Marker(
                    point: _selectedLatLng,
                    width: 80,
                    height: 80,
                    child: Center(
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  // The main Pin
                  Marker(
                    point: _selectedLatLng,
                    width: 80,
                    height: 80,
                    child: const Center(
                      child: Icon(
                        Icons.location_on_rounded,
                        color: AppColors.primary,
                        size: 44,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Floating Search Bar & Results
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: localizations?.translate('search_location') ?? 'Search location or address...',
                      hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
                      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(12.0),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                              ),
                            )
                          : _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, color: Colors.grey),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchResults = [];
                                    });
                                  },
                                )
                              : null,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    ),
                  ),
                ),
                
                // Search Results Dropdown List
                if (_searchResults.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    constraints: const BoxConstraints(maxHeight: 240),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        itemCount: _searchResults.length,
                        separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.border),
                        itemBuilder: (context, index) {
                          final item = _searchResults[index];
                          final displayName = item['display_name'] ?? '';
                          return ListTile(
                            leading: const Icon(Icons.location_on_outlined, color: AppColors.textSecondary),
                            title: Text(
                              displayName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
                            ),
                            onTap: () {
                              final lat = double.tryParse(item['lat'] ?? '');
                              final lon = double.tryParse(item['lon'] ?? '');
                              if (lat != null && lon != null) {
                                final targetLatLng = LatLng(lat, lon);
                                setState(() {
                                  _selectedLatLng = targetLatLng;
                                  _searchResults = [];
                                  _searchController.text = displayName;
                                });
                                _mapController.move(targetLatLng, 16.0);
                                FocusScope.of(context).unfocus();
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // My Location Button
          Positioned(
            bottom: 112,
            right: 16,
            child: FloatingActionButton(
              mini: true,
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primary,
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onPressed: _isLocatingUser ? null : _getUserLocation,
              child: _isLocatingUser
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),

          // Confirm Button Card
          Positioned(
            bottom: 24,
            left: 24,
            right: 24,
            child: Container(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                onPressed: () {
                  Navigator.pop(context, _selectedLatLng);
                },
                icon: const Icon(Icons.check_circle_rounded),
                label: Text(
                  localizations?.translate('select_this_location') ?? 'Select This Location',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

