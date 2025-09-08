import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/folder_model.dart';

class FolderService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId => _auth.currentUser!.uid;

  // Get folders in a specific parent (null for root)
  Stream<List<Folder>> getFolders({String? parentId}) {
    Query query = _firestore
        .collection('folders')
        .where('userId', isEqualTo: _userId);

    if (parentId == null) {
      query = query.where('parentId', isNull: true);
    } else {
      query = query.where('parentId', isEqualTo: parentId);
    }

    return query.orderBy('name').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => Folder.fromFirestore(doc)).toList();
    });
  }

  // Add this method to your FolderService class
  Stream<List<Folder>> getAllFolders() {
    return _firestore
        .collection('folders')
        .where('userId', isEqualTo: _userId)
        .orderBy('name')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) => Folder.fromFirestore(doc)).toList();
        });
  }

  // Create new folder
  Future<String> createFolder(String name, {String? parentId}) async {
    DocumentReference docRef = _firestore.collection('folders').doc();

    Folder folder = Folder(
      id: docRef.id,
      name: name,
      parentId: parentId,
      userId: _userId,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await docRef.set(folder.toMap());
    return docRef.id;
  }

  // Update folder name
  Future<void> renameFolder(String folderId, String newName) async {
    await _firestore.collection('folders').doc(folderId).update({
      'name': newName,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // Move folder to different parent
  Future<void> moveFolder(String folderId, String? newParentId) async {
    await _firestore.collection('folders').doc(folderId).update({
      'parentId': newParentId,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // Delete folder (and all contents recursively)
  Future<void> deleteFolder(String folderId) async {
    // Get all subfolders
    QuerySnapshot subfolders = await _firestore
        .collection('folders')
        .where('parentId', isEqualTo: folderId)
        .get();

    // Delete subfolders recursively
    for (var subfolder in subfolders.docs) {
      await deleteFolder(subfolder.id);
    }

    // Delete documents in this folder
    QuerySnapshot documents = await _firestore
        .collection('documents')
        .where('userId', isEqualTo: _userId)
        .where('folderId', isEqualTo: folderId)
        .get();

    for (var doc in documents.docs) {
      await doc.reference.delete();
      // TODO: Also delete files from Firebase Storage
    }

    // Delete the folder itself
    await _firestore.collection('folders').doc(folderId).delete();
  }

  // Get folder path (breadcrumb)
  Future<List<Folder>> getFolderPath(String folderId) async {
    List<Folder> path = [];
    String? currentId = folderId;

    while (currentId != null) {
      DocumentSnapshot doc = await _firestore
          .collection('folders')
          .doc(currentId)
          .get();

      if (doc.exists) {
        Folder folder = Folder.fromFirestore(doc);
        path.insert(0, folder);
        currentId = folder.parentId;
      } else {
        break;
      }
    }

    return path;
  }

  // Get folder by ID
  Future<Folder?> getFolderById(String folderId) async {
    DocumentSnapshot doc = await _firestore
        .collection('folders')
        .doc(folderId)
        .get();

    if (doc.exists) {
      return Folder.fromFirestore(doc);
    }
    return null;
  }

  // Search folders by name
  Stream<List<Folder>> searchFolders(String query) {
    return _firestore
        .collection('folders')
        .where('userId', isEqualTo: _userId)
        .where('name', isGreaterThanOrEqualTo: query)
        .where('name', isLessThan: query + '\uf8ff')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) => Folder.fromFirestore(doc)).toList();
        });
  }
}
