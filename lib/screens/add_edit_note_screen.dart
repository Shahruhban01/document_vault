import 'package:flutter/material.dart';
import '../models/note_model.dart';
import '../services/notes_service.dart';

class AddEditNoteScreen extends StatefulWidget {
  final Note? note;

  AddEditNoteScreen({this.note});

  @override
  _AddEditNoteScreenState createState() => _AddEditNoteScreenState();
}

class _AddEditNoteScreenState extends State<AddEditNoteScreen> {
  final NotesService _notesService = NotesService();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  
  String _selectedColor = 'default';
  List<String> _tags = [];
  bool _isPinned = false;
  bool _hasChanges = false;

  final List<String> _colors = [
    'default',
    'red',
    'orange',
    'yellow',
    'green',
    'blue',
    'purple',
    'pink',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.note != null) {
      _titleController.text = widget.note!.title;
      _contentController.text = widget.note!.content;
      _selectedColor = widget.note!.color;
      _tags = List.from(widget.note!.tags);
      _isPinned = widget.note!.isPinned;
    }

    _titleController.addListener(_onTextChanged);
    _contentController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    setState(() {
      _hasChanges = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _getNoteColor(_selectedColor),
      appBar: _buildAppBar(),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _titleController,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3748),
              ),
              decoration: InputDecoration(
                hintText: 'Title',
                border: InputBorder.none,
                hintStyle: TextStyle(color: Colors.grey[500]),
              ),
              maxLines: null,
            ),
            Divider(color: Colors.grey[300]),
            Expanded(
              child: TextField(
                controller: _contentController,
                style: TextStyle(
                  fontSize: 16,
                  color: Color(0xFF2D3748),
                ),
                decoration: InputDecoration(
                  hintText: 'Note',
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Colors.grey[500]),
                ),
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
              ),
            ),
            if (_tags.isNotEmpty) _buildTagsDisplay(),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _getNoteColor(_selectedColor),
      elevation: 0,
      leading: IconButton(
        icon: Icon(Icons.arrow_back, color: Color(0xFF2D3748)),
        onPressed: _handleBack,
      ),
      actions: [
        IconButton(
          icon: Icon(
            _isPinned ? Icons.push_pin : Icons.push_pin_outlined,
            color: _isPinned ? Color(0xFF667eea) : Colors.grey[600],
          ),
          onPressed: () {
            setState(() {
              _isPinned = !_isPinned;
              _hasChanges = true;
            });
          },
        ),
        PopupMenuButton<String>(
          onSelected: _handleMenuAction,
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'color',
              child: Row(
                children: [
                  Icon(Icons.palette, size: 18),
                  SizedBox(width: 8),
                  Text('Change Color'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'tags',
              child: Row(
                children: [
                  Icon(Icons.label, size: 18),
                  SizedBox(width: 8),
                  Text('Add Tags'),
                ],
              ),
            ),
            if (widget.note != null)
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, size: 18, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Delete', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: EdgeInsets.all(16),
      color: _getNoteColor(_selectedColor),
      child: Row(
        children: [
          Text(
            widget.note != null
                ? 'Modified ${_formatDate(widget.note!.updatedAt)}'
                : 'New note',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
            ),
          ),
          Spacer(),
          if (_hasChanges || widget.note == null)
            ElevatedButton.icon(
              onPressed: _saveNote,
              icon: Icon(Icons.save, size: 18),
              label: Text('Save'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF667eea),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTagsDisplay() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: _tags.map((tag) {
          return Chip(
            label: Text(tag, style: TextStyle(fontSize: 12)),
            onDeleted: () {
              setState(() {
                _tags.remove(tag);
                _hasChanges = true;
              });
            },
            backgroundColor: Colors.grey[200],
          );
        }).toList(),
      ),
    );
  }

  Color _getNoteColor(String colorName) {
    switch (colorName) {
      case 'red':
        return Colors.red[50]!;
      case 'orange':
        return Colors.orange[50]!;
      case 'yellow':
        return Colors.yellow[50]!;
      case 'green':
        return Colors.green[50]!;
      case 'blue':
        return Colors.blue[50]!;
      case 'purple':
        return Colors.purple[50]!;
      case 'pink':
        return Colors.pink[50]!;
      default:
        return Colors.white;
    }
  }

  void _handleMenuAction(String action) {
    switch (action) {
      case 'color':
        _showColorPicker();
        break;
      case 'tags':
        _showAddTagDialog();
        break;
      case 'delete':
        _showDeleteDialog();
        break;
    }
  }

  void _showColorPicker() {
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
            Text(
              'Choose Color',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: _colors.length,
              itemBuilder: (context, index) {
                String color = _colors[index];
                bool isSelected = color == _selectedColor;
                
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedColor = color;
                      _hasChanges = true;
                    });
                    Navigator.pop(context);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: _getNoteColor(color),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? Color(0xFF667eea) : Colors.grey[300]!,
                        width: isSelected ? 3 : 1,
                      ),
                    ),
                    child: isSelected
                        ? Icon(Icons.check, color: Color(0xFF667eea))
                        : null,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAddTagDialog() {
    String newTag = '';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add Tag'),
        content: TextField(
          autofocus: true,
          decoration: InputDecoration(hintText: 'Tag name'),
          onChanged: (value) => newTag = value,
          onSubmitted: (value) {
            if (value.isNotEmpty && !_tags.contains(value)) {
              setState(() {
                _tags.add(value);
                _hasChanges = true;
              });
              Navigator.pop(context);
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
              if (newTag.isNotEmpty && !_tags.contains(newTag)) {
                setState(() {
                  _tags.add(newTag);
                  _hasChanges = true;
                });
                Navigator.pop(context);
              }
            },
            child: Text('Add'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Note'),
        content: Text('Are you sure you want to delete this note?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await _notesService.deleteNote(widget.note!.id);
              Navigator.pop(context);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Note deleted')),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveNote() async {
    if (_titleController.text.isEmpty && _contentController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cannot save empty note')),
      );
      return;
    }

    try {
      if (widget.note != null) {
        // Update existing note
        Note updatedNote = widget.note!.copyWith(
          title: _titleController.text,
          content: _contentController.text,
          color: _selectedColor,
          tags: _tags,
          isPinned: _isPinned,
        );
        await _notesService.updateNote(updatedNote);
      } else {
        // Create new note
        Note newNote = Note(
          id: '',
          title: _titleController.text,
          content: _contentController.text,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          color: _selectedColor,
          tags: _tags,
          isPinned: _isPinned,
        );
        await _notesService.addNote(newNote);
      }

      setState(() {
        _hasChanges = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.note != null ? 'Note updated' : 'Note created'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving note: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _handleBack() {
    if (_hasChanges) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Unsaved Changes'),
          content: Text('You have unsaved changes. Do you want to save before leaving?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: Text('Discard'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _saveNote();
              },
              child: Text('Save'),
            ),
          ],
        ),
      );
    } else {
      Navigator.pop(context);
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }
}
