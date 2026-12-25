abstract class StorageService {
  Future<String> uploadFile({
    required String filePath,
    required String destinationPath,
  });

  Future<List<String>> listFiles(String folderPath);
}
