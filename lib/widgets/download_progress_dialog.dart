import 'package:flutter/material.dart';

class DownloadProgressDialog extends StatefulWidget {
  final String fileName;
  final Future<String> downloadFuture;

  DownloadProgressDialog({
    required this.fileName,
    required this.downloadFuture,
  });

  @override
  _DownloadProgressDialogState createState() => _DownloadProgressDialogState();
}

class _DownloadProgressDialogState extends State<DownloadProgressDialog> {
  bool _isCompleted = false;
  bool _hasError = false;
  String? _errorMessage;
  String? _downloadPath;

  @override
  void initState() {
    super.initState();
    _startDownload();
  }

  void _startDownload() async {
    try {
      final path = await widget.downloadFuture;
      setState(() {
        _isCompleted = true;
        _downloadPath = path;
      });
    } catch (e) {
      setState(() {
        _hasError = true;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      title: Row(
        children: [
          Icon(
            _hasError ? Icons.error : _isCompleted ? Icons.check_circle : Icons.download,
            color: _hasError ? Colors.red : _isCompleted ? Colors.green : Color(0xFF667eea),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              _hasError ? 'Download Failed' : _isCompleted ? 'Download Complete' : 'Downloading',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.fileName,
            style: TextStyle(fontWeight: FontWeight.w500),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: 16),
          if (!_isCompleted && !_hasError) ...[
            LinearProgressIndicator(
              backgroundColor: Colors.grey[300],
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
            ),
            SizedBox(height: 8),
            Text('Please wait...', style: TextStyle(color: Colors.grey[600])),
          ],
          if (_isCompleted) ...[
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.folder, color: Colors.green),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Saved to Downloads',
                      style: TextStyle(color: Colors.green[700]),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_hasError) ...[
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _errorMessage ?? 'Unknown error occurred',
                style: TextStyle(color: Colors.red[700]),
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (_isCompleted || _hasError)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
      ],
    );
  }
}
