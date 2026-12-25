import 'dart:io';
import 'package:excel/excel.dart';
import '../../utils/storage_helper.dart';
import 'excel_export_service.dart';

class ExcelExportServiceImpl implements ExcelExportService {
  @override
  Future<File> generateAssetsLedger({
    required List<Map<String, dynamic>> assets,
  }) async {
    final excel = Excel.createExcel();
    final sheet = excel['ASSETS'];
    excel.delete('Sheet1'); // Remove default sheet

    // Add Headers
    final headers = [
      TextCellValue('Asset Code'),
      TextCellValue('Asset Name'),
      TextCellValue('Category'),
      TextCellValue('Cost'),
      TextCellValue('Salvage'),
      TextCellValue('Currency'),
      TextCellValue('In-Service Date'),
      TextCellValue('Location'),
      TextCellValue('Status'),
    ];
    sheet.appendRow(headers);

    // Add Rows
    for (final asset in assets) {
      sheet.appendRow([
        TextCellValue(asset['assetCode']?.toString() ?? ''),
        TextCellValue(asset['assetName']?.toString() ?? ''),
        TextCellValue(asset['category']?.toString() ?? ''),
        DoubleCellValue(double.tryParse(asset['cost']?.toString() ?? '0.0') ?? 0.0),
        DoubleCellValue(double.tryParse(asset['salvage']?.toString() ?? '0.0') ?? 0.0),
        TextCellValue(asset['currency']?.toString() ?? 'EGP'),
        TextCellValue(asset['inServiceDate']?.toString() ?? ''),
        TextCellValue(asset['location']?.toString() ?? ''),
        TextCellValue(asset['status']?.toString() ?? ''),
      ]);
    }

    final outputDir = await StorageHelper.getWorldAssetsDirectory();
    final file = File('${outputDir.path}/assets_ledger.xlsx');
    final bytes = excel.encode();
    if (bytes != null) {
      await file.writeAsBytes(bytes);
    }
    return file;
  }

  @override
  Future<File> generateExcelReport({
    required String sheetName,
    required List<String> headers,
    required List<List<dynamic>> rows,
  }) async {
    final excel = Excel.createExcel();
    final sanitizedSheetName = sheetName.replaceAll(RegExp(r'[\[\]\*\?\/\\]'), '_');
    final sheet = excel[sanitizedSheetName.length > 30 ? sanitizedSheetName.substring(0, 30) : sanitizedSheetName];
    excel.delete('Sheet1');

    sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());

    for (final row in rows) {
      sheet.appendRow(row.map((val) {
        if (val == null) return TextCellValue('');
        if (val is double) return DoubleCellValue(val);
        if (val is int) return IntCellValue(val);
        if (val is bool) return TextCellValue(val ? 'Yes' : 'No');
        return TextCellValue(val.toString());
      }).toList());
    }

    final outputDir = await StorageHelper.getWorldAssetsDirectory();
    final sanitizedFilename = sheetName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    final file = File('${outputDir.path}/report_$sanitizedFilename.xlsx');
    final bytes = excel.encode();
    if (bytes != null) {
      await file.writeAsBytes(bytes);
    }
    return file;
  }
}
