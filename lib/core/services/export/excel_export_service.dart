import 'dart:io';

abstract class ExcelExportService {
  Future<File> generateAssetsLedger({
    required List<Map<String, dynamic>> assets,
  });

  Future<File> generateExcelReport({
    required String sheetName,
    required List<String> headers,
    required List<List<dynamic>> rows,
  });
}
