import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:hive/hive.dart';
import '../models/user_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';

abstract class AuthRemoteDataSource {
  Future<UserModel> login({required String email, required String password});
  Future<UserModel> signUp({required String email, required String password});
  Future<void> logout();
  Future<UserModel?> getCurrentUser();
  Future<void> sendPasswordResetEmail(String email);
  Future<void> updateUserProfile({
    required String uid,
    required String firstName,
    required String lastName,
    required String jobTitle,
    required String phone,
    String? photoUrl,
  });

  // Social Sign-In
  Future<UserModel> signInWithGoogle();
  Future<UserModel> signInWithApple();

  // Cloud Functions backend-driven auth
  Future<void> sendEmailOtp(String email);
  Future<bool> verifyEmailOtp({required String email, required String otp});
  Future<UserModel> completeRegistration({required String email, required String password});
  Future<void> linkPasswordForGoogleUser({required String password});
  Future<void> skipSecureAccountPrompt({required String uid});
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final FirebaseAuth firebaseAuth;
  final FirebaseFirestore firestore;
  final GoogleSignIn googleSignIn;
  final Dio dio;

  AuthRemoteDataSourceImpl({
    required this.firebaseAuth,
    required this.firestore,
    required this.googleSignIn,
    required this.dio,
  });

  // ─── Email / Password ────────────────────────────────────────────────────

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    await firebaseAuth.sendPasswordResetEmail(email: email);
  }

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final userCredential = await firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return await _getUserFromFirestore(userCredential.user!);
  }

  @override
  Future<UserModel> signUp({
    required String email,
    required String password,
  }) async {
    User? user = firebaseAuth.currentUser;
    if (user != null && user.email == email) {
      await user.updatePassword(password);
    } else {
      final userCredential = await firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      user = userCredential.user;
    }

    final defaultOrgId = 'org_${user!.uid}';
    final defaultWorkspaceId = 'ws_${user.uid}';
    final resolved = await _resolveUserOrgAndRole(email, defaultOrgId, [defaultWorkspaceId]);

    final userModel = UserModel(
      id: user.uid,
      email: user.email ?? '',
      isEmailVerified: user.emailVerified,
      orgId: resolved['orgId'] as String,
      role: resolved['role'] as String,
    );

    final json = userModel.toJson();
    json['workspaceIds'] = resolved['workspaceIds'];

    await firestore
        .collection('users')
        .doc(userModel.id)
        .set(json);

    final box = Hive.box('settings_box');
    await box.put('current_user_orgId_${userModel.id}', userModel.orgId ?? 'org_${userModel.id}');
    await box.put('current_user_workspaceId_${userModel.id}', (resolved['workspaceIds'] as List).isNotEmpty ? (resolved['workspaceIds'] as List)[0] as String : 'ws_${userModel.id}');

    return userModel;
  }

  @override
  Future<void> logout() async {
    final uid = firebaseAuth.currentUser?.uid;
    await Future.wait([
      firebaseAuth.signOut(),
      googleSignIn.signOut(),
    ]);
    final box = Hive.box('settings_box');
    if (uid != null) {
      await box.delete('current_user_orgId_$uid');
      await box.delete('current_user_workspaceId_$uid');
    }
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    final user = firebaseAuth.currentUser;
    if (user != null) {
      if (!user.emailVerified) {
        await logout();
        return null;
      }
      try {
        final doc = await firestore.collection('users').doc(user.uid).get();
        if (doc.exists && doc.data() != null) {
          UserModel userModel = UserModel.fromJson(doc.data()!);
          final workspaceIds = doc.data()?['workspaceIds'] as List<dynamic>?;
          
          final docOrgId = userModel.orgId;
          final docWorkspaceId = (workspaceIds != null && workspaceIds.isNotEmpty) ? workspaceIds.first as String? : null;

          if (docOrgId == null || docOrgId == 'default_org' || docWorkspaceId == null || docWorkspaceId == 'default_workspace') {
            debugPrint('Auto-logging out corrupted placeholder user to allow fresh signup');
            await logout();
            return null;
          }

          return await _sanitizeAndCacheUser(userModel, workspaceIds, user);
        } else {
          final defaultOrgId = 'org_${user.uid}';
          final defaultWorkspaceId = 'ws_${user.uid}';
          final userModel = UserModel(
            id: user.uid,
            email: user.email ?? '',
            isEmailVerified: user.emailVerified,
            orgId: defaultOrgId,
            role: 'Admin',
          );
          final json = userModel.toJson();
          json['workspaceIds'] = [defaultWorkspaceId];

          await firestore.collection('users').doc(user.uid).set(json);

          try {
            final orgRef = firestore.collection('organizations').doc(defaultOrgId);
            final orgDoc = await orgRef.get();
            if (!orgDoc.exists) {
              await orgRef.set({
                'id': defaultOrgId,
                'name': '',
                'industry': '',
                'location': '',
                'email': '',
                'phone': '',
                'logoUrl': '',
                'valuation': 0.0,
                'employeeCount': 1,
                'capitalizationThreshold': 5000.0,
                'currency': 'USD',
              });
            }
          } catch (_) {}

          final box = Hive.box('settings_box');
          await box.put('current_user_orgId_${user.uid}', defaultOrgId);
          await box.put('current_user_workspaceId_${user.uid}', defaultWorkspaceId);
          return userModel;
        }
      } catch (_) {
        await logout();
        return null;
      }
    }
    return null;
  }

  @override
  Future<void> updateUserProfile({
    required String uid,
    required String firstName,
    required String lastName,
    required String jobTitle,
    required String phone,
    String? photoUrl,
  }) async {
    final data = {
      'firstName': firstName,
      'lastName': lastName,
      'jobTitle': jobTitle,
      'phone': phone,
      'profileComplete': true,
    };
    if (photoUrl != null) {
      data['photoUrl'] = photoUrl;
    }
    await firestore.collection('users').doc(uid).set(
      data,
      SetOptions(merge: true),
    );
  }

  // ─── Google Sign-In ──────────────────────────────────────────────────────

  @override
  Future<UserModel> signInWithGoogle() async {
    final googleUser = await googleSignIn.signIn();
    if (googleUser == null) throw Exception('Google sign-in cancelled');

    final googleAuth = await googleUser.authentication;

    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCredential = await firebaseAuth.signInWithCredential(credential);
    return await _ensureUserInFirestore(userCredential.user!);
  }

  // ─── Apple Sign-In ───────────────────────────────────────────────────────

  @override
  Future<UserModel> signInWithApple() async {
    final rawNonce = _generateNonce();
    final nonce = _sha256ofString(rawNonce);

    final appleCredential = await SignInWithApple.getAppleIDCredential(
      scopes: [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: nonce,
    );

    final oauthCredential = OAuthProvider('apple.com').credential(
      idToken: appleCredential.identityToken,
      rawNonce: rawNonce,
    );

    final userCredential =
        await firebaseAuth.signInWithCredential(oauthCredential);

    // Apple only returns name on first sign-in
    if (appleCredential.givenName != null) {
      await userCredential.user?.updateDisplayName(
        '${appleCredential.givenName} ${appleCredential.familyName ?? ''}',
      );
    }

    return await _ensureUserInFirestore(userCredential.user!);
  }

  // ─── Private Helpers ─────────────────────────────────────────────────────

  Future<UserModel> _getUserFromFirestore(User firebaseUser) async {
    try {
      final doc =
          await firestore.collection('users').doc(firebaseUser.uid).get();
      if (doc.exists && doc.data() != null) {
        UserModel userModel = UserModel.fromJson(doc.data()!);
        final workspaceIds = doc.data()?['workspaceIds'] as List<dynamic>?;

        final docOrgId = userModel.orgId;
        final docWorkspaceId = (workspaceIds != null && workspaceIds.isNotEmpty) ? workspaceIds.first as String? : null;

        if (docOrgId == null || docOrgId == 'default_org' || docWorkspaceId == null || docWorkspaceId == 'default_workspace') {
          debugPrint('Logging out corrupted placeholder user in _getUserFromFirestore');
          await logout();
          throw Exception('Corrupted placeholder account. Please sign up with a new account.');
        }

        return await _sanitizeAndCacheUser(userModel, workspaceIds, firebaseUser);
      }
    } catch (_) {}

    final defaultOrgId = 'org_${firebaseUser.uid}';
    final defaultWorkspaceId = 'ws_${firebaseUser.uid}';
    final userModel = UserModel(
      id: firebaseUser.uid,
      email: firebaseUser.email ?? '',
      isEmailVerified: firebaseUser.emailVerified,
      orgId: defaultOrgId,
      role: 'Admin',
    );
    final json = userModel.toJson();
    json['workspaceIds'] = [defaultWorkspaceId];

    try {
      await firestore.collection('users').doc(firebaseUser.uid).set(json);
      final orgRef = firestore.collection('organizations').doc(defaultOrgId);
      final orgDoc = await orgRef.get();
      if (!orgDoc.exists) {
        await orgRef.set({
          'id': defaultOrgId,
          'name': '',
          'industry': '',
          'location': '',
          'email': '',
          'phone': '',
          'logoUrl': '',
          'valuation': 0.0,
          'employeeCount': 1,
          'capitalizationThreshold': 5000.0,
          'currency': 'USD',
        });
      }
    } catch (_) {}

    final box = Hive.box('settings_box');
    await box.put('current_user_orgId_${userModel.id}', defaultOrgId);
    await box.put('current_user_workspaceId_${userModel.id}', defaultWorkspaceId);
    return userModel;
  }

  Future<Map<String, dynamic>> _resolveUserOrgAndRole(String email, String defaultOrgId, List<String> defaultWorkspaceIds) async {
    String orgId = defaultOrgId;
    String role = 'Admin';
    List<String> workspaceIds = defaultWorkspaceIds;

    try {
      final inviteQuery = await firestore
          .collection('invitations')
          .where('email', isEqualTo: email)
          .where('status', isEqualTo: 'pending')
          .limit(1)
          .get();

      if (inviteQuery.docs.isNotEmpty) {
        final inviteDoc = inviteQuery.docs.first;
        final inviteData = inviteDoc.data();
        orgId = inviteData['orgId'] as String? ?? orgId;
        role = inviteData['role'] as String? ?? role;
        final inviteWs = inviteData['workspaceIds'] as List<dynamic>?;
        if (inviteWs != null && inviteWs.isNotEmpty) {
          workspaceIds = inviteWs.cast<String>();
        }
        await inviteDoc.reference.update({
          'status': 'accepted',
          'acceptedUserId': firebaseAuth.currentUser?.uid,
        });
      }
    } catch (_) {}

    return {
      'orgId': orgId,
      'role': role,
      'workspaceIds': workspaceIds,
    };
  }

  /// Ensures social-login users exist in Firestore, creates doc if not.
  Future<UserModel> _ensureUserInFirestore(User firebaseUser) async {
    final ref = firestore.collection('users').doc(firebaseUser.uid);
    final doc = await ref.get();

    if (!doc.exists || doc.data() == null) {
      final email = firebaseUser.email ?? '';
      final defaultOrgId = 'org_${firebaseUser.uid}';
      final defaultWorkspaceId = 'ws_${firebaseUser.uid}';
      final resolved = await _resolveUserOrgAndRole(email, defaultOrgId, [defaultWorkspaceId]);

      final userModel = UserModel(
        id: firebaseUser.uid,
        email: email,
        isEmailVerified: firebaseUser.emailVerified,
        orgId: resolved['orgId'] as String,
        role: resolved['role'] as String,
      );
      final json = userModel.toJson();
      json['workspaceIds'] = resolved['workspaceIds'];
      await ref.set(json);

      try {
        final orgRef = firestore.collection('organizations').doc(resolved['orgId'] as String);
        final orgDoc = await orgRef.get();
        if (!orgDoc.exists) {
          await orgRef.set({
            'id': resolved['orgId'] as String,
            'name': '',
            'industry': '',
            'location': '',
            'email': '',
            'phone': '',
            'logoUrl': '',
            'valuation': 0.0,
            'employeeCount': 1,
            'capitalizationThreshold': 5000.0,
            'currency': 'USD',
          });
        }
      } catch (_) {}
      
      final box = Hive.box('settings_box');
      await box.put('current_user_orgId_${userModel.id}', userModel.orgId ?? 'org_${userModel.id}');
      await box.put('current_user_workspaceId_${userModel.id}', (resolved['workspaceIds'] as List)[0] as String);
      return userModel;
    }

    final userModel = UserModel.fromJson(doc.data()!);
    final workspaceIds = doc.data()?['workspaceIds'] as List<dynamic>?;

    final docOrgId = userModel.orgId;
    final docWorkspaceId = (workspaceIds != null && workspaceIds.isNotEmpty) ? workspaceIds.first as String? : null;

    if (docOrgId == null || docOrgId == 'default_org' || docWorkspaceId == null || docWorkspaceId == 'default_workspace') {
      debugPrint('Logging out corrupted placeholder user in _ensureUserInFirestore');
      await logout();
      throw Exception('Corrupted placeholder account. Please sign up with a new account.');
    }

    return await _sanitizeAndCacheUser(userModel, workspaceIds, firebaseUser);
  }

  Future<UserModel> _sanitizeAndCacheUser(UserModel userModel, List<dynamic>? workspaceIds, User firebaseUser) async {
    final uid = firebaseUser.uid;
    String orgId = userModel.orgId ?? '';
    List<String> wsIds = (workspaceIds != null && workspaceIds.isNotEmpty)
        ? workspaceIds.cast<String>()
        : [];

    bool needsUpdate = false;

    // 1. Validate orgId
    if (orgId.isEmpty || orgId == 'default_org') {
      orgId = 'org_$uid';
      needsUpdate = true;
    }

    // 2. Validate workspaceIds
    if (wsIds.isEmpty || wsIds.contains('default_workspace')) {
      wsIds = ['ws_${orgId.replaceAll('org_', '')}'];
      needsUpdate = true;
    }

    // 3. If invalid or missing, make sure organizations/orgId exists in Firestore
    if (needsUpdate) {
      try {
        final orgRef = firestore.collection('organizations').doc(orgId);
        final orgDoc = await orgRef.get();
        if (!orgDoc.exists) {
          await orgRef.set({
            'id': orgId,
            'name': '',
            'industry': '',
            'location': '',
            'email': '',
            'phone': '',
            'logoUrl': '',
            'valuation': 0.0,
            'employeeCount': 1,
            'capitalizationThreshold': 5000.0,
            'currency': 'USD',
          });
        }
      } catch (e) {
        debugPrint('Error verifying/creating organization document: $e');
      }

      // Update Firestore user document
      final updatedJson = {
        'orgId': orgId,
        'workspaceIds': wsIds,
      };
      try {
        await firestore.collection('users').doc(uid).update(updatedJson);
      } catch (e) {
        debugPrint('Error updating Firestore user doc, falling back to original values: $e');
        orgId = userModel.orgId ?? 'default_org';
        wsIds = (workspaceIds != null && workspaceIds.isNotEmpty)
            ? workspaceIds.cast<String>()
            : ['default_workspace'];
      }
    }

    // Auto-upgrade workspace owners who were accidentally stored as Technician
    final isWorkspaceOwner = orgId == 'org_$uid';
    final currentRole = (userModel.role ?? '').toLowerCase();
    UserModel finalizedUser = userModel;
    if (isWorkspaceOwner && (currentRole == 'technician' || currentRole == '')) {
      finalizedUser = UserModel(
        id: userModel.id,
        email: userModel.email,
        isEmailVerified: userModel.isEmailVerified,
        orgId: orgId,
        role: 'Admin',
        firstName: userModel.firstName,
        lastName: userModel.lastName,
        jobTitle: userModel.jobTitle,
        phone: userModel.phone,
        profileComplete: userModel.profileComplete,
        photoUrl: userModel.photoUrl,
        passwordConfigured: userModel.passwordConfigured,
        passwordPromptCompleted: userModel.passwordPromptCompleted,
      );
      try {
        await firestore.collection('users').doc(uid).update({'role': 'Admin'});
      } catch (_) {}
    } else {
      finalizedUser = UserModel(
        id: userModel.id,
        email: userModel.email,
        isEmailVerified: userModel.isEmailVerified,
        orgId: orgId,
        role: userModel.role ?? 'Admin',
        firstName: userModel.firstName,
        lastName: userModel.lastName,
        jobTitle: userModel.jobTitle,
        phone: userModel.phone,
        profileComplete: userModel.profileComplete,
        photoUrl: userModel.photoUrl,
        passwordConfigured: userModel.passwordConfigured,
        passwordPromptCompleted: userModel.passwordPromptCompleted,
      );
    }

    final box = Hive.box('settings_box');
    await box.put('current_user_orgId_$uid', orgId);
    await box.put('current_user_workspaceId_$uid', wsIds.first);

    return finalizedUser;
  }

  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)])
        .join();
  }

  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  void _handleDioError(DioException e) {
    final response = e.response;
    if (response != null && response.data is Map) {
      final errorData = response.data['error'];
      if (errorData != null && errorData is Map) {
        throw FirebaseAuthException(
          code: errorData['code']?.toString() ?? 'unknown',
          message: errorData['message']?.toString() ?? 'Server error',
        );
      }
    }
    throw FirebaseAuthException(
      code: e.type.toString(),
      message: e.message ?? 'Network communication failure',
    );
  }

  @override
  Future<void> sendEmailOtp(String email) async {
    try {
      await dio.post('/auth/send-otp', data: {'email': email});
    } on DioException catch (e) {
      _handleDioError(e);
    }
  }

  @override
  Future<bool> verifyEmailOtp({required String email, required String otp}) async {
    try {
      final response = await dio.post('/auth/verify-otp', data: {'email': email, 'otp': otp});
      final data = response.data as Map<String, dynamic>;
      return data['success'] as bool? ?? false;
    } on DioException catch (e) {
      _handleDioError(e);
      return false;
    }
  }

  @override
  Future<UserModel> completeRegistration({required String email, required String password}) async {
    try {
      final randomSuffix = Random.secure().nextInt(1000000);
      final idempotencyKey = '${DateTime.now().millisecondsSinceEpoch}_$randomSuffix';

      final response = await dio.post(
        '/auth/register',
        data: {'email': email, 'password': password},
        options: Options(
          headers: {'Idempotency-Key': idempotencyKey},
        ),
      );
      final data = response.data as Map<String, dynamic>;
      final customToken = data['customToken'] as String;
      
      final userCredential = await firebaseAuth.signInWithCustomToken(customToken);
      return await _getUserFromFirestore(userCredential.user!);
    } on DioException catch (e) {
      _handleDioError(e);
      rethrow;
    }
  }

  @override
  Future<void> linkPasswordForGoogleUser({required String password}) async {
    try {
      await dio.post('/auth/create-password', data: {'password': password});
    } on DioException catch (e) {
      _handleDioError(e);
    }
  }

  @override
  Future<void> skipSecureAccountPrompt({required String uid}) async {
    await firestore.collection('users').doc(uid).update({
      'passwordPromptCompleted': true,
    });
  }
}
