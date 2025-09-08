import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../widgets/download_progress_dialog.dart';

class BulkOperationsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Bulk delete documents
  Future<void> bulkDeleteDocuments(List<String> documentIds) async {
    WriteBatch batch = _firestore.batch();
    
    for (String docId in documentIds) {
      DocumentReference docRef = _firestore.collection('documents').doc(docId);
      batch.delete(docRef);
    }
    
    await batch.commit();
  }

  // Bulk move documents to folder
  Future<void> bulkMoveToFolder(List<String> documentIds, String? folderId) async {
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

  // Bulk download documents
  Future<void> bulkDownloadDocuments(
    BuildContext context, 
    List<QueryDocumentSnapshot> documents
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

  // Download single file helper
  Future<String> _downloadSingleFile(String downloadUrl, String fileName) async {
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
      String extension = fileName.contains('.') ? '.${fileName.split('.').last}' : '';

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
}
