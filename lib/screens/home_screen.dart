// ignore_for_file: unused_field

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../services/auth_service.dart';
import '../services/document_service.dart';
import '../services/folder_service.dart';
import '../models/folder_model.dart';
import 'document_viewer_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';
import '../widgets/download_progress_dialog.dart';
import '../widgets/rename_dialog.dart';
import '../widgets/upload_progress_widget.dart';
import 'notes_screen.dart';
import '../services/bulk_operations_service.dart';
import '../widgets/move_to_folder_dialog.dart';
import 'pdf_maker_screen.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final DocumentService _documentService = DocumentService();
  final FolderService _folderService = FolderService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late TabController _tabController;
  bool _isUploading = false;
  String _searchQuery = '';

  // Bottom navigation
  int _currentIndex = 0;
  PageController _pageController = PageController();

  // Selection mode
  Set<String> _selectedDocuments = {};
  bool _isSelectionMode = false;

  // Folder navigation
  String? _currentFolderId;
  List<Folder> _breadcrumbPath = [];
  bool _isGridView = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this); // Changed to 4 tabs
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        children: [
          _buildHomePage(),
          NotesScreen(),
          SearchScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  Widget _buildHomePage() {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: _buildAppBar(),
      body: Column(
        children: [
          UploadProgressWidget(documentService: _documentService),
          if (_breadcrumbPath.isNotEmpty) _buildBreadcrumb(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildFolderView(),
                _buildAllDocuments(),
                _buildFavorites(),
                _buildRecent(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _buildFAB(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      elevation: 0,
      backgroundColor: Colors.white,
      title: _isSelectionMode
          ? Text(
              '${_selectedDocuments.length} selected',
              style: TextStyle(color: Color(0xFF2D3748), fontSize: 18),
            )
          : Column(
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
      actions: _isSelectionMode
          ? [
              IconButton(
                icon: Icon(Icons.drive_file_move, color: Color(0xFF667eea)),
                onPressed: _showMoveToFolderDialog,
                tooltip: 'Move to Folder',
              ),
              IconButton(
                icon: Icon(Icons.download, color: Color(0xFF667eea)),
                onPressed: _downloadSelected,
                tooltip: 'Download Selected',
              ),
              IconButton(
                icon: Icon(Icons.delete, color: Colors.red),
                onPressed: _deleteSelected,
                tooltip: 'Delete Selected',
              ),
              IconButton(
                icon: Icon(Icons.close, color: Colors.grey[600]),
                onPressed: () {
                  setState(() {
                    _isSelectionMode = false;
                    _selectedDocuments.clear();
                  });
                },
                tooltip: 'Cancel Selection',
              ),
            ]
          : [
              if (_tabController.index == 0) // Only show on folder tab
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
              IconButton(
                icon: Icon(Icons.cloud_upload, color: Color(0xFF667eea)),
                onPressed: _uploadMultipleDocuments,
              ),
              PopupMenuButton<String>(
                onSelected: _handleAppBarMenuAction,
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
      bottom: _isSelectionMode
          ? null
          : TabBar(
              controller: _tabController,
              labelColor: Color(0xFF667eea),
              unselectedLabelColor: Colors.grey[600],
              indicatorColor: Color(0xFF667eea),
              indicatorWeight: 3,
              isScrollable: true,
              tabs: [
                Tab(text: 'Folders'),
                Tab(text: 'All Documents'),
                Tab(text: 'Favorites'),
                Tab(text: 'Recent'),
              ],
            ),
    );
  }

  // Show move to folder dialog
  Future<void> _showMoveToFolderDialog() async {
    if (_selectedDocuments.isEmpty) return;

    String? selectedFolderId = await showDialog<String>(
      context: context,
      builder: (context) =>
          MoveToFolderDialog(documentCount: _selectedDocuments.length),
    );

    if (selectedFolderId != null || selectedFolderId == null) {
      // selectedFolderId can be null (root folder) or actual folder ID
      await _moveToFolder(selectedFolderId);
    }
  }

  // Move documents to folder
  Future<void> _moveToFolder(String? folderId) async {
    try {
      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(color: Color(0xFF667eea)),
              SizedBox(width: 16),
              Text('Moving ${_selectedDocuments.length} documents...'),
            ],
          ),
        ),
      );

      await bulkMoveToFolder(_selectedDocuments.toList(), folderId);

      Navigator.pop(context); // Close loading dialog

      String folderName = folderId == null ? 'Root Folder' : 'Folder';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_selectedDocuments.length} documents moved to $folderName',
          ),
          backgroundColor: Colors.green,
        ),
      );

      setState(() {
        _selectedDocuments.clear();
        _isSelectionMode = false;
      });
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error moving documents: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Bulk move documents to folder
  Future<void> bulkMoveToFolder(
    List<String> documentIds,
    String? folderId,
  ) async {
    WriteBatch batch = _firestore.batch();

    for (String docId in documentIds) {
      DocumentReference docRef = _firestore.collection('documents').doc(docId);
      batch.update(docRef, {
        'folderId': folderId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  // Update your existing method to add move option
  void _handleMenuAction(String action, QueryDocumentSnapshot doc) async {
    switch (action) {
      case 'share':
        await _shareDocument(doc);
        break;
      case 'rename':
        await _renameDocument(doc);
        break;
      case 'download':
        await _downloadDocument(doc);
        break;
      case 'move':
        await _showSingleDocumentMoveDialog(doc);
        break;
      case 'delete':
        await _deleteDocument(doc);
        break;
    }
  }

  // Move single document to folder
  Future<void> _showSingleDocumentMoveDialog(QueryDocumentSnapshot doc) async {
    String? selectedFolderId = await showDialog<String>(
      context: context,
      builder: (context) => MoveToFolderDialog(documentCount: 1),
    );

    if (selectedFolderId != null || selectedFolderId == null) {
      try {
        await bulkMoveToFolder([doc.id], selectedFolderId);

        String folderName = selectedFolderId == null ? 'Root Folder' : 'Folder';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Document moved to $folderName'),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error moving document: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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

  Widget _buildFolderView() {
    return StreamBuilder<List<Folder>>(
      stream: _folderService.getFolders(parentId: _currentFolderId),
      builder: (context, folderSnapshot) {
        if (folderSnapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingState();
        }

        return StreamBuilder<QuerySnapshot>(
          stream: _documentService.getDocumentsInFolder(
            folderId: _currentFolderId,
          ),
          builder: (context, docSnapshot) {
            if (docSnapshot.connectionState == ConnectionState.waiting) {
              return _buildLoadingState();
            }

            List<Folder> folders = folderSnapshot.data ?? [];
            List<QueryDocumentSnapshot> documents =
                docSnapshot.data?.docs ?? [];

            if (folders.isEmpty && documents.isEmpty) {
              return _buildEmptyFolderState();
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
                    _buildFolderDocumentsGrid(documents),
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

  Widget _buildFolderDocumentsGrid(List<QueryDocumentSnapshot> documents) {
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
          return _buildFolderDocumentCard(documents[index]);
        },
      );
    } else {
      return ListView.builder(
        shrinkWrap: true,
        physics: NeverScrollableScrollPhysics(),
        itemCount: documents.length,
        itemBuilder: (context, index) {
          return _buildDocumentCard(documents[index]);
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
              Icon(Icons.folder, size: 48, color: Color(0xFF667eea)),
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
              value: 'open',
              child: Row(
                children: [
                  Icon(Icons.open_in_new, size: 16),
                  SizedBox(width: 8),
                  Text('Open'),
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

  Widget _buildFolderDocumentCard(QueryDocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    String fileName = data['fileName'] ?? 'Unknown';
    String fileExtension = data['fileExtension'] ?? '';
    int fileSize = data['fileSize'] ?? 0;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _openDocument(doc),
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
                style: TextStyle(fontSize: 10, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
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

        var favoritesDocs =
            snapshot.data?.docs
                .where(
                  (doc) =>
                      (doc.data() as Map<String, dynamic>)['isFavorite'] ==
                      true,
                )
                .toList() ??
            [];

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
    bool isSelected = _selectedDocuments.contains(doc.id);

    return Card(
      elevation: isSelected ? 8 : 3,
      margin: EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      color: isSelected ? Color(0xFF667eea).withOpacity(0.1) : Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () {
          if (_isSelectionMode) {
            _toggleSelection(doc.id);
          } else {
            _openDocument(doc);
          }
        },
        onLongPress: () {
          if (!_isSelectionMode) {
            setState(() {
              _isSelectionMode = true;
              _selectedDocuments.add(doc.id);
            });
          }
        },
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              if (_isSelectionMode)
                Container(
                  margin: EdgeInsets.only(right: 16),
                  child: Icon(
                    isSelected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: isSelected ? Color(0xFF667eea) : Colors.grey,
                  ),
                ),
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
              if (!_isSelectionMode)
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
                        PopupMenuItem(
                          value: 'share',
                          child: Row(
                            children: [
                              Icon(Icons.share, size: 18, color: Colors.blue),
                              SizedBox(width: 8),
                              Text('Share'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'download',
                          child: Row(
                            children: [
                              Icon(
                                Icons.download,
                                size: 18,
                                color: Colors.green,
                              ),
                              SizedBox(width: 8),
                              Text('Download'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'move',
                          child: Row(
                            children: [
                              Icon(
                                Icons.drive_file_move,
                                size: 18,
                                color: Colors.orange,
                              ),
                              SizedBox(width: 8),
                              Text('Move to Folder'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'rename',
                          child: Row(
                            children: [
                              Icon(Icons.edit, size: 18, color: Colors.orange),
                              SizedBox(width: 8),
                              Text('Rename'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete, size: 18, color: Colors.red),
                              SizedBox(width: 8),
                              Text('Delete'),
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
      ),
    );
  }

  Widget _buildEmptyFolderState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_open, size: 80, color: Colors.grey[400]),
          SizedBox(height: 16),
          Text(
            _currentFolderId == null
                ? 'No folders or documents yet'
                : 'This folder is empty',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Create folders or upload documents to get started',
            style: TextStyle(color: Colors.grey[600]),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: _showCreateFolderDialog,
                icon: Icon(Icons.create_new_folder),
                label: Text('Create Folder'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF667eea),
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _uploadDocument,
                icon: Icon(Icons.upload_file),
                label: Text('Upload Document'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ],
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
          Icon(Icons.folder_open, size: 80, color: Colors.grey[400]),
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
          Icon(Icons.favorite_border, size: 80, color: Colors.grey[400]),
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
    if (_isSelectionMode) return SizedBox.shrink();

    return FloatingActionButton(
      heroTag: "main_fab",
      onPressed: _showCreateOptions,
      backgroundColor: Color(0xFF667eea),
      child: Icon(Icons.add, color: Colors.white),
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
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
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
          _pageController.animateToPage(
            index,
            duration: Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: Color(0xFF667eea),
        unselectedItemColor: Colors.grey[600],
        elevation: 0,
        items: [
          BottomNavigationBarItem(
            icon: Icon(Icons.folder),
            activeIcon: Icon(Icons.folder),
            label: 'Documents',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.note),
            activeIcon: Icon(Icons.note),
            label: 'Notes',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            activeIcon: Icon(Icons.search),
            label: 'Search',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  // Helper methods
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

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  void _toggleSelection(String docId) {
    setState(() {
      if (_selectedDocuments.contains(docId)) {
        _selectedDocuments.remove(docId);
        if (_selectedDocuments.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedDocuments.add(docId);
      }
    });
  }

  // Navigation and Action Methods
  void _navigateToFolder(String? folderId, String? folderName) async {
    setState(() {
      _currentFolderId = folderId;
    });

    if (folderId != null) {
      List<Folder> path = await _folderService.getFolderPath(folderId);
      setState(() {
        _breadcrumbPath = path;
      });
    } else {
      setState(() {
        _breadcrumbPath = [];
      });
    }
  }

  void _handleAppBarMenuAction(String action) {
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
      case 'open':
        _navigateToFolder(folder.id, folder.name);
        break;
      case 'rename':
        _showRenameFolderDialog(folder);
        break;
      case 'delete':
        _showDeleteFolderDialog(folder);
        break;
    }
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
            ListTile(
              leading: Icon(Icons.add_box, color: Color(0xFF667eea)),
              title: Text('Upload Multiple'),
              onTap: () {
                Navigator.pop(context);
                _uploadMultipleDocuments();
              },
            ),
            ListTile(
              leading: Icon(Icons.picture_as_pdf, color: Color(0xFF667eea)),
              title: Text('PDF Maker'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => PDFMakerScreen()),
                ).then((_) {
                  Navigator.pop(context);
                });
          //                 FloatingActionButton(
          //   onPressed: () => Navigator.push(
          //     context,
          //     MaterialPageRoute(builder: (context) => PDFMakerScreen()),
          //   ),
          //   child: Icon(Icons.picture_as_pdf),
          // ),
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
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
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
                _openDocument(doc);
              },
            ),
            ListTile(
              leading: Icon(Icons.drive_file_move),
              title: Text('Move to Folder'),
              onTap: () {
                Navigator.pop(context);
                // TODO: Implement move to folder dialog
              },
            ),
            ListTile(
              leading: Icon(Icons.share),
              title: Text('Share'),
              onTap: () {
                Navigator.pop(context);
                _shareDocument(doc);
              },
            ),
            ListTile(
              leading: Icon(Icons.download),
              title: Text('Download'),
              onTap: () {
                Navigator.pop(context);
                _downloadDocument(doc);
              },
            ),
            ListTile(
              leading: Icon(Icons.edit),
              title: Text('Rename'),
              onTap: () {
                Navigator.pop(context);
                _renameDocument(doc);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete, color: Colors.red),
              title: Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _deleteDocument(doc);
              },
            ),
          ],
        ),
      ),
    );
  }

  // CRUD Operations
  Future<void> _createFolder(String name) async {
    try {
      await _folderService.createFolder(name, parentId: _currentFolderId);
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

  // Document Actions (keep your existing methods)
  Future<void> _uploadDocument() async {
    setState(() => _isUploading = true);

    try {
      var file = await _documentService.pickFile();
      if (file != null) {
        // Upload to current folder
        await _documentService.uploadDocumentToFolder(
          file,
          folderId: _currentFolderId,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Document uploaded successfully!')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error uploading document: $e')));
    } finally {
      setState(() => _isUploading = false);
    }
  }

  Future<void> _uploadMultipleDocuments() async {
    try {
      List<File>? files = await _documentService.pickMultipleFiles();
      if (files != null && files.isNotEmpty) {
        await _documentService.uploadMultipleDocuments(files);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Started uploading ${files.length} file${files.length > 1 ? 's' : ''}',
            ),
            backgroundColor: Color(0xFF667eea),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error selecting files: $e')));
    }
  }

  // Implement bulk download
  Future<void> _downloadSelected() async {
    if (_selectedDocuments.isEmpty) return;

    try {
      // Get selected documents
      List<QueryDocumentSnapshot> selectedDocs = [];

      for (String docId in _selectedDocuments) {
        DocumentSnapshot doc = await FirebaseFirestore.instance
            .collection('documents')
            .doc(docId)
            .get();

        if (doc.exists) {
          selectedDocs.add(doc as QueryDocumentSnapshot);
        }
      }

      if (selectedDocs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No documents found to download')),
        );
        return;
      }

      // Show confirmation dialog
      bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.download, color: Color(0xFF667eea)),
              SizedBox(width: 8),
              Text('Download Documents'),
            ],
          ),
          content: Text(
            'Download ${selectedDocs.length} document${selectedDocs.length > 1 ? 's' : ''} to your device?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF667eea),
                foregroundColor: Colors.white,
              ),
              child: Text('Download'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      await bulkDownloadDocuments(context, selectedDocs);

      setState(() {
        _selectedDocuments.clear();
        _isSelectionMode = false;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error downloading documents: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Download single file helper
  Future<String> _downloadSingleFile(
    String downloadUrl,
    String fileName,
  ) async {
    try {
      // Get download directory
      Directory? directory;
      if (Platform.isAndroid) {
        directory = Directory('/storage/emulated/0/Download');
        if (!directory.existsSync()) {
          directory = await getExternalStorageDirectory();
        }
      } else {
        directory = await getApplicationDocumentsDirectory();
      }

      if (directory == null) {
        directory = await getApplicationDocumentsDirectory();
      }

      // Create unique filename if file exists
      String filePath = '${directory.path}/$fileName';
      int counter = 1;
      String baseName = fileName.split('.').first;
      String extension = fileName.contains('.')
          ? '.${fileName.split('.').last}'
          : '';

      while (File(filePath).existsSync()) {
        filePath = '${directory.path}/${baseName}_$counter$extension';
        counter++;
      }

      // Download file
      final response = await http.get(Uri.parse(downloadUrl));
      if (response.statusCode == 200) {
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);
        return filePath;
      } else {
        throw Exception('Failed to download file');
      }
    } catch (e) {
      throw Exception('Download failed: $e');
    }
  }

  // Bulk download documents
  Future<void> bulkDownloadDocuments(
    BuildContext context,
    List<QueryDocumentSnapshot> documents,
  ) async {
    for (int i = 0; i < documents.length; i++) {
      var doc = documents[i];
      var data = doc.data() as Map<String, dynamic>;
      String downloadUrl = data['downloadUrl'];
      String fileName = data['fileName'];

      // Show progress dialog for each file
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: Text('Downloading ${i + 1} of ${documents.length}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: i / documents.length,
                backgroundColor: Colors.grey[300],
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
              ),
              SizedBox(height: 16),
              Text('Downloading: $fileName'),
              SizedBox(height: 16),
              FutureBuilder(
                future: _downloadSingleFile(downloadUrl, fileName),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.done) {
                    // Auto close after 1 second
                    Future.delayed(Duration(seconds: 1), () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                    });

                    if (snapshot.hasError) {
                      return Column(
                        children: [
                          Icon(Icons.error, color: Colors.red),
                          Text('Download failed'),
                        ],
                      );
                    } else {
                      return Column(
                        children: [
                          Icon(Icons.check_circle, color: Colors.green),
                          Text('Download complete'),
                        ],
                      );
                    }
                  }
                  return CircularProgressIndicator();
                },
              ),
            ],
          ),
        ),
      );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('All ${documents.length} files downloaded successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // Implement bulk delete
  Future<void> _deleteSelected() async {
    if (_selectedDocuments.isEmpty) return;

    bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning, color: Colors.orange),
            SizedBox(width: 8),
            Text('Delete Documents'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Are you sure you want to delete ${_selectedDocuments.length} document${_selectedDocuments.length > 1 ? 's' : ''}?',
            ),
            SizedBox(height: 16),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.info, color: Colors.red, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This action cannot be undone.',
                      style: TextStyle(color: Colors.red[800], fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(color: Color(0xFF667eea)),
              SizedBox(width: 16),
              Text('Deleting ${_selectedDocuments.length} documents...'),
            ],
          ),
        ),
      );

      await bulkDeleteDocuments(_selectedDocuments.toList());

      Navigator.pop(context); // Close loading dialog

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_selectedDocuments.length} documents deleted successfully',
          ),
          backgroundColor: Colors.green,
        ),
      );

      setState(() {
        _selectedDocuments.clear();
        _isSelectionMode = false;
      });
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting documents: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Bulk delete documents
  Future<void> bulkDeleteDocuments(List<String> documentIds) async {
    WriteBatch batch = _firestore.batch();

    for (String docId in documentIds) {
      DocumentReference docRef = _firestore.collection('documents').doc(docId);
      batch.delete(docRef);
    }

    await batch.commit();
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

  // void _handleMenuAction(String action, QueryDocumentSnapshot doc) async {
  //   switch (action) {
  //     case 'share':
  //       await _shareDocument(doc);
  //       break;
  //     case 'rename':
  //       await _renameDocument(doc);
  //       break;
  //     case 'download':
  //       await _downloadDocument(doc);
  //       break;
  //     case 'move':
  //       // TODO: Implement move to folder
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(content: Text('Move to folder feature coming soon!')),
  //       );
  //       break;
  //     case 'delete':
  //       await _deleteDocument(doc);
  //       break;
  //   }
  // }

  Future<void> _shareDocument(QueryDocumentSnapshot doc) async {
    try {
      var data = doc.data() as Map<String, dynamic>;
      String downloadUrl = data['downloadUrl'];
      String fileName = data['fileName'];

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(color: Color(0xFF667eea)),
              SizedBox(width: 16),
              Text('Preparing to share...'),
            ],
          ),
        ),
      );

      await _documentService.shareDocument(downloadUrl, fileName);
      Navigator.pop(context);
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Share failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _renameDocument(QueryDocumentSnapshot doc) async {
    var data = doc.data() as Map<String, dynamic>;
    String currentName = data['fileName'];

    showDialog(
      context: context,
      builder: (context) => RenameDialog(
        currentName: currentName,
        onRename: (newName) async {
          await _documentService.renameDocument(doc.id, newName);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Document renamed successfully'),
              backgroundColor: Colors.green,
            ),
          );
        },
      ),
    );
  }

  Future<void> _downloadDocument(QueryDocumentSnapshot doc) async {
    var data = doc.data() as Map<String, dynamic>;
    String downloadUrl = data['downloadUrl'];
    String fileName = data['fileName'];

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => DownloadProgressDialog(
        fileName: fileName,
        downloadFuture: _documentService.downloadDocument(
          context,
          downloadUrl,
          fileName,
        ),
      ),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Document deleted successfully')));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pageController.dispose();
    super.dispose();
  }
}
