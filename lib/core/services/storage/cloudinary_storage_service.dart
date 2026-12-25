import 'dart:io';
import 'package:dio/dio.dart';
import 'storage_service.dart';

class CloudinaryStorageServiceImpl implements StorageService {
  final Dio dio;

  CloudinaryStorageServiceImpl({required this.dio});

  String _mapDestinationToFolder(String destinationPath) {
    final lower = destinationPath.toLowerCase();
    if (lower.contains('users/') && (lower.contains('profile') || lower.contains('photo'))) {
      return 'profile_photos';
    }
    if (lower.contains('organizations/') && (lower.contains('logo') || lower.contains('profile'))) {
      return 'organization_logos';
    }
    if (lower.contains('/photos') || lower.contains('/images') || lower.contains('/photo_')) {
      return 'asset_images';
    }
    return 'asset_attachments';
  }

  String? _extractTag(String destinationPath) {
    final parts = destinationPath.split('/');
    if (parts.length > 1) {
      final prefix = parts[0].toLowerCase();
      if (prefix == 'receipts' || prefix == 'warranties' || prefix == 'manuals') {
        return prefix;
      }
    }
    return null;
  }

  @override
  Future<String> uploadFile({
    required String filePath,
    required String destinationPath,
  }) async {
    final folder = _mapDestinationToFolder(destinationPath);
    final tag = _extractTag(destinationPath);

    final file = File(filePath);
    if (!file.existsSync()) {
      throw Exception('File does not exist at path: $filePath');
    }

    final filename = destinationPath.split('/').last;
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: filename),
    });

    final queryParams = {'folder': folder};
    if (tag != null) {
      queryParams['tag'] = tag;
    }

    final response = await dio.post(
      '/upload',
      queryParameters: queryParams,
      data: formData,
    );

    if (response.statusCode == 200) {
      final data = response.data as Map<String, dynamic>;
      return data['url'] as String;
    } else {
      throw Exception('File upload failed with code: ${response.statusCode}');
    }
  }

  @override
  Future<List<String>> listFiles(String folderPath) async {
    final lower = folderPath.toLowerCase();
    final queryParams = <String, dynamic>{};
    
    if (lower == 'receipts' || lower == 'warranties' || lower == 'manuals') {
      queryParams['tag'] = lower;
    } else {
      queryParams['folder'] = folderPath;
    }

    final response = await dio.get(
      '/upload',
      queryParameters: queryParams,
    );

    if (response.statusCode == 200) {
      final list = response.data as List<dynamic>;
      return list.cast<String>();
    } else {
      throw Exception('Failed to list files: ${response.statusCode}');
    }
  }
}
