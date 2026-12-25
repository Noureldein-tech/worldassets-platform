import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../utils/storage_helper.dart';
import 'pdf_export_service.dart';

class PdfExportServiceImpl implements PdfExportService {
  @override
  Future<File> generateDepreciationReport({
    required String periodName,
    required List<Map<String, dynamic>> items,
  }) async {
    final fontDataRegular = await rootBundle.load('assets/fonts/Tajawal-Regular.ttf');
    final fontDataBold = await rootBundle.load('assets/fonts/Tajawal-Bold.ttf');
    final fontRegular = pw.Font.ttf(fontDataRegular);
    final fontBold = pw.Font.ttf(fontDataBold);

    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(
        base: fontRegular,
        bold: fontBold,
      ),
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'WorldAssets - Depreciation Report ($periodName)',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 18),
            ),
          ),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: ['Asset Code', 'Asset Name', 'Category', 'Monthly Dep', 'Net Book Value'],
            data: items.map((item) => [
              item['assetCode']?.toString() ?? '',
              item['assetName']?.toString() ?? '',
              item['category']?.toString() ?? '',
              item['amount']?.toString() ?? '0.00',
              item['nbv']?.toString() ?? '0.00',
            ]).toList(),
          ),
        ],
      ),
    );

    final outputDir = await StorageHelper.getWorldAssetsDirectory();
    final file = File('${outputDir.path}/depreciation_report_$periodName.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  @override
  Future<File> generateBusinessReport({
    required String title,
    required List<String> headers,
    required List<List<String>> rows,
  }) async {
    final fontDataRegular = await rootBundle.load('assets/fonts/Tajawal-Regular.ttf');
    final fontDataBold = await rootBundle.load('assets/fonts/Tajawal-Bold.ttf');
    final fontRegular = pw.Font.ttf(fontDataRegular);
    final fontBold = pw.Font.ttf(fontDataBold);

    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(
        base: fontRegular,
        bold: fontBold,
      ),
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16, color: PdfColors.blueGrey900),
                ),
                pw.Text(
                  'Generated: ${DateTime.now().toLocal().toString().split('.')[0]}',
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 15),
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: rows,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey900),
            cellAlignment: pw.Alignment.centerLeft,
            cellStyle: const pw.TextStyle(fontSize: 8),
            rowDecoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
              ),
            ),
          ),
        ],
      ),
    );

    final outputDir = await StorageHelper.getWorldAssetsDirectory();
    final sanitizedTitle = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    final file = File('${outputDir.path}/report_$sanitizedTitle.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }
}
