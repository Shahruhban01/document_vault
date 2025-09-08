import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/note_model.dart';

class NotesService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId => _auth.currentUser!.uid;

  // Get all notes stream
  Stream<List<Note>> getNotes() {
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .where('isArchived', isEqualTo: false)
        .orderBy('isPinned', descending: true)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => Note.fromFirestore(doc)).toList();
    });
  }

  // Get archived notes
  Stream<List<Note>> getArchivedNotes() {
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .where('isArchived', isEqualTo: true)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => Note.fromFirestore(doc)).toList();
    });
  }

  // Search notes
  Stream<List<Note>> searchNotes(String query) {
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .where('isArchived', isEqualTo: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => Note.fromFirestore(doc))
          .where((note) =>
              note.title.toLowerCase().contains(query.toLowerCase()) ||
              note.content.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  // Add new note
  Future<String> addNote(Note note) async {
    DocumentReference docRef = _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .doc();

    Note newNote = Note(
      id: docRef.id,
      title: note.title,
      content: note.content,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      tags: note.tags,
      color: note.color,
      isPinned: note.isPinned,
      isArchived: note.isArchived,
    );

    await docRef.set(newNote.toMap());
    await _updateNotesStats();
    return docRef.id;
  }

  // Update note
  Future<void> updateNote(Note note) async {
    Note updatedNote = note.copyWith(updatedAt: DateTime.now());
    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .doc(note.id)
        .update(updatedNote.toMap());
  }

  // Delete note
  Future<void> deleteNote(String noteId) async {
    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .doc(noteId)
        .delete();
    await _updateNotesStats();
  }

  // Toggle pin
  Future<void> togglePin(String noteId, bool isPinned) async {
    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .doc(noteId)
        .update({
      'isPinned': !isPinned,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // Toggle archive
  Future<void> toggleArchive(String noteId, bool isArchived) async {
    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .doc(noteId)
        .update({
      'isArchived': !isArchived,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // Update note color
  Future<void> updateNoteColor(String noteId, String color) async {
    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .doc(noteId)
        .update({
      'color': color,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // Get note by ID
  Future<Note?> getNoteById(String noteId) async {
    DocumentSnapshot doc = await _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .doc(noteId)
        .get();

    if (doc.exists) {
      return Note.fromFirestore(doc);
    }
    return null;
  }

  // Update user stats
  Future<void> _updateNotesStats() async {
    QuerySnapshot snapshot = await _firestore
        .collection('users')
        .doc(_userId)
        .collection('notes')
        .where('isArchived', isEqualTo: false)
        .get();

    await _firestore.collection('users').doc(_userId).update({
      'notesCount': snapshot.size,
    });
  }
}
