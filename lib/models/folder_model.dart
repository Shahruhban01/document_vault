import 'package:cloud_firestore/cloud_firestore.dart';

class Folder {
  final String id;
  String name;
  String? parentId; // null for root folders
  String userId;
  DateTime createdAt;
  DateTime updatedAt;

  Folder({
    required this.id,
    required this.name,
    this.parentId,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Folder.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Folder(
      id: doc.id,
      name: data['name'] ?? '',
      parentId: data['parentId'],
      userId: data['userId'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'parentId': parentId,
      'userId': userId,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  Folder copyWith({
    String? name,
    String? parentId,
    DateTime? updatedAt,
  }) {
    return Folder(
      id: id,
      name: name ?? this.name,
      parentId: parentId ?? this.parentId,
      userId: userId,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
