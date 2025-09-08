import 'package:document_vault/services/document_service.dart';
import 'package:document_vault/widgets/download_progress_dialog.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'dart:io';

class DocumentViewerScreen extends StatefulWidget {
  final QueryDocumentSnapshot document;

  DocumentViewerScreen({required this.document});

  @override
  _DocumentViewerScreenState createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  bool _isLoading = true;
  String? _localPath;
  late Map<String, dynamic> _docData;

  @override
  void initState() {
    super.initState();
    _docData = widget.document.data() as Map<String, dynamic>;
    _loadDocument();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _docData['fileName'] ?? 'Document',
          style: TextStyle(color: Colors.white),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.share, color: Colors.white),
            onPressed: _shareDocument,
          ),
          IconButton(
            icon: Icon(Icons.download, color: Colors.white),
            onPressed: _downloadDocument,
          ),
        ],
      ),
      body: _buildDocumentView(),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Color(0xFF667eea),
        onPressed: _showDocumentInfo,
        child: Icon(Icons.info, color: Colors.white),
      ),
    );
  }

  Widget _buildDocumentView() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text('Loading document...', style: TextStyle(color: Colors.white)),
          ],
        ),
      );
    }

    String extension = _docData['fileExtension'] ?? '';

    switch (extension.toLowerCase()) {
      case '.pdf':
        return _buildPdfView();
      case '.jpg':
      case '.jpeg':
      case '.png':
        return _buildImageView();
      case '.txt':
        return _buildTextView();
      default:
        return _buildUnsupportedView();
    }
  }

  Widget _buildPdfView() {
    if (_localPath == null) {
      return Center(
        child: Text('Error loading PDF', style: TextStyle(color: Colors.white)),
      );
    }

    return PDFView(
      filePath: _localPath!,
      enableSwipe: true,
      swipeHorizontal: false,
      autoSpacing: false,
      pageFling: true,
      pageSnap: true,
      defaultPage: 0,
      fitPolicy: FitPolicy.BOTH,
      preventLinkNavigation: false,
      onRender: (pages) {
        setState(() {
          _isLoading = false;
        });
      },
      onError: (error) {
        print('PDF Error: $error');
      },
    );
  }

  Widget _buildImageView() {
    return InteractiveViewer(
      panEnabled: true,
      minScale: 0.5,
      maxScale: 4.0,
      child: Center(
        child: CachedNetworkImage(
          imageUrl: _docData['downloadUrl'],
          placeholder: (context, url) =>
              CircularProgressIndicator(color: Colors.white),
          errorWidget: (context, url, error) =>
              Icon(Icons.error, color: Colors.white, size: 64),
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  Widget _buildTextView() {
    return FutureBuilder<String>(
      future: _loadTextContent(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: Colors.white));
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error loading text file',
              style: TextStyle(color: Colors.white),
            ),
          );
        }

        return Container(
          padding: EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Text(
              snapshot.data ?? 'No content',
              style: TextStyle(color: Colors.white, fontSize: 16, height: 1.5),
            ),
          ),
        );
      },
    );
  }

  Widget _buildUnsupportedView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.insert_drive_file, size: 80, color: Colors.white70),
          SizedBox(height: 16),
          Text(
            'Preview not available',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'This file type cannot be previewed',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _downloadDocument,
            icon: Icon(Icons.download),
            label: Text('Download to view'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF667eea),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadDocument() async {
    try {
      String extension = _docData['fileExtension'] ?? '';

      if (extension.toLowerCase() == '.pdf') {
        await _downloadForViewing();
      }

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading document: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _downloadForViewing() async {
    try {
      String url = _docData['downloadUrl'];
      String fileName = _docData['fileName'];

      final response = await http.get(Uri.parse(url));
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/$fileName');

      await file.writeAsBytes(response.bodyBytes);
      _localPath = file.path;
    } catch (e) {
      print('Error downloading file: $e');
    }
  }

  Future<String> _loadTextContent() async {
    try {
      String url = _docData['downloadUrl'];
      final response = await http.get(Uri.parse(url));
      return response.body;
    } catch (e) {
      return 'Error loading content: $e';
    }
  }

  // In document_viewer_screen.dart

  void _shareDocument() async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(width: 16),
              Text(
                'Preparing to share...',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),
          backgroundColor: Colors.black87,
        ),
      );

      String downloadUrl = _docData['downloadUrl'];
      String fileName = _docData['fileName'];

      final DocumentService documentService = DocumentService();
      await documentService.shareDocument(downloadUrl, fileName);

      Navigator.pop(context); // Close loading dialog
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Share failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _downloadDocument() async {
    try {
      String downloadUrl = _docData['downloadUrl'];
      String fileName = _docData['fileName'];

      // Show download progress dialog with context for permissions
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => DownloadProgressDialog(
          fileName: fileName,
          downloadFuture: DocumentService().downloadDocument(
            context,
            downloadUrl,
            fileName,
          ), // Fixed: added context
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Download failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showDocumentInfo() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            SizedBox(height: 24),
            Text(
              'Document Information',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3748),
              ),
            ),
            SizedBox(height: 20),
            _buildInfoRow('Name', _docData['fileName'] ?? 'Unknown'),
            _buildInfoRow(
              'Type',
              _docData['fileExtension']?.toUpperCase() ?? 'Unknown',
            ),
            _buildInfoRow('Size', _formatFileSize(_docData['fileSize'] ?? 0)),
            _buildInfoRow('Uploaded', _formatDate(_docData['uploadedAt'])),
            SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF667eea),
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: Color(0xFF2D3748),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return 'Unknown';
    if (timestamp is Timestamp) {
      DateTime date = timestamp.toDate();
      return '${date.day}/${date.month}/${date.year}';
    }
    return 'Unknown';
  }
}
