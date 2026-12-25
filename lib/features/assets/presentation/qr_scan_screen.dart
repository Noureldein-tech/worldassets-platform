import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:assets_management/core/localization/app_localizations.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/rbac/role_permissions.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../auth/presentation/bloc/auth_state.dart';
import '../../auth/data/models/user_model.dart';
import '../domain/entities/asset_entity.dart';
import '../domain/entities/audit_log_entity.dart';
import 'bloc/assets_bloc.dart';
import 'bloc/assets_event.dart';
import 'bloc/assets_state.dart';
import 'bloc/operational_bloc.dart';
import 'bloc/operational_event.dart';
import 'asset_detail_screen.dart';
import 'asset_registration_screen.dart';

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _isProcessingCode = false;
  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    context.read<AssetsBloc>().add(FetchAssets());
    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scannerController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessingCode) return;
    final barcode = capture.barcodes.firstOrNull;
    if (barcode == null || barcode.rawValue == null) return;

    HapticFeedback.mediumImpact();
    setState(() => _isProcessingCode = true);
    _scannerController.stop();
    _processScannedCode(barcode.rawValue!.trim());
  }

  String _extractStoredIdentifier(String rawValue) {
    var lookup = rawValue.trim();
    if (lookup.isEmpty) return lookup;

    try {
      final uri = Uri.parse(lookup);
      final id = uri.queryParameters['id'] ??
          uri.queryParameters['qr'] ??
          uri.queryParameters['qrIdentifier'] ??
          uri.queryParameters['assetId'];
      if (id != null && id.trim().isNotEmpty) {
        return id.trim();
      }
      if ((uri.scheme == 'worldassets' || uri.scheme == 'assets_management') &&
          uri.pathSegments.isNotEmpty) {
        return uri.pathSegments.last.trim();
      }
    } catch (_) {}

    const prefixes = ['WAQR:', 'QR:', 'ASSET_ID:', 'ASSET:'];
    for (final prefix in prefixes) {
      if (lookup.toUpperCase().startsWith(prefix)) {
        return lookup.substring(prefix.length).trim();
      }
    }

    return lookup;
  }

  /// Robust asset lookup. New QR labels use qrIdentifier; legacy labels can
  /// still resolve by document id or asset code.
  AssetEntity? _findAsset(List<AssetEntity> assets, String rawValue) {
    final lookup = _extractStoredIdentifier(rawValue);
    final lookupLower = lookup.toLowerCase();

    var idx = assets.indexWhere((e) => (e.qrIdentifier ?? e.id) == lookup);
    if (idx != -1) return assets[idx];

    idx = assets.indexWhere(
      (e) => (e.qrIdentifier ?? e.id).toLowerCase().trim() == lookupLower,
    );
    if (idx != -1) return assets[idx];

    idx = assets.indexWhere((e) => e.id == lookup);
    if (idx != -1) return assets[idx];

    // 2. Case-insensitive id
    idx = assets.indexWhere((e) => e.id.toLowerCase() == lookupLower);
    if (idx != -1) return assets[idx];

    // 3. Exact assetCode
    idx = assets.indexWhere((e) => e.assetCode == lookup);
    if (idx != -1) return assets[idx];

    // 4. Case-insensitive assetCode
    idx = assets.indexWhere(
        (e) => e.assetCode.toLowerCase().trim() == lookupLower);
    if (idx != -1) return assets[idx];

    // 5. Partial contains (last resort for legacy codes)
    idx = assets.indexWhere(
        (e) => e.assetCode.toLowerCase().contains(lookupLower) ||
            lookupLower.contains(e.assetCode.toLowerCase()));
    if (idx != -1) return assets[idx];

    return null;
  }

  Future<void> _processScannedCode(String scannedValue) async {
    final localizations = AppLocalizations.of(context)!;
    final assetsState = context.read<AssetsBloc>().state;
    if (assetsState is! AssetsLoaded) {
      _showErrorSnackBar(localizations.translate('assets_db_not_loaded'));
      _resumeScanning();
      return;
    }

    final asset = _findAsset(assetsState.assets, scannedValue);

    if (asset == null) {
      // Show "not found" with option to enter manually
      _showNotFoundDialog(scannedValue, assetsState.assets);
      return;
    }

    await _performCheckIn(asset);
  }

  Future<void> _performCheckIn(AssetEntity asset) async {
    final localizations = AppLocalizations.of(context)!;
    final authState = context.read<AuthBloc>().state;
    String userRole = '';
    if (authState is Authenticated) {
      userRole = authState.user.role?.toLowerCase() ?? '';
    }

    if (!RolePermissions.canVerifyQr(userRole)) {
      final roleKey = 'role_${authState is Authenticated ? authState.user.role : "User"}';
      final translatedRole = localizations.translate(roleKey) == roleKey ? userRole : localizations.translate(roleKey);
      _showErrorSnackBar(
          localizations.translate('unauthorized_verify_role').replaceAll('{role}', translatedRole));
      _resumeScanning();
      return;
    }

    // Lookup stakeholder from Firestore
    UserModel? stakeholder;
    if (asset.stakeholderUserId != null) {
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(asset.stakeholderUserId)
            .get();
        if (userDoc.exists && userDoc.data() != null) {
          stakeholder = UserModel.fromJson(userDoc.data()!);
        }
      } catch (e) {
        debugPrint('Stakeholder lookup failed: $e');
      }
    }

    final now = DateTime.now();
    final updatedAsset = AssetEntity(
      id: asset.id,
      assetCode: asset.assetCode,
      name: asset.name,
      category: asset.category,
      categoryId: asset.categoryId,
      cost: asset.cost,
      salvageValue: asset.salvageValue,
      acquiredAt: asset.acquiredAt,
      inServiceDate: asset.inServiceDate,
      usefulLifeYears: asset.usefulLifeYears,
      depreciationMethod: asset.depreciationMethod,
      locationId: asset.locationId,
      status: asset.status == 'Draft' ? 'Active' : asset.status,
      parentAssetId: asset.parentAssetId,
      organizationId: asset.organizationId,
      workspaceId: asset.workspaceId,
      lastModifiedTimestamp: now.millisecondsSinceEpoch,
      lifetimeUnits: asset.lifetimeUnits,
      usageType: asset.usageType,
      currency: asset.currency,
      departmentId: asset.departmentId,
      costCenterId: asset.costCenterId,
      stakeholderUserId: asset.stakeholderUserId,
      latitude: asset.latitude,
      longitude: asset.longitude,
      resolvedAddress: asset.resolvedAddress,
      primaryPhotoUrl: asset.primaryPhotoUrl,
      photoUrls: asset.photoUrls,
      lastVerifiedDate:
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}',
      ghostFlag: false,
      qrIdentifier: asset.qrIdentifier ?? asset.id,
    );

    if (!mounted) return;
    context.read<AssetsBloc>().add(AddAssetRequested(updatedAsset));

    String auditorUid = 'system';
    String orgId = asset.organizationId;
    String wsId = asset.workspaceId;
    if (authState is Authenticated) {
      auditorUid = authState.user.id;
      orgId = authState.user.orgId ?? asset.organizationId;
    } else {
      auditorUid = FirebaseAuth.instance.currentUser?.uid ?? 'system';
    }

    final auditLog = AuditLogEntity(
      id: now.millisecondsSinceEpoch.toString(),
      userId: auditorUid,
      action: 'QR_CHECK_IN',
      timestamp: now.millisecondsSinceEpoch,
      details:
          'Physical asset verification scan completed. Code: ${asset.assetCode}',
      entityId: asset.id,
      entityType: 'Asset',
      organizationId: orgId,
      workspaceId: wsId,
    );
    context.read<OperationalBloc>().add(AddAuditLogRequested(auditLog));

    _showSuccessDialog(asset, stakeholder);
  }

  void _resumeScanning() {
    if (!mounted) return;
    setState(() => _isProcessingCode = false);
    _scannerController.start();
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  /// Shows when a scanned QR code doesn't match any asset —
  /// lets the user type the asset code manually as a fallback.
  bool _canRegisterFromScan() {
    final authState = context.read<AuthBloc>().state;
    final role = authState is Authenticated ? authState.user.role : null;
    return RolePermissions.canRegisterAssets(role);
  }

  void _showNotFoundDialog(String scannedRaw, List<AssetEntity> assets) {
    final localizations = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: scannedRaw);
    final canRegister = _canRegisterFromScan();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              const Icon(Icons.qr_code_scanner_rounded,
                  color: AppColors.danger, size: 26),
              const SizedBox(width: 10),
              Flexible(
                child: Text(localizations.translate('asset_not_found'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 420,
              maxHeight: MediaQuery.sizeOf(context).height * 0.58,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    canRegister
                        ? localizations.translate('asset_not_found_explain_can_register').replaceAll('{value}', scannedRaw)
                        : localizations.translate('asset_not_found_explain_no_register').replaceAll('{value}', scannedRaw),
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                     controller: controller,
                     autofocus: true,
                     textCapitalization: TextCapitalization.characters,
                     decoration: InputDecoration(
                       labelText: localizations.translate('qr_id_asset_code_label'),
                       prefixIcon: const Icon(Icons.edit_outlined),
                       border: OutlineInputBorder(
                           borderRadius: BorderRadius.circular(12)),
                     ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _resumeScanning();
              },
              child: Text(localizations.translate('cancel_button'),
                  style: const TextStyle(color: AppColors.textSecondary)),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.search_rounded, size: 18),
              label: Text(localizations.translate('find_asset')),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                final manualCode = controller.text.trim();
                Navigator.of(ctx).pop();
                if (manualCode.isEmpty) {
                  _resumeScanning();
                  return;
                }
                final found = _findAsset(assets, manualCode);
                if (found == null) {
                  _showErrorSnackBar(
                      localizations.translate('no_asset_found_for_code').replaceAll('{code}', manualCode));
                  _resumeScanning();
                } else {
                  _performCheckIn(found);
                }
              },
            ),
            if (canRegister)
              TextButton.icon(
                icon: const Icon(Icons.app_registration_rounded, size: 18),
                label: Text(localizations.translate('register_new')),
                onPressed: () {
                  final qrId = _extractStoredIdentifier(controller.text.trim());
                  Navigator.of(ctx).pop();
                  setState(() => _isProcessingCode = false);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => AssetRegistrationScreen(
                        initialQrIdentifier: qrId.isEmpty ? null : qrId,
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }  void _showSuccessDialog(AssetEntity asset, UserModel? stakeholder) {
    final localizations = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: AppColors.success, size: 28),
              const SizedBox(width: 12),
              Flexible(
                child: Text(localizations.translate('verification_success'),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(localizations.translate('asset_name_label').replaceAll('{name}', asset.name),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 6),
                Text(localizations.translate('asset_code_label').replaceAll('{code}', asset.assetCode),
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 13)),
                Text(localizations.translate('category_label').replaceAll('{category}', localizations.translate('category_${asset.category.replaceAll(' ', '_')}')),
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 13)),
                const SizedBox(height: 16),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 12),
                Text(localizations.translate('stakeholder_details'),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppColors.primary)),
                const SizedBox(height: 6),
                if (stakeholder != null) ...[
                  Text('${localizations.translate('email')}: ${stakeholder.email}',
                       style: const TextStyle(fontSize: 13)),
                  Text('${localizations.translate('role_label')}: ${localizations.translate('role_${stakeholder.role ?? 'User'}')}',
                       style: const TextStyle(fontSize: 13)),
                ] else ...[
                  Text(localizations.translate('no_stakeholder_assigned'),
                      style: const TextStyle(
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          color: AppColors.textSecondary)),
                ],
                const SizedBox(height: 16),
                Text(localizations.translate('physical_checkin_success'),
                    style: const TextStyle(fontSize: 12, color: Colors.green)),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _resumeScanning();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(localizations.translate('dismiss')),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                setState(() => _isProcessingCode = false);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => AssetDetailScreen(asset: asset),
                  ),
                );
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(localizations.translate('open_asset')),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: Colors.black87,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(localizations.translate('scan_qr_code'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        centerTitle: true,
        actions: [
          // Torch toggle
          IconButton(
            icon: Icon(
              _torchOn ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded,
              color: _torchOn ? Colors.amber : Colors.white54,
            ),
            onPressed: () {
              setState(() => _torchOn = !_torchOn);
              _scannerController.toggleTorch();
            },
          ),
          // Manual entry
          IconButton(
            icon: const Icon(Icons.keyboard_alt_outlined, color: Colors.white),
            tooltip: localizations.translate('enter_code_manually'),
            onPressed: () {
              _scannerController.stop();
              final assetsState = context.read<AssetsBloc>().state;
              if (assetsState is AssetsLoaded) {
                _showNotFoundDialog('', assetsState.assets);
              } else {
                _showErrorSnackBar(localizations.translate('assets_not_loaded_yet'));
                _scannerController.start();
              }
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final shortSide = constraints.biggest.shortestSide;
          final heightBound = constraints.maxHeight * 0.56;
          final maxScanSize = heightBound.clamp(180.0, 320.0).toDouble();
          final scanAreaSize =
              (shortSide * 0.68).clamp(180.0, maxScanSize).toDouble();

          return Stack(
            children: [
              Positioned.fill(
                child: MobileScanner(
                  controller: _scannerController,
                  onDetect: _onDetect,
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _ScanOverlayPainter(
                    scanAreaSize: scanAreaSize,
                    screenSize: constraints.biggest,
                  ),
                ),
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: scanAreaSize,
                          height: scanAreaSize,
                          child: Stack(
                            children: [
                              ..._buildCorners(scanAreaSize),
                              AnimatedBuilder(
                                animation: _animationController,
                                builder: (context, child) {
                                  return Positioned(
                                    top: 16 +
                                        (scanAreaSize - 60) *
                                            _animationController.value,
                                    left: 20,
                                    right: 20,
                                    child: Container(
                                      height: 2.5,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(colors: [
                                          Colors.transparent,
                                          AppColors.danger,
                                          AppColors.danger,
                                          Colors.transparent,
                                        ]),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColors.danger
                                                .withValues(alpha: 0.7),
                                            blurRadius: 10,
                                            spreadRadius: 3,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        child: Text(
                          localizations.translate('position_qr_instruction'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_isProcessingCode)
                Positioned.fill(
                  child: Container(
                    color: Colors.black45,
                    child: const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildCorners(double size) {
    const cornerSize = 28.0;
    const thickness = 4.0;
    const color = Colors.white;
    return [
      // Top-left
      Positioned(
        top: 0, left: 0,
        child: _Corner(size: cornerSize, thickness: thickness, color: color,
            top: true, left: true),
      ),
      // Top-right
      Positioned(
        top: 0, right: 0,
        child: _Corner(size: cornerSize, thickness: thickness, color: color,
            top: true, left: false),
      ),
      // Bottom-left
      Positioned(
        bottom: 0, left: 0,
        child: _Corner(size: cornerSize, thickness: thickness, color: color,
            top: false, left: true),
      ),
      // Bottom-right
      Positioned(
        bottom: 0, right: 0,
        child: _Corner(size: cornerSize, thickness: thickness, color: color,
            top: false, left: false),
      ),
    ];
  }
}

/// Corner bracket widget
class _Corner extends StatelessWidget {
  const _Corner({
    required this.size,
    required this.thickness,
    required this.color,
    required this.top,
    required this.left,
  });
  final double size, thickness;
  final Color color;
  final bool top, left;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CornerPainter(
            size: size, thickness: thickness, color: color, top: top, left: left),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter({
    required this.size,
    required this.thickness,
    required this.color,
    required this.top,
    required this.left,
  });
  final double size, thickness;
  final Color color;
  final bool top, left;

  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    if (top && left) {
      path.moveTo(0, size);
      path.lineTo(0, 0);
      path.lineTo(size, 0);
    } else if (top && !left) {
      path.moveTo(0, 0);
      path.lineTo(size, 0);
      path.lineTo(size, size);
    } else if (!top && left) {
      path.moveTo(0, 0);
      path.lineTo(0, size);
      path.lineTo(size, size);
    } else {
      path.moveTo(0, size);
      path.lineTo(size, size);
      path.lineTo(size, 0);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Dark overlay with transparent scan window
class _ScanOverlayPainter extends CustomPainter {
  const _ScanOverlayPainter({
    required this.scanAreaSize,
    required this.screenSize,
  });
  final double scanAreaSize;
  final Size screenSize;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withValues(alpha: 0.55);
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCenter(
        center: center, width: scanAreaSize, height: scanAreaSize);

    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height)),
        Path()
          ..addRRect(
              RRect.fromRectAndRadius(rect, const Radius.circular(16))),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
