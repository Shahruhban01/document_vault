import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_storage/firebase_storage.dart' as firebase_storage;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/material.dart';

class UploadTask {
  final String id;
  final String fileName;
  final File file;
  final int fileSize;
  TaskSnapshot? snapshot;
  bool isPaused;
  bool isCancelled;
  bool isCompleted;
  String? error;
  String? downloadUrl;

  UploadTask({
    required this.id,
    required this.fileName,
    required this.file,
    required this.fileSize,
    this.isPaused = false,
    this.isCancelled = false,
    this.isCompleted = false,
    this.error,
    this.downloadUrl,
  });
}

class DocumentService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId => _auth.currentUser!.uid;

  // Stream controller for upload progress
  final Map<String, UploadTask> _activeUploads = {};
  final List<Function(List<UploadTask>)> _uploadListeners = [];

  // Add listener for upload progress
  void addUploadListener(Function(List<UploadTask>) listener) {
    _uploadListeners.add(listener);
  }

  // Remove listener
  void removeUploadListener(Function(List<UploadTask>) listener) {
    _uploadListeners.remove(listener);
  }

  // Notify all listeners
  void _notifyListeners() {
    for (var listener in _uploadListeners) {
      listener(_activeUploads.values.toList());
    }
  }

  // Pick multiple files
  Future<List<File>?> pickMultipleFiles() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'txt', 'jpg', 'jpeg', 'png'],
      allowMultiple: true,
    );

    if (result != null) {
      return result.files.map((file) => File(file.path!)).toList();
    }
    return null;
  }

  // Upload document to Firebase Storage and save metadata to Firestore
  Future<void> uploadDocument(File file) async {
    String fileName = file.path.split('/').last;
    String storagePath = 'documents/$fileName';

    // Upload to Firebase Storage
    TaskSnapshot snapshot = await _storage.ref(storagePath).putFile(file);
    String downloadUrl = await snapshot.ref.getDownloadURL();

    // Save metadata to Firestore
    await _firestore.collection('documents').add({
      'fileName': fileName,
      'fileExtension': '.' + fileName.split('.').last,
      'fileSize': await file.length(),
      'downloadUrl': downloadUrl,
      'isFavorite': false,
      'uploadedAt': FieldValue.serverTimestamp(),
      'storageRef': storagePath,
    });
  }

  // Upload multiple documents with progress tracking
  Future<void> uploadMultipleDocuments(List<File> files) async {
    for (File file in files) {
      String taskId =
          DateTime.now().millisecondsSinceEpoch.toString() +
          files.indexOf(file).toString();
      String fileName = path.basename(file.path);
      int fileSize = await file.length();

      UploadTask uploadTask = UploadTask(
        id: taskId,
        fileName: fileName,
        file: file,
        fileSize: fileSize,
      );

      _activeUploads[taskId] = uploadTask;
      _notifyListeners();

      // Start upload asynchronously
      _uploadDocumentWithProgress(uploadTask);
    }
  }

  // Private method to upload single document with progress
  // Private method to upload single document with progress
  Future<void> _uploadDocumentWithProgress(UploadTask uploadTask) async {
    try {
      if (uploadTask.isCancelled) return;

      String fileName = uploadTask.fileName;
      String fileExtension = path.extension(fileName);
      String uniqueFileName =
          '${DateTime.now().millisecondsSinceEpoch}_$fileName';

      // Upload to Firebase Storage
      Reference ref = _storage
          .ref()
          .child('documents')
          .child(_userId)
          .child(uniqueFileName);

      firebase_storage.UploadTask firebaseUploadTask = ref.putFile(
        uploadTask.file,
      );

      // Listen to progress with proper error handling
      StreamSubscription? progressSubscription;
      progressSubscription = firebaseUploadTask.snapshotEvents.listen(
        (TaskSnapshot snapshot) {
          if (_activeUploads.containsKey(uploadTask.id) &&
              !uploadTask.isCancelled) {
            _activeUploads[uploadTask.id]!.snapshot = snapshot;
            _notifyListeners();
          }
        },
        onError: (error) {
          print('Upload progress error: $error');
          if (_activeUploads.containsKey(uploadTask.id)) {
            _activeUploads[uploadTask.id]!.error = error.toString();
            _notifyListeners();
          }
          progressSubscription?.cancel();
        },
        onDone: () {
          progressSubscription?.cancel();
        },
      );

      // Wait for upload completion
      TaskSnapshot snapshot;
      try {
        snapshot = await firebaseUploadTask;
      } catch (e) {
        progressSubscription?.cancel();
        throw e;
      }

      // Verify upload was successful
      if (snapshot.state != TaskState.success) {
        throw Exception('Upload failed with state: ${snapshot.state}');
      }

      String downloadUrl = await snapshot.ref.getDownloadURL();

      // Save document metadata to Firestore
      await _firestore.collection('documents').add({
        'userId': _userId,
        'fileName': fileName,
        'originalName': fileName,
        'fileExtension': fileExtension,
        'downloadUrl': downloadUrl,
        'storageRef': ref.fullPath,
        'uploadedAt': FieldValue.serverTimestamp(),
        'fileSize': uploadTask.fileSize,
        'tags': <String>[],
        'isFavorite': false,
      });

      // Mark as completed only after Firestore save
      if (_activeUploads.containsKey(uploadTask.id)) {
        _activeUploads[uploadTask.id]!.isCompleted = true;
        _activeUploads[uploadTask.id]!.downloadUrl = downloadUrl;
        _notifyListeners();

        // Remove from active uploads after delay
        Future.delayed(Duration(seconds: 3), () {
          _activeUploads.remove(uploadTask.id);
          _notifyListeners();
        });
      }

      await _updateUserStats();
    } catch (e) {
      print('Upload error: $e');
      if (_activeUploads.containsKey(uploadTask.id)) {
        _activeUploads[uploadTask.id]!.error = e.toString();
        _notifyListeners();
      }
    }
  }

  // Cancel upload
  // Cancel upload with proper error handling
  void cancelUpload(String taskId) {
    if (_activeUploads.containsKey(taskId)) {
      UploadTask task = _activeUploads[taskId]!;

      // Only cancel if not already completed
      if (!task.isCompleted && task.error == null) {
        try {
          task.isCancelled = true;
          // Note: We don't call Firebase cancel here as it causes errors
          // Instead, we just mark as cancelled and remove from tracking
        } catch (e) {
          print('Cancel error (ignored): $e');
        }
      }

      _activeUploads.remove(taskId);
      _notifyListeners();
    }
  }

  // Add this method to DocumentService
  Future<T> _retryOperation<T>(
    Future<T> Function() operation, {
    int maxRetries = 3,
  }) async {
    int attempts = 0;
    while (attempts < maxRetries) {
      try {
        return await operation();
      } catch (e) {
        attempts++;
        if (attempts >= maxRetries) {
          rethrow;
        }

        // Exponential backoff
        int delay = math.pow(2, attempts).toInt();
        await Future.delayed(Duration(seconds: delay));
        print('Retrying operation, attempt $attempts');
      }
    }
    throw Exception('Max retries exceeded');
  }

  // Get active uploads
  List<UploadTask> getActiveUploads() {
    return _activeUploads.values.toList();
  }

  // ... keep all your existing methods as they are ...

  // Get user documents
  Stream<QuerySnapshot> getUserDocuments() {
    return _firestore
        .collection('documents')
        .where('userId', isEqualTo: _userId)
        .orderBy('uploadedAt', descending: true)
        .snapshots();
  }

  Future<String> uploadDocumentToFolder(File file, {String? folderId}) async {
    try {
      String fileName = path.basename(file.path);
      String fileExtension = path.extension(file.path);
      String uniqueFileName =
          '${DateTime.now().millisecondsSinceEpoch}_$fileName';

      // Upload to Firebase Storage
      Reference ref = _storage
          .ref()
          .child('documents')
          .child(_userId)
          .child(uniqueFileName);

      firebase_storage.UploadTask uploadTask = ref.putFile(file);
      TaskSnapshot snapshot = await uploadTask;
      String downloadUrl = await snapshot.ref.getDownloadURL();

      // Save document metadata to Firestore
      await _firestore.collection('documents').add({
        'userId': _userId,
        'fileName': fileName,
        'originalName': fileName,
        'fileExtension': fileExtension,
        'downloadUrl': downloadUrl,
        'storageRef': ref.fullPath,
        'uploadedAt': FieldValue.serverTimestamp(),
        'fileSize': await file.length(),
        'tags': <String>[],
        'isFavorite': false,
        'folderId': folderId, // Add folder reference
      });

      await _updateUserStats();
      return downloadUrl;
    } catch (e) {
      throw e;
    }
  }

  // Get documents in specific folder
  Stream<QuerySnapshot> getDocumentsInFolder({String? folderId}) {
    Query query = _firestore
        .collection('documents')
        .where('userId', isEqualTo: _userId);

    if (folderId != null) {
      query = query.where('folderId', isEqualTo: folderId);
    } else {
      // Documents not in any folder
      query = query.where('folderId', isNull: true);
    }

    return query.orderBy('uploadedAt', descending: true).snapshots();
  }

  // Move document to folder
  Future<void> moveDocumentToFolder(String docId, String? folderId) async {
    await _firestore.collection('documents').doc(docId).update({
      'folderId': folderId,
    });
  }

  // Delete document
  Future<void> deleteDocument(String docId, String storageRef) async {
    try {
      // Delete from Storage
      await _storage.ref(storageRef).delete();

      // Delete from Firestore
      await _firestore.collection('documents').doc(docId).delete();

      await _updateUserStats();
    } catch (e) {
      throw e;
    }
  }

  // Update document tags
  Future<void> updateDocumentTags(String docId, List<String> tags) async {
    await _firestore.collection('documents').doc(docId).update({'tags': tags});
  }

  // Toggle favorite
  Future<void> toggleFavorite(String docId, bool isFavorite) async {
    await _firestore.collection('documents').doc(docId).update({
      'isFavorite': !isFavorite,
    });
  }

  // Search documents
  Stream<QuerySnapshot> searchDocuments(String query) {
    return _firestore
        .collection('documents')
        .where('userId', isEqualTo: _userId)
        .where('fileName', isGreaterThanOrEqualTo: query)
        .where('fileName', isLessThan: query + '\uf8ff')
        .snapshots();
  }

  // Pick file
  Future<File?> pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'txt', 'jpg', 'jpeg', 'png'],
    );

    if (result != null) {
      return File(result.files.single.path!);
    }
    return null;
  }

  // Update user statistics
  Future<void> _updateUserStats() async {
    QuerySnapshot docs = await _firestore
        .collection('documents')
        .where('userId', isEqualTo: _userId)
        .get();

    int totalSize = 0;
    for (var doc in docs.docs) {
      totalSize += (doc.data() as Map<String, dynamic>)['fileSize'] as int;
    }

    await _firestore.collection('users').doc(_userId).update({
      'documentsCount': docs.size,
      'storageUsed': totalSize,
    });
  }

  // Check and request storage permissions
  Future<bool> _requestStoragePermission() async {
    if (!Platform.isAndroid) return true;

    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;

    // For Android 13+ (API 33+), we need different permissions
    if (androidInfo.version.sdkInt >= 33) {
      var status = await Permission.photos.request();
      if (status.isDenied) {
        status = await Permission.manageExternalStorage.request();
      }
      return status.isGranted;
    }
    // For Android 11-12 (API 30-32)
    else if (androidInfo.version.sdkInt >= 30) {
      var status = await Permission.manageExternalStorage.request();
      if (status.isDenied) {
        status = await Permission.storage.request();
      }
      return status.isGranted;
    }
    // For Android 10 and below
    else {
      var status = await Permission.storage.request();
      return status.isGranted;
    }
  }

  // Show permission explanation dialog
  Future<bool> _showPermissionDialog(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              title: Row(
                children: [
                  Icon(Icons.security, color: Color(0xFF667eea)),
                  SizedBox(width: 8),
                  Text('Storage Permission Required'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'This app needs storage permission to:',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  SizedBox(height: 12),
                  _buildPermissionItem(
                    Icons.download,
                    'Download documents to your device',
                  ),
                  _buildPermissionItem(
                    Icons.folder,
                    'Save files to Downloads folder',
                  ),
                  _buildPermissionItem(
                    Icons.share,
                    'Share documents with other apps',
                  ),
                  SizedBox(height: 16),
                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info, color: Colors.blue, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Your privacy is important. We only access files you choose to download.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.blue[800],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    'Deny',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF667eea),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text('Grant Permission'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  Widget _buildPermissionItem(IconData icon, String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.green),
          SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 14))),
        ],
      ),
    );
  }

  // Download document to local storage
  // Download document with permission check
  Future<String> downloadDocument(
    BuildContext context,
    String downloadUrl,
    String fileName,
  ) async {
    try {
      // Check if permission is already granted
      bool hasPermission = await _checkStoragePermission();

      if (!hasPermission) {
        // Show explanation dialog first
        bool userAgreed = await _showPermissionDialog(context);
        if (!userAgreed) {
          throw Exception('Storage permission is required to download files');
        }

        // Request permission
        hasPermission = await _requestStoragePermission();

        if (!hasPermission) {
          // Show settings dialog if permission is permanently denied
          await _showSettingsDialog(context);
          throw Exception(
            'Storage permission denied. Please enable it in Settings.',
          );
        }
      }

      // Get download directory
      Directory? directory;
      if (Platform.isAndroid) {
        try {
          directory = Directory('/storage/emulated/0/Download');
          if (!directory.existsSync()) {
            directory = await getExternalStorageDirectory();
          }
        } catch (e) {
          directory = await getExternalStorageDirectory();
        }
      } else {
        directory = await getApplicationDocumentsDirectory();
      }

      if (directory == null || !directory.existsSync()) {
        directory!.createSync(recursive: true);
      }

      // Create unique filename if file exists
      String filePath = '${directory.path}/$fileName';
      int counter = 1;
      String baseName = path.basenameWithoutExtension(fileName);
      String extension = path.extension(fileName);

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

  // Check current storage permission status
  Future<bool> _checkStoragePermission() async {
    if (!Platform.isAndroid) return true;

    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;

    if (androidInfo.version.sdkInt >= 33) {
      return await Permission.photos.isGranted ||
          await Permission.manageExternalStorage.isGranted;
    } else if (androidInfo.version.sdkInt >= 30) {
      return await Permission.manageExternalStorage.isGranted ||
          await Permission.storage.isGranted;
    } else {
      return await Permission.storage.isGranted;
    }
  }

  // Show settings dialog when permission is permanently denied
  Future<void> _showSettingsDialog(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: Row(
            children: [
              Icon(Icons.settings, color: Colors.orange),
              SizedBox(width: 8),
              Text('Permission Required'),
            ],
          ),
          content: Text(
            'Storage permission was denied. Please enable it manually in Settings to download files.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                openAppSettings();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF667eea),
                foregroundColor: Colors.white,
              ),
              child: Text('Open Settings'),
            ),
          ],
        );
      },
    );
  }

  // Share document (no permission needed for temporary files)
  Future<void> shareDocument(String downloadUrl, String fileName) async {
    try {
      // Download to temporary directory (no permission needed)
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/$fileName');

      final response = await http.get(Uri.parse(downloadUrl));
      if (response.statusCode == 200) {
        await tempFile.writeAsBytes(response.bodyBytes);

        // Share the file
        await Share.shareXFiles(
          [XFile(tempFile.path)],
          text: 'Sharing document: $fileName',
          subject: fileName,
        );
      } else {
        throw Exception('Failed to prepare file for sharing');
      }
    } catch (e) {
      throw Exception('Share failed: $e');
    }
  }

  // Rename document
  Future<void> renameDocument(String docId, String newName) async {
    try {
      await _firestore.collection('documents').doc(docId).update({
        'fileName': newName,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Rename failed: $e');
    }
  }

  // Get document by ID
  Future<DocumentSnapshot> getDocument(String docId) async {
    return await _firestore.collection('documents').doc(docId).get();
  }
}
