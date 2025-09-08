import 'package:flutter/material.dart';
import '../services/document_service.dart';
import 'package:path/path.dart' as path;

class UploadProgressWidget extends StatefulWidget {
  final DocumentService documentService;

  UploadProgressWidget({required this.documentService});

  @override
  _UploadProgressWidgetState createState() => _UploadProgressWidgetState();
}

class _UploadProgressWidgetState extends State<UploadProgressWidget> {
  List<UploadTask> _uploads = [];

  @override
  void initState() {
    super.initState();
    widget.documentService.addUploadListener(_onUploadUpdate);
  }

  @override
  void dispose() {
    widget.documentService.removeUploadListener(_onUploadUpdate);
    super.dispose();
  }

  void _onUploadUpdate(List<UploadTask> uploads) {
    if (mounted) {
      setState(() {
        _uploads = uploads;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_uploads.isEmpty) return SizedBox.shrink();

    return Container(
      margin: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.cloud_upload, color: Color(0xFF667eea)),
                SizedBox(width: 8),
                Text(
                  'Uploading ${_uploads.length} file${_uploads.length > 1 ? 's' : ''}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
                Spacer(),
                IconButton(
                  icon: Icon(Icons.close, size: 20),
                  onPressed: () {
                    // Cancel all uploads
                    for (var upload in _uploads) {
                      widget.documentService.cancelUpload(upload.id);
                    }
                  },
                ),
              ],
            ),
          ),
          Divider(height: 1),
          ListView.builder(
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            itemCount: _uploads.length,
            itemBuilder: (context, index) {
              return _buildUploadItem(_uploads[index]);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildUploadItem(UploadTask uploadTask) {
    double progress = 0.0;
    if (uploadTask.snapshot != null && uploadTask.snapshot!.totalBytes > 0) {
      progress =
          uploadTask.snapshot!.bytesTransferred /
          uploadTask.snapshot!.totalBytes;
    }

    String status = 'Preparing...';
    Color statusColor = Colors.orange;

    if (uploadTask.error != null) {
      status = 'Failed';
      statusColor = Colors.red;
    } else if (uploadTask.isCancelled) {
      status = 'Cancelled';
      statusColor = Colors.grey;
    } else if (uploadTask.isCompleted) {
      status = 'Completed';
      statusColor = Colors.green;
      progress = 1.0;
    } else if (uploadTask.snapshot != null) {
      status = 'Uploading...';
      statusColor = Color(0xFF667eea);
    }

    return Padding(
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _getFileColor(path.extension(uploadTask.fileName)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              _getFileIcon(path.extension(uploadTask.fileName)),
              color: Colors.white,
              size: 20,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  uploadTask.fileName,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3748),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      status,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      ' • ${_formatFileSize(uploadTask.fileSize)}',
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                    if (progress > 0 && !uploadTask.isCompleted)
                      Text(
                        ' • ${(progress * 100).toInt()}%',
                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                      ),
                  ],
                ),
                SizedBox(height: 8),
                LinearProgressIndicator(
                  value: progress,
                  backgroundColor: Colors.grey[300],
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                ),
              ],
            ),
          ),
          SizedBox(width: 8),
          if (!uploadTask.isCompleted && uploadTask.error == null)
            IconButton(
              icon: Icon(Icons.close, color: Colors.red, size: 20),
              onPressed: () {
                widget.documentService.cancelUpload(uploadTask.id);
              },
            ),
        ],
      ),
    );
  }

  Color _getFileColor(String extension) {
    switch (extension.toLowerCase()) {
      case '.pdf':
        return Colors.red;
      case '.doc':
      case '.docx':
        return Colors.blue;
      case '.txt':
        return Colors.grey;
      case '.jpg':
      case '.jpeg':
      case '.png':
        return Colors.green;
      default:
        return Colors.orange;
    }
  }

  IconData _getFileIcon(String extension) {
    switch (extension.toLowerCase()) {
      case '.pdf':
        return Icons.picture_as_pdf;
      case '.doc':
      case '.docx':
        return Icons.description;
      case '.txt':
        return Icons.text_snippet;
      case '.jpg':
      case '.jpeg':
      case '.png':
        return Icons.image;
      default:
        return Icons.insert_drive_file;
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
