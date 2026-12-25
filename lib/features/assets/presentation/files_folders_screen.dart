import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/storage/storage_service.dart';
import '../../../core/localization/app_localizations.dart';

class FilesFoldersScreen extends StatefulWidget {
  const FilesFoldersScreen({super.key, required this.storageService});

  final StorageService storageService;

  @override
  State<FilesFoldersScreen> createState() => _FilesFoldersScreenState();
}

class _FilesFoldersScreenState extends State<FilesFoldersScreen> {
  String _currentFolder = 'receipts'; // Options: receipts, warranties, manuals
  List<String> _files = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    setState(() => _isLoading = true);
    final results = await widget.storageService.listFiles(_currentFolder);
    setState(() {
      _files = results;
      _isLoading = false;
    });
  }

  Future<void> _uploadFile() async {
    final localizations = AppLocalizations.of(context);
    try {
      final pickerResult = await FilePicker.platform.pickFiles();
      if (pickerResult != null && pickerResult.files.single.path != null) {
        final filePath = pickerResult.files.single.path!;
        final filename = pickerResult.files.single.name;
        setState(() => _isLoading = true);
        await widget.storageService.uploadFile(
          filePath: filePath,
          destinationPath: '$_currentFolder/$filename',
        );
        await _loadFiles();
        if (mounted) {
          final successMsg = localizations?.translate('doc_uploaded_success').replaceAll('{name}', filename) ?? 'Document "$filename" uploaded successfully!';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(successMsg),
              backgroundColor: AppColors.success,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        final failMsg = localizations?.translate('upload_failed_msg').replaceAll('{error}', e.toString()) ?? 'Upload failed: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(failMsg),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(localizations?.translate('files_folders_title') ?? 'Files & Folders'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_to_photos_rounded),
            onPressed: _uploadFile,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Navigation Drawer Categories
          Container(
            color: Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              child: Row(
                children: [
                  _FolderTabButton(
                    icon: Icons.receipt_long_rounded,
                    label: localizations?.translate('receipts_tab') ?? 'Receipts',
                    selected: _currentFolder == 'receipts',
                    onTap: () {
                      setState(() => _currentFolder = 'receipts');
                      _loadFiles();
                    },
                  ),
                  const SizedBox(width: 12),
                  _FolderTabButton(
                    icon: Icons.shield_rounded,
                    label: localizations?.translate('warranties_tab') ?? 'Warranties',
                    selected: _currentFolder == 'warranties',
                    onTap: () {
                      setState(() => _currentFolder = 'warranties');
                      _loadFiles();
                    },
                  ),
                  const SizedBox(width: 12),
                  _FolderTabButton(
                    icon: Icons.menu_book_rounded,
                    label: localizations?.translate('manuals_tab') ?? 'Manuals',
                    selected: _currentFolder == 'manuals',
                    onTap: () {
                      setState(() => _currentFolder = 'manuals');
                      _loadFiles();
                    },
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          // Files list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _files.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.folder_open_rounded, size: 64, color: AppColors.textMuted),
                            const SizedBox(height: 12),
                            Text(
                              localizations?.translate('no_docs_found_folder') ?? 'No documents found in this folder.',
                              style: const TextStyle(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _files.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final path = _files[index];
                          final filename = path.split('/').last;
                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: AppColors.primaryLight,
                                  child: const Icon(Icons.insert_drive_file_outlined, color: AppColors.primary),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        filename,
                                        style: theme.textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        path,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.download_rounded, color: AppColors.primary),
                                  onPressed: () {
                                    final downloadMsg = localizations?.translate('downloading_msg').replaceAll('{name}', filename) ?? 'Downloading $filename...';
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(downloadMsg)),
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _FolderTabButton extends StatelessWidget {
  const _FolderTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: selected ? AppColors.primary : AppColors.textSecondary),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
