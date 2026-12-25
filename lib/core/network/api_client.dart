import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class ApiClient {
  final Dio dio;

  ApiClient({required String baseUrl}) : dio = Dio() {
    dio.options.baseUrl = baseUrl;
    dio.options.connectTimeout = const Duration(seconds: 15);
    dio.options.receiveTimeout = const Duration(seconds: 15);
    dio.options.headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    // 1. Authorization & Request ID Interceptor with Auto-Retry Logic
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Generate unique request ID
          final randomSuffix = math.Random().nextInt(1000000);
          final requestId = '${DateTime.now().millisecondsSinceEpoch}_$randomSuffix';
          options.headers['X-Request-ID'] = requestId;

          // Attach Firebase ID Token dynamically if logged in
          final currentUser = FirebaseAuth.instance.currentUser;
          if (currentUser != null) {
            try {
              final idToken = await currentUser.getIdToken();
              options.headers['Authorization'] = 'Bearer $idToken';
            } catch (e) {
              debugPrint('Error getting Firebase ID token: $e');
            }
          }
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          final isTransient = error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout ||
              error.response?.statusCode == 503 ||
              error.response?.statusCode == 504;
          
          final requestOptions = error.requestOptions;
          final retryCount = requestOptions.extra['retry_count'] as int? ?? 0;

          if (isTransient && retryCount < 3) {
            requestOptions.extra['retry_count'] = retryCount + 1;
            // Exponential backoff: 1s, 2s, 4s
            final delayMs = math.pow(2, retryCount) * 1000;
            await Future.delayed(Duration(milliseconds: delayMs.toInt()));
            
            try {
              final response = await dio.fetch(requestOptions);
              return handler.resolve(response);
            } catch (retryError) {
              if (retryError is DioException) {
                return handler.next(retryError);
              }
              return handler.next(error);
            }
          }
          return handler.next(error);
        },
      ),
    );

    // 2. Logging Interceptor (stripped/disabled completely in release builds)
    if (!kReleaseMode) {
      dio.interceptors.add(
        LogInterceptor(
          requestBody: true,
          responseBody: true,
          requestHeader: true,
          responseHeader: false,
          error: true,
        ),
      );
    }
  }
}
