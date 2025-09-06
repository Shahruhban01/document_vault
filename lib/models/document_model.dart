import 'package:cloud_firestore/cloud_firestore.dart';

class DocumentModel {
  final String id;
  final String userId;
  final String fileName;
  final String originalName;
  final String fileExtension;
  final String downloadUrl;
  final String storageRef;
  final DateTime uploadedAt;
  final int fileSize;
  final List<String> tags;
  final bool isFavorite;

  DocumentModel({
    required this.id,
    required this.userId,
    required this.fileName,
    required this.originalName,
    required this.fileExtension,
    required this.downloadUrl,
    required this.storageRef,
    required this.uploadedAt,
    required this.fileSize,
    required this.tags,
    required this.isFavorite,
  });

  factory DocumentModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    
    return DocumentModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      fileName: data['fileName'] ?? '',
      originalName: data['originalName'] ?? '',
      fileExtension: data['fileExtension'] ?? '',
      downloadUrl: data['downloadUrl'] ?? '',
      storageRef: data['storageRef'] ?? '',
      uploadedAt: (data['uploadedAt'] as Timestamp).toDate(),
      fileSize: data['fileSize'] ?? 0,
      tags: List<String>.from(data['tags'] ?? []),
      isFavorite: data['isFavorite'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'fileName': fileName,
      'originalName': originalName,
      'fileExtension': fileExtension,
      'downloadUrl': downloadUrl,
      'storageRef': storageRef,
      'uploadedAt': Timestamp.fromDate(uploadedAt),
      'fileSize': fileSize,
      'tags': tags,
      'isFavorite': isFavorite,
    };
  }
}
