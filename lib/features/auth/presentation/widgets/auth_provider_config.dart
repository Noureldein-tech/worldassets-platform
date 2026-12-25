import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../../domain/usecases/google_sign_in_usecase.dart';
import '../../domain/usecases/apple_sign_in_usecase.dart';

final sl = GetIt.instance;

abstract class AuthProviderConfig {
  String get name;
  String get iconAsset;
  
  // Synchronous metadata checks for immediate rendering
  bool get isPlatformSupported;
  bool get isImplemented;
  bool get isConfigured;
  
  // Asynchronous verification executed ONLY when tapped
  Future<void> initialize();
  
  // User-facing warning text on runtime initialization failure
  String get errorMessage;
}

class GoogleAuthProviderConfig implements AuthProviderConfig {
  @override
  String get name => 'Google';

  @override
  String get iconAsset => 'assets/icons/ic_google.svg';

  @override
  bool get isPlatformSupported {
    return kIsWeb || 
           defaultTargetPlatform == TargetPlatform.android || 
           defaultTargetPlatform == TargetPlatform.iOS;
  }

  @override
  bool get isImplemented => sl.isRegistered<GoogleSignInUseCase>();

  @override
  bool get isConfigured => sl.isRegistered<GoogleSignIn>();

  @override
  Future<void> initialize() async {
    final googleSignIn = sl<GoogleSignIn>();
    if (kIsWeb && googleSignIn.clientId == null && googleSignIn.serverClientId == null) {
      throw Exception('Google Sign-In is missing client configurations for Web.');
    }
  }

  @override
  String get errorMessage => 'Google Sign-In is currently unavailable.';
}

class AppleAuthProviderConfig implements AuthProviderConfig {
  @override
  String get name => 'Apple';

  @override
  String get iconAsset => 'assets/icons/ic_apple.svg';

  @override
  bool get isPlatformSupported {
    return kIsWeb || 
           defaultTargetPlatform == TargetPlatform.iOS || 
           defaultTargetPlatform == TargetPlatform.macOS;
  }

  @override
  bool get isImplemented => sl.isRegistered<AppleSignInUseCase>();

  @override
  bool get isConfigured => !kIsWeb; // Only configured natively on iOS and macOS

  @override
  Future<void> initialize() async {
    if (kIsWeb) {
      throw Exception('Apple Sign-In is not configured for Web.');
    }
    final isAvailable = await SignInWithApple.isAvailable();
    if (!isAvailable) {
      throw Exception('Apple Sign-In is not available on this device.');
    }
  }

  @override
  String get errorMessage => 'Apple Sign-In is temporarily unavailable.';
}
