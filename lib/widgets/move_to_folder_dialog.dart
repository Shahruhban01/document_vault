import 'package:flutter/material.dart';
import '../models/folder_model.dart';
import '../services/folder_service.dart';

class MoveToFolderDialog extends StatefulWidget {
  final int documentCount;

  MoveToFolderDialog({required this.documentCount});

  @override
  _MoveToFolderDialogState createState() => _MoveToFolderDialogState();
}

class _MoveToFolderDialogState extends State<MoveToFolderDialog> {
  final FolderService _folderService = FolderService();
  String? _selectedFolderId;
  String _selectedFolderName = 'None';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.drive_file_move, color: Color(0xFF667eea)),
          SizedBox(width: 8),
          Text('Move ${widget.documentCount} Documents'),
        ],
      ),
      content: Container(
        width: double.maxFinite,
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select destination folder:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF2D3748),
              ),
            ),
            SizedBox(height: 16),
            // Root folder option
            Card(
              color: _selectedFolderId == null ? Color(0xFF667eea).withOpacity(0.1) : null,
              child: RadioListTile<String?>(
                title: Row(
                  children: [
                    Icon(Icons.home, color: Color(0xFF667eea), size: 20),
                    SizedBox(width: 8),
                    Text('Root Folder (No Folder)'),
                  ],
                ),
                value: null,
                groupValue: _selectedFolderId,
                activeColor: Color(0xFF667eea),
                onChanged: (value) {
                  setState(() {
                    _selectedFolderId = value;
                    _selectedFolderName = 'Root Folder';
                  });
                },
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Available Folders:',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
            ),
            SizedBox(height: 8),
            Expanded(
              child: StreamBuilder<List<Folder>>(
                stream: _folderService.getAllFolders(), // We'll need to implement this
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(child: CircularProgressIndicator());
                  }

                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.folder_off, size: 48, color: Colors.grey[400]),
                          SizedBox(height: 16),
                          Text(
                            'No folders available',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    );
                  }

                  List<Folder> folders = snapshot.data!;
                  return ListView.builder(
                    itemCount: folders.length,
                    itemBuilder: (context, index) {
                      Folder folder = folders[index];
                      bool isSelected = _selectedFolderId == folder.id;
                      
                      return Card(
                        elevation: isSelected ? 4 : 1,
                        color: isSelected ? Color(0xFF667eea).withOpacity(0.1) : null,
                        child: RadioListTile<String>(
                          title: Row(
                            children: [
                              Icon(
                                Icons.folder,
                                color: isSelected ? Color(0xFF667eea) : Colors.grey[600],
                                size: 20,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  folder.name,
                                  style: TextStyle(
                                    color: isSelected ? Color(0xFF667eea) : null,
                                    fontWeight: isSelected ? FontWeight.w600 : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            'Created ${_formatDate(folder.createdAt)}',
                            style: TextStyle(fontSize: 12),
                          ),
                          value: folder.id,
                          groupValue: _selectedFolderId,
                          activeColor: Color(0xFF667eea),
                          onChanged: (value) {
                            setState(() {
                              _selectedFolderId = value;
                              _selectedFolderName = folder.name;
                            });
                          },
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: () => Navigator.pop(context, _selectedFolderId),
          icon: Icon(Icons.check),
          label: Text('Move to $_selectedFolderName'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Color(0xFF667eea),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
