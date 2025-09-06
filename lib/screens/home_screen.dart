// ignore_for_file: unused_field

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/auth_service.dart';
import '../services/document_service.dart';
// import '../models/document_model.dart';
// import 'auth_screen.dart';
import 'document_viewer_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final DocumentService _documentService = DocumentService();
  
  late TabController _tabController;
  bool _isUploading = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: _buildAppBar(),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildAllDocuments(),
          _buildFavorites(),
          _buildRecent(),
        ],
      ),
      floatingActionButton: _buildFAB(),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      elevation: 0,
      backgroundColor: Colors.white,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Document Vault',
            style: TextStyle(
              color: Color(0xFF2D3748),
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'Your secure storage',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
              fontWeight: FontWeight.normal,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Icon(Icons.search, color: Color(0xFF667eea)),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => SearchScreen()),
          ),
        ),
        IconButton(
          icon: Icon(Icons.person, color: Color(0xFF667eea)),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => ProfileScreen()),
          ),
        ),
      ],
      bottom: TabBar(
        controller: _tabController,
        labelColor: Color(0xFF667eea),
        unselectedLabelColor: Colors.grey[600],
        indicatorColor: Color(0xFF667eea),
        indicatorWeight: 3,
        tabs: [
          Tab(text: 'All Documents'),
          Tab(text: 'Favorites'),
          Tab(text: 'Recent'),
        ],
      ),
    );
  }

  Widget _buildAllDocuments() {
    return StreamBuilder<QuerySnapshot>(
      stream: _documentService.getUserDocuments(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingState();
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildEmptyState();
        }

        return RefreshIndicator(
          onRefresh: () async {
            setState(() {});
          },
          child: ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var doc = snapshot.data!.docs[index];
              return _buildDocumentCard(doc);
            },
          ),
        );
      },
    );
  }

  Widget _buildFavorites() {
    return StreamBuilder<QuerySnapshot>(
      stream: _documentService.getUserDocuments(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingState();
        }

        var favoritesDocs = snapshot.data?.docs.where((doc) => 
          (doc.data() as Map<String, dynamic>)['isFavorite'] == true
        ).toList() ?? [];

        if (favoritesDocs.isEmpty) {
          return _buildEmptyFavoritesState();
        }

        return ListView.builder(
          padding: EdgeInsets.all(16),
          itemCount: favoritesDocs.length,
          itemBuilder: (context, index) {
            return _buildDocumentCard(favoritesDocs[index]);
          },
        );
      },
    );
  }

  Widget _buildRecent() {
    return StreamBuilder<QuerySnapshot>(
      stream: _documentService.getUserDocuments(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingState();
        }

        var recentDocs = snapshot.data?.docs.take(10).toList() ?? [];

        if (recentDocs.isEmpty) {
          return _buildEmptyState();
        }

        return ListView.builder(
          padding: EdgeInsets.all(16),
          itemCount: recentDocs.length,
          itemBuilder: (context, index) {
            return _buildDocumentCard(recentDocs[index]);
          },
        );
      },
    );
  }

  Widget _buildDocumentCard(QueryDocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    String fileName = data['fileName'] ?? 'Unknown';
    String fileExtension = data['fileExtension'] ?? '';
    bool isFavorite = data['isFavorite'] ?? false;
    int fileSize = data['fileSize'] ?? 0;
    
    return Card(
      elevation: 3,
      margin: EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => _openDocument(doc),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              // File icon
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: _getFileColor(fileExtension),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _getFileIcon(fileExtension),
                  color: Colors.white,
                  size: 24,
                ),
              ),
              SizedBox(width: 16),
              
              // File info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fileName,
                      style: TextStyle(
                        fontSize: 16,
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
                          fileExtension.toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            color: _getFileColor(fileExtension),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          ' • ${_formatFileSize(fileSize)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              // Actions
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? Colors.red : Colors.grey,
                    ),
                    onPressed: () => _toggleFavorite(doc.id, isFavorite),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) => _handleMenuAction(value, doc),
                    itemBuilder: (context) => [
                      PopupMenuItem(value: 'share', child: Text('Share')),
                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFF667eea)),
          SizedBox(height: 16),
          Text(
            'Loading your documents...',
            style: TextStyle(color: Colors.grey[600]),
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
          Icon(
            Icons.folder_open,
            size: 80,
            color: Colors.grey[400],
          ),
          SizedBox(height: 16),
          Text(
            'No documents yet',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Tap the + button to upload your first document',
            style: TextStyle(color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _uploadDocument,
            icon: Icon(Icons.add),
            label: Text('Upload Document'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF667eea),
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyFavoritesState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.favorite_border,
            size: 80,
            color: Colors.grey[400],
          ),
          SizedBox(height: 16),
          Text(
            'No favorite documents',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Tap the heart icon on any document to add it to favorites',
            style: TextStyle(color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildFAB() {
    return FloatingActionButton(
      onPressed: _isUploading ? null : _uploadDocument,
      backgroundColor: Color(0xFF667eea),
      child: _isUploading
          ? CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
          : Icon(Icons.add, color: Colors.white),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      height: 60,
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
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildNavItem(Icons.home, 'Home', true),
          _buildNavItem(Icons.search, 'Search', false),
          _buildNavItem(Icons.person, 'Profile', false),
        ],
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, bool isActive) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          icon,
          color: isActive ? Color(0xFF667eea) : Colors.grey[600],
          size: 24,
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: isActive ? Color(0xFF667eea) : Colors.grey[600],
            fontSize: 12,
          ),
        ),
      ],
    );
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

  // Actions
  Future<void> _uploadDocument() async {
    setState(() => _isUploading = true);
    
    try {
      var file = await _documentService.pickFile();
      if (file != null) {
        await _documentService.uploadDocument(file);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Document uploaded successfully!')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error uploading document: $e')),
      );
    } finally {
      setState(() => _isUploading = false);
    }
  }

  void _openDocument(QueryDocumentSnapshot doc) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DocumentViewerScreen(document: doc),
      ),
    );
  }

  Future<void> _toggleFavorite(String docId, bool isFavorite) async {
    await _documentService.toggleFavorite(docId, isFavorite);
  }

  void _handleMenuAction(String action, QueryDocumentSnapshot doc) {
    switch (action) {
      case 'share':
        _shareDocument(doc);
        break;
      case 'rename':
        _renameDocument(doc);
        break;
      case 'delete':
        _deleteDocument(doc);
        break;
    }
  }

  void _shareDocument(QueryDocumentSnapshot doc) {
    // Implement share functionality
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Share functionality coming soon!')),
    );
  }

  void _renameDocument(QueryDocumentSnapshot doc) {
    // Implement rename functionality
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Rename functionality coming soon!')),
    );
  }

  Future<void> _deleteDocument(QueryDocumentSnapshot doc) async {
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Document'),
        content: Text('Are you sure you want to delete this document?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      var data = doc.data() as Map<String, dynamic>;
      await _documentService.deleteDocument(doc.id, data['storageRef']);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Document deleted successfully')),
      );
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
}
