import 'package:document_vault/services/permission_service.dart';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:reorderables/reorderables.dart';
import 'dart:io';
import 'dart:typed_data';
import '../widgets/pdf_preview_screen.dart';
import '../widgets/image_enhancement_screen.dart';
import '../services/pdf_service.dart';
import '../services/image_processing_service.dart';

class PDFMakerScreen extends StatefulWidget {
  @override
  _PDFMakerScreenState createState() => _PDFMakerScreenState();
}

class _PDFMakerScreenState extends State<PDFMakerScreen>
    with TickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  final PDFService _pdfService = PDFService();
  final ImageProcessingService _imageService = ImageProcessingService();
  
  late AnimationController _fabController;
  late AnimationController _listController;
  
  List<DocumentPage> _pages = [];
  bool _isProcessing = false;
  String _documentTitle = 'New Document';
  PageFormat _selectedFormat = PageFormat.a4;

  @override
  void initState() {
    super.initState();
    _fabController = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );
    _listController = AnimationController(
      duration: Duration(milliseconds: 500),
      vsync: this,
    );
    _listController.forward();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildDocumentInfo(),
          Expanded(
            child: _pages.isEmpty ? _buildEmptyState() : _buildPagesList(),
          ),
          if (_pages.isNotEmpty) _buildBottomControls(),
        ],
      ),
      floatingActionButton: _buildSpeedDial(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      title: GestureDetector(
        onTap: _editDocumentTitle,
        child: Row(
          children: [
            Expanded(
              child: Text(
                _documentTitle,
                style: TextStyle(
                  color: Color(0xFF2D3748),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(Icons.edit, size: 16, color: Colors.grey[600]),
          ],
        ),
      ),
      actions: [
        if (_pages.isNotEmpty)
          IconButton(
            icon: Icon(Icons.settings, color: Color(0xFF667eea)),
            onPressed: _showDocumentSettings,
          ),
        PopupMenuButton<String>(
          onSelected: _handleMenuAction,
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'import_pdf',
              child: Row(
                children: [
                  Icon(Icons.file_upload, size: 18),
                  SizedBox(width: 8),
                  Text('Import PDF'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'templates',
              child: Row(
                children: [
                  Icon(Icons.description_outlined, size: 18),
                  SizedBox(width: 8),
                  Text('Templates'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'help',
              child: Row(
                children: [
                  Icon(Icons.help_outline, size: 18),
                  SizedBox(width: 8),
                  Text('Help'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDocumentInfo() {
    return Container(
      padding: EdgeInsets.all(16),
      margin: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Color(0xFF667eea).withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.description,
              color: Color(0xFF667eea),
              size: 24,
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _documentTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3748),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '${_pages.length} pages • ${_selectedFormat.name.toUpperCase()}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          if (_pages.isNotEmpty)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Ready',
                style: TextStyle(
                  color: Colors.green[700],
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Color(0xFF667eea).withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              Icons.scanner,
              size: 64,
              color: Color(0xFF667eea),
            ),
          ),
          SizedBox(height: 24),
          Text(
            'Start Creating Your PDF',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2D3748),
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Scan documents or add images to create\na professional PDF document',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildQuickActionButton(
                'Scan Document',
                Icons.camera_alt,
                Color(0xFF667eea),
                _scanWithCamera,
              ),
              SizedBox(width: 16),
              _buildQuickActionButton(
                'Add Images',
                Icons.photo_library,
                Colors.green,
                _pickMultipleImages,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButton(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.3),
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 24),
            SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPagesList() {
    return AnimatedBuilder(
      animation: _listController,
      builder: (context, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: Offset(0, 0.3),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: _listController,
            curve: Curves.easeOutBack,
          )),
          child: FadeTransition(
            opacity: _listController,
            child: _buildReorderableList(),
          ),
        );
      },
    );
  }

  Widget _buildReorderableList() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: ReorderableColumn(
        onReorder: _reorderPages,
        children: _pages.asMap().entries.map((entry) {
          int index = entry.key;
          DocumentPage page = entry.value;
          return _buildPageCard(page, index);
        }).toList(),
      ),
    );
  }

  Widget _buildPageCard(DocumentPage page, int index) {
    return Card(
      key: ValueKey(page.id),
      elevation: 4,
      margin: EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: EdgeInsets.all(16),
        child: Row(
          children: [
            // Page thumbnail
            Container(
              width: 60,
              height: 80,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  page.imageFile,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            SizedBox(width: 16),
            // Page info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Color(0xFF667eea).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'PAGE ${index + 1}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF667eea),
                          ),
                        ),
                      ),
                      Spacer(),
                      if (page.isProcessed)
                        Icon(Icons.check_circle, color: Colors.green, size: 16),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    page.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '${page.width}x${page.height} • ${_formatFileSize(page.size)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            // Actions
            Column(
              children: [
                IconButton(
                  icon: Icon(Icons.edit, color: Color(0xFF667eea)),
                  onPressed: () => _editPage(page),
                ),
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert, color: Colors.grey[600]),
                  onSelected: (value) => _handlePageAction(value, page, index),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'enhance',
                      child: Row(
                        children: [
                          Icon(Icons.auto_fix_high, size: 16),
                          SizedBox(width: 8),
                          Text('Enhance'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'crop',
                      child: Row(
                        children: [
                          Icon(Icons.crop, size: 16),
                          SizedBox(width: 8),
                          Text('Crop'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'rotate',
                      child: Row(
                        children: [
                          Icon(Icons.rotate_90_degrees_ccw, size: 16),
                          SizedBox(width: 8),
                          Text('Rotate'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'duplicate',
                      child: Row(
                        children: [
                          Icon(Icons.content_copy, size: 16),
                          SizedBox(width: 8),
                          Text('Duplicate'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, size: 16, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Delete', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomControls() {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _previewPDF,
              icon: Icon(Icons.preview),
              label: Text('Preview PDF'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey[200],
                foregroundColor: Color(0xFF2D3748),
                padding: EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: _isProcessing ? null : _generatePDF,
              icon: _isProcessing
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(Icons.picture_as_pdf),
              label: Text(_isProcessing ? 'Creating PDF...' : 'Create PDF'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF667eea),
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpeedDial() {
    return SpeedDial(
      animatedIcon: AnimatedIcons.menu_close,
      backgroundColor: Color(0xFF667eea),
      foregroundColor: Colors.white,
      overlayColor: Colors.black,
      overlayOpacity: 0.4,
      children: [
        SpeedDialChild(
          child: Icon(Icons.camera_alt),
          backgroundColor: Color(0xFF667eea),
          foregroundColor: Colors.white,
          label: 'Scan Document',
          onTap: _scanWithCamera,
        ),
        SpeedDialChild(
          child: Icon(Icons.photo_library),
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
          label: 'Add Images',
          onTap: _pickMultipleImages,
        ),
        SpeedDialChild(
          child: Icon(Icons.file_upload),
          backgroundColor: Colors.orange,
          foregroundColor: Colors.white,
          label: 'Import PDF',
          onTap: _importPDF,
        ),
        SpeedDialChild(
          child: Icon(Icons.text_fields),
          backgroundColor: Colors.purple,
          foregroundColor: Colors.white,
          label: 'Add Text',
          onTap: _addTextPage,
        ),
      ],
    );
  }

// In your PDFMakerScreen, before accessing camera or gallery:

Future<void> _scanWithCamera() async {
  // Request permissions first
  bool permissionsGranted = await PermissionService.requestCameraAndStoragePermissions(context);
  
  if (!permissionsGranted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Camera permission is required to scan documents'),
        backgroundColor: Colors.red,
        action: SnackBarAction(
          label: 'Settings',
          onPressed: () => openAppSettings(),
        ),
      ),
    );
    return;
  }
  
  // Proceed with camera capture
  final XFile? image = await _picker.pickImage(
    source: ImageSource.camera,
    imageQuality: 100,
  );
  
  if (image != null) {
    await _processScannedImage(File(image.path));
  }
}

Future<void> _pickMultipleImages() async {
  // Request permissions first
  bool permissionsGranted = await PermissionService.requestCameraAndStoragePermissions(context);
  
  if (!permissionsGranted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Storage permission is required to access photos'),
        backgroundColor: Colors.red,
        action: SnackBarAction(
          label: 'Settings',
          onPressed: () => openAppSettings(),
        ),
      ),
    );
    return;
  }
  
  // Proceed with image picking
  final List<XFile> images = await _picker.pickMultiImage(
    imageQuality: 100,
  );
  
  if (images.isNotEmpty) {
    setState(() {
      _isProcessing = true;
    });
    
    for (XFile image in images) {
      await _processScannedImage(File(image.path));
    }
    
    setState(() {
      _isProcessing = false;
    });
  }
}


  Future<void> _processScannedImage(File imageFile) async {
    try {
      // Auto-enhance the image
      File enhancedImage = await _imageService.enhanceDocument(imageFile);
      
      // Auto-crop if document edges detected
      File croppedImage = await _imageService.autoDetectAndCrop(enhancedImage);
      
      // Create document page
      DocumentPage page = await DocumentPage.fromFile(croppedImage);
      
      setState(() {
        _pages.add(page);
      });
      
      // Show enhancement options
      _showEnhancementOptions(page);
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error processing image: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showEnhancementOptions(DocumentPage page) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.8,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ImageEnhancementScreen(
          page: page,
          onSave: (enhancedPage) {
            int index = _pages.indexWhere((p) => p.id == page.id);
            if (index != -1) {
              setState(() {
                _pages[index] = enhancedPage;
              });
            }
          },
        ),
      ),
    );
  }

  Future<void> _editPage(DocumentPage page) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ImageEnhancementScreen(page: page),
      ),
    );
    
    if (result is DocumentPage) {
      int index = _pages.indexWhere((p) => p.id == page.id);
      if (index != -1) {
        setState(() {
          _pages[index] = result;
        });
      }
    }
  }

  void _reorderPages(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final DocumentPage item = _pages.removeAt(oldIndex);
      _pages.insert(newIndex, item);
    });
  }

  Future<void> _generatePDF() async {
    if (_pages.isEmpty) return;
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      final pdfFile = await _pdfService.createPDF(
        pages: _pages,
        title: _documentTitle,
        format: _selectedFormat,
      );
      
      setState(() {
        _isProcessing = false;
      });
      
      // Show success and options
      _showPDFCreatedDialog(pdfFile);
      
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error creating PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showPDFCreatedDialog(File pdfFile) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text('PDF Created Successfully'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Your PDF has been created with ${_pages.length} pages.'),
            SizedBox(height: 16),
            Text(
              'File size: ${_formatFileSize(pdfFile.lengthSync())}',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _sharePDF(pdfFile);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: Text('Share'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _previewPDFFile(pdfFile);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF667eea),
              foregroundColor: Colors.white,
            ),
            child: Text('View'),
          ),
        ],
      ),
    );
  }

  // Additional helper methods would go here...
  
  void _editDocumentTitle() {
    showDialog(
      context: context,
      builder: (context) {
        String newTitle = _documentTitle;
        return AlertDialog(
          title: Text('Document Title'),
          content: TextField(
            controller: TextEditingController(text: _documentTitle),
            decoration: InputDecoration(
              hintText: 'Enter document title',
              border: OutlineInputBorder(),
            ),
            onChanged: (value) => newTitle = value,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (newTitle.trim().isNotEmpty) {
                  setState(() {
                    _documentTitle = newTitle.trim();
                  });
                }
                Navigator.pop(context);
              },
              child: Text('Save'),
            ),
          ],
        );
      },
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // Implement remaining methods...
  void _handleMenuAction(String action) {
    // Implementation for menu actions
  }

  void _handlePageAction(String action, DocumentPage page, int index) {
    // Implementation for page actions
  }

  void _showDocumentSettings() {
    // Implementation for document settings
  }

  void _previewPDF() {
    // Implementation for PDF preview
  }

  void _importPDF() {
    // Implementation for PDF import
  }

  void _addTextPage() {
    // Implementation for adding text pages
  }

  void _sharePDF(File pdfFile) {
    // Implementation for sharing PDF
  }

  void _previewPDFFile(File pdfFile) {
    // Implementation for viewing PDF
  }

  @override
  void dispose() {
    _fabController.dispose();
    _listController.dispose();
    super.dispose();
  }
}

// Supporting classes
class DocumentPage {
  final String id;
  final String name;
  final File imageFile;
  final int width;
  final int height;
  final int size;
  final bool isProcessed;

  DocumentPage({
    required this.id,
    required this.name,
    required this.imageFile,
    required this.width,
    required this.height,
    required this.size,
    this.isProcessed = false,
  });

  static Future<DocumentPage> fromFile(File file) async {
    // Implementation to create DocumentPage from file
    return DocumentPage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: 'Page ${DateTime.now().millisecondsSinceEpoch}',
      imageFile: file,
      width: 0,
      height: 0,
      size: await file.length(),
    );
  }
}

enum PageFormat { a4, a3, letter, legal }
