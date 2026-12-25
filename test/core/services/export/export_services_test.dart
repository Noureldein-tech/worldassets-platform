import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:assets_management/core/services/export/pdf_export_service_impl.dart';
import 'package:assets_management/core/services/export/excel_export_service_impl.dart';

class MockPathProviderPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async {
    return Directory.systemTemp.path;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    PathProviderPlatform.instance = MockPathProviderPlatform();
  });

  test('PdfExportServiceImpl generates PDF file successfully', () async {
    final service = PdfExportServiceImpl();
    final file = await service.generateDepreciationReport(
      periodName: 'Jan-2026',
      items: [
        {
          'assetCode': 'AST-001',
          'assetName': 'Conveyor Belt',
          'category': 'Machinery',
          'amount': 2500.0,
          'nbv': 45000.0,
        }
      ],
    );

    expect(await file.exists(), true);
    expect(await file.length(), isPositive);
    await file.delete();
  });

  test('PdfExportServiceImpl generates business report PDF successfully', () async {
    final service = PdfExportServiceImpl();
    final file = await service.generateBusinessReport(
      title: 'Fixed Asset Register Test',
      headers: ['Code', 'Name', 'Cost'],
      rows: [
        ['AST-01', 'Test Equipment', '5,000.00'],
      ],
    );

    expect(await file.exists(), true);
    expect(await file.length(), isPositive);
    await file.delete();
  });

  test('ExcelExportServiceImpl generates Excel sheet successfully', () async {
    final service = ExcelExportServiceImpl();
    final file = await service.generateAssetsLedger(
      assets: [
        {
          'assetCode': 'AST-001',
          'assetName': 'Conveyor Belt',
          'category': 'Machinery',
          'cost': '50000.0',
          'salvage': '5000.0',
          'inServiceDate': '2026-01-01',
          'location': 'Warehouse A',
          'status': 'Active',
        }
      ],
    );

    expect(await file.exists(), true);
    expect(await file.length(), isPositive);
    await file.delete();
  });

  test('ExcelExportServiceImpl generates business report Excel successfully', () async {
    final service = ExcelExportServiceImpl();
    final file = await service.generateExcelReport(
      sheetName: 'Test Report',
      headers: ['Code', 'Name', 'Cost'],
      rows: [
        ['AST-01', 'Test Equipment', 5000.0],
      ],
    );

    expect(await file.exists(), true);
    expect(await file.length(), isPositive);
    await file.delete();
  });
}
