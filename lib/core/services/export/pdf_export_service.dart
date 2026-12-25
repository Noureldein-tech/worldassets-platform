import 'dart:io';

abstract class PdfExportService {
  Future<File> generateDepreciationReport({
    required String periodName,
    required List<Map<String, dynamic>> items,
  });

  Future<File> generateBusinessReport({
    required String title,
    required List<String> headers,
    required List<List<String>> rows,
  });
}
