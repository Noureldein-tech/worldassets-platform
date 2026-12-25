import 'auth_provider_config.dart';

class AuthProviderDetector {
  static final List<AuthProviderConfig> _registeredProviders = [
    GoogleAuthProviderConfig(),
    AppleAuthProviderConfig(),
  ];

  static List<AuthProviderConfig> getAvailableProviders() {
    return _registeredProviders
        .where((p) => p.isPlatformSupported && p.isImplemented && p.isConfigured)
        .toList();
  }
}
