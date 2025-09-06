import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;

class DocumentService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId => _auth.currentUser!.uid;

  // Upload document
  Future<String> uploadDocument(File file) async {
    try {
      String fileName = path.basename(file.path);
      String fileExtension = path.extension(file.path);
      String uniqueFileName = '${DateTime.now().millisecondsSinceEpoch}_$fileName';
      
      // Upload to Firebase Storage
      Reference ref = _storage
          .ref()
          .child('documents')
          .child(_userId)
          .child(uniqueFileName);

      UploadTask uploadTask = ref.putFile(file);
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
      });

      // Update user document count
      await _updateUserStats();

      return downloadUrl;
    } catch (e) {
      throw e;
    }
  }

  // Get user documents
  Stream<QuerySnapshot> getUserDocuments() {
    return _firestore
        .collection('documents')
        .where('userId', isEqualTo: _userId)
        .orderBy('uploadedAt', descending: true)
        .snapshots();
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
    await _firestore.collection('documents').doc(docId).update({
      'tags': tags,
    });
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
}
