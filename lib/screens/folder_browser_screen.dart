import 'package:flutter/material.dart';
import '../models/folder_model.dart';
import '../services/folder_service.dart';
import '../services/document_service.dart';
import 'document_viewer_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FolderBrowserScreen extends StatefulWidget {
  final String? parentFolderId;
  final String? folderName;

  FolderBrowserScreen({
    this.parentFolderId,
    this.folderName,
  });

  @override
  _FolderBrowserScreenState createState() => _FolderBrowserScreenState();
}

class _FolderBrowserScreenState extends State<FolderBrowserScreen> {
  final FolderService _folderService = FolderService();
  final DocumentService _documentService = DocumentService();
  
  bool _isGridView = true;
  List<Folder> _breadcrumbPath = [];

  @override
  void initState() {
    super.initState();
    _loadBreadcrumbPath();
  }

  Future<void> _loadBreadcrumbPath() async {
    if (widget.parentFolderId != null) {
      List<Folder> path = await _folderService.getFolderPath(widget.parentFolderId!);
      setState(() {
        _breadcrumbPath = path;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: _buildAppBar(),
      body: Column(
        children: [
          if (_breadcrumbPath.isNotEmpty) _buildBreadcrumb(),
          Expanded(child: _buildContent()),
        ],
      ),
      floatingActionButton: _buildFAB(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      title: Text(
        widget.folderName ?? 'Documents',
        style: TextStyle(
          color: Color(0xFF2D3748),
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      actions: [
        IconButton(
          icon: Icon(
            _isGridView ? Icons.view_list : Icons.grid_view,
            color: Color(0xFF667eea),
          ),
          onPressed: () {
            setState(() {
              _isGridView = !_isGridView;
            });
          },
        ),
        PopupMenuButton<String>(
          onSelected: _handleMenuAction,
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'new_folder',
              child: Row(
                children: [
                  Icon(Icons.create_new_folder, size: 18),
                  SizedBox(width: 8),
                  Text('New Folder'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'upload',
              child: Row(
                children: [
                  Icon(Icons.upload_file, size: 18),
                  SizedBox(width: 8),
                  Text('Upload File'),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBreadcrumb() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.white,
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _navigateToFolder(null, 'Home'),
            child: Text(
              'Home',
              style: TextStyle(
                color: Color(0xFF667eea),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          for (int i = 0; i < _breadcrumbPath.length; i++) ...[
            Icon(Icons.chevron_right, size: 16, color: Colors.grey[600]),
            GestureDetector(
              onTap: i == _breadcrumbPath.length - 1
                  ? null
                  : () => _navigateToFolder(
                      _breadcrumbPath[i].id,
                      _breadcrumbPath[i].name,
                    ),
              child: Text(
                _breadcrumbPath[i].name,
                style: TextStyle(
                  color: i == _breadcrumbPath.length - 1
                      ? Colors.grey[600]
                      : Color(0xFF667eea),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContent() {
    return StreamBuilder<List<Folder>>(
      stream: _folderService.getFolders(parentId: widget.parentFolderId),
      builder: (context, folderSnapshot) {
        if (folderSnapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator());
        }

        return StreamBuilder<QuerySnapshot>(
          stream: _documentService.getDocumentsInFolder(folderId: widget.parentFolderId),
          builder: (context, docSnapshot) {
            if (docSnapshot.connectionState == ConnectionState.waiting) {
              return Center(child: CircularProgressIndicator());
            }

            List<Folder> folders = folderSnapshot.data ?? [];
            List<QueryDocumentSnapshot> documents = docSnapshot.data?.docs ?? [];

            if (folders.isEmpty && documents.isEmpty) {
              return _buildEmptyState();
            }

            return SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (folders.isNotEmpty) ...[
                    Text(
                      'FOLDERS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[600],
                        letterSpacing: 1.2,
                      ),
                    ),
                    SizedBox(height: 8),
                    _buildFoldersGrid(folders),
                    SizedBox(height: 24),
                  ],
                  if (documents.isNotEmpty) ...[
                    Text(
                      'DOCUMENTS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[600],
                        letterSpacing: 1.2,
                      ),
                    ),
                    SizedBox(height: 8),
                    _buildDocumentsGrid(documents),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFoldersGrid(List<Folder> folders) {
    if (_isGridView) {
      return GridView.builder(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.2,
        ),
        itemCount: folders.length,
        itemBuilder: (context, index) {
          return _buildFolderCard(folders[index]);
        },
      );
    } else {
      return ListView.builder(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        itemCount: folders.length,
        itemBuilder: (context, index) {
          return _buildFolderListItem(folders[index]);
        },
      );
    }
  }

  Widget _buildDocumentsGrid(List<QueryDocumentSnapshot> documents) {
    if (_isGridView) {
      return GridView.builder(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.8,
        ),
        itemCount: documents.length,
        itemBuilder: (context, index) {
          return _buildDocumentCard(documents[index]);
        },
      );
    } else {
      return ListView.builder(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        itemCount: documents.length,
        itemBuilder: (context, index) {
          return _buildDocumentListItem(documents[index]);
        },
      );
    }
  }

  Widget _buildFolderCard(Folder folder) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _navigateToFolder(folder.id, folder.name),
        onLongPress: () => _showFolderOptions(folder),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.folder,
                size: 48,
                color: Color(0xFF667eea),
              ),
              SizedBox(height: 8),
              Text(
                folder.name,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D3748),
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFolderListItem(Folder folder) {
    return Card(
      elevation: 2,
      margin: EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        onTap: () => _navigateToFolder(folder.id, folder.name),
        onLongPress: () => _showFolderOptions(folder),
        leading: Icon(Icons.folder, color: Color(0xFF667eea), size: 32),
        title: Text(
          folder.name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF2D3748),
          ),
        ),
        subtitle: Text(
          'Created ${_formatDate(folder.createdAt)}',
          style: TextStyle(fontSize: 12),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) => _handleFolderAction(value, folder),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'rename',
              child: Row(
                children: [
                  Icon(Icons.edit, size: 16),
                  SizedBox(width: 8),
                  Text('Rename'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'move',
              child: Row(
                children: [
                  Icon(Icons.drive_file_move, size: 16),
                  SizedBox(width: 8),
                  Text('Move'),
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
      ),
    );
  }

  Widget _buildDocumentCard(QueryDocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    String fileName = data['fileName'] ?? 'Unknown';
    String fileExtension = data['fileExtension'] ?? '';
    int fileSize = data['fileSize'] ?? 0;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DocumentViewerScreen(document: doc),
          ),
        ),
        onLongPress: () => _showDocumentOptions(doc),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _getFileColor(fileExtension),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  _getFileIcon(fileExtension),
                  color: Colors.white,
                  size: 24,
                ),
              ),
              SizedBox(height: 8),
              Text(
                fileName,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D3748),
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: 4),
              Text(
                _formatFileSize(fileSize),
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentListItem(QueryDocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    String fileName = data['fileName'] ?? 'Unknown';
    String fileExtension = data['fileExtension'] ?? '';
    int fileSize = data['fileSize'] ?? 0;

    return Card(
      elevation: 2,
      margin: EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ListTile(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DocumentViewerScreen(document: doc),
          ),
        ),
        onLongPress: () => _showDocumentOptions(doc),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _getFileColor(fileExtension),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            _getFileIcon(fileExtension),
            color: Colors.white,
            size: 20,
          ),
        ),
        title: Text(
          fileName,
          style: TextStyle(fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${fileExtension.toUpperCase()} • ${_formatFileSize(fileSize)}',
          style: TextStyle(fontSize: 12),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) => _handleDocumentAction(value, doc),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'move',
              child: Row(
                children: [
                  Icon(Icons.drive_file_move, size: 16),
                  SizedBox(width: 8),
                  Text('Move'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'rename',
              child: Row(
                children: [
                  Icon(Icons.edit, size: 16),
                  SizedBox(width: 8),
                  Text('Rename'),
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
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_open, size: 80, color: Colors.grey[400]),
          SizedBox(height: 16),
          Text(
            'This folder is empty',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Add files or create folders',
            style: TextStyle(color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildFAB() {
    return FloatingActionButton(
      onPressed: () => _showCreateOptions(),
      backgroundColor: Color(0xFF667eea),
      child: Icon(Icons.add, color: Colors.white),
    );
  }

  // Action Methods
  void _handleMenuAction(String action) {
    switch (action) {
      case 'new_folder':
        _showCreateFolderDialog();
        break;
      case 'upload':
        _uploadDocument();
        break;
    }
  }

  void _handleFolderAction(String action, Folder folder) {
    switch (action) {
      case 'rename':
        _showRenameFolderDialog(folder);
        break;
      case 'move':
        _showMoveFolderDialog(folder);
        break;
      case 'delete':
        _showDeleteFolderDialog(folder);
        break;
    }
  }

  void _handleDocumentAction(String action, QueryDocumentSnapshot doc) {
    switch (action) {
      case 'move':
        _showMoveDocumentDialog(doc);
        break;
      case 'rename':
        // Use existing rename functionality
        break;
      case 'delete':
        // Use existing delete functionality
        break;
    }
  }

  void _navigateToFolder(String? folderId, String folderName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FolderBrowserScreen(
          parentFolderId: folderId,
          folderName: folderName,
        ),
      ),
    );
  }

  void _showCreateOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.create_new_folder, color: Color(0xFF667eea)),
              title: Text('Create Folder'),
              onTap: () {
                Navigator.pop(context);
                _showCreateFolderDialog();
              },
            ),
            ListTile(
              leading: Icon(Icons.upload_file, color: Color(0xFF667eea)),
              title: Text('Upload Document'),
              onTap: () {
                Navigator.pop(context);
                _uploadDocument();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateFolderDialog() {
    String folderName = '';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Create New Folder'),
        content: TextField(
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Folder name',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onChanged: (value) => folderName = value,
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(context);
              _createFolder(value.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (folderName.trim().isNotEmpty) {
                Navigator.pop(context);
                _createFolder(folderName.trim());
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF667eea),
              foregroundColor: Colors.white,
            ),
            child: Text('Create'),
          ),
        ],
      ),
    );
  }

  void _showRenameFolderDialog(Folder folder) {
    String newName = folder.name;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Rename Folder'),
        content: TextField(
          autofocus: true,
          controller: TextEditingController(text: folder.name),
          decoration: InputDecoration(
            hintText: 'Folder name',
            border: OutlineInputBorder(),
          ),
          onChanged: (value) => newName = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (newName.trim().isNotEmpty) {
                Navigator.pop(context);
                _renameFolder(folder.id, newName.trim());
              }
            },
            child: Text('Rename'),
          ),
        ],
      ),
    );
  }

  void _showDeleteFolderDialog(Folder folder) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Folder'),
        content: Text(
          'Are you sure you want to delete "${folder.name}" and all its contents? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteFolder(folder.id);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showFolderOptions(Folder folder) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.open_in_new),
              title: Text('Open'),
              onTap: () {
                Navigator.pop(context);
                _navigateToFolder(folder.id, folder.name);
              },
            ),
            ListTile(
              leading: Icon(Icons.edit),
              title: Text('Rename'),
              onTap: () {
                Navigator.pop(context);
                _showRenameFolderDialog(folder);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete, color: Colors.red),
              title: Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _showDeleteFolderDialog(folder);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showDocumentOptions(QueryDocumentSnapshot doc) {
    // Implement document options similar to existing functionality
  }

  void _showMoveFolderDialog(Folder folder) {
    // TODO: Implement move folder functionality
  }

  void _showMoveDocumentDialog(QueryDocumentSnapshot doc) {
    // TODO: Implement move document functionality
  }

  Future<void> _createFolder(String name) async {
    try {
      await _folderService.createFolder(name, parentId: widget.parentFolderId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Folder "$name" created successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error creating folder: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _renameFolder(String folderId, String newName) async {
    try {
      await _folderService.renameFolder(folderId, newName);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Folder renamed successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error renaming folder: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _deleteFolder(String folderId) async {
    try {
      await _folderService.deleteFolder(folderId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Folder deleted successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting folder: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _uploadDocument() async {
    try {
      var file = await _documentService.pickFile();
      if (file != null) {
        await _documentService.uploadDocumentToFolder(
          file,
          folderId: widget.parentFolderId,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Document uploaded successfully!')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error uploading document: $e')),
      );
    }
  }

  // Helper methods
  Color _getFileColor(String extension) {
    switch (extension.toLowerCase()) {
      case '.pdf': return Colors.red;
      case '.doc':
      case '.docx': return Colors.blue;
      case '.txt': return Colors.grey;
      case '.jpg':
      case '.jpeg':
      case '.png': return Colors.green;
      default: return Colors.orange;
    }
  }

  IconData _getFileIcon(String extension) {
    switch (extension.toLowerCase()) {
      case '.pdf': return Icons.picture_as_pdf;
      case '.doc':
      case '.docx': return Icons.description;
      case '.txt': return Icons.text_snippet;
      case '.jpg':
      case '.jpeg':
      case '.png': return Icons.image;
      default: return Icons.insert_drive_file;
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
