import 'package:flutter/material.dart';
import 'dart:io';
import '../screens/pdf_maker_screen.dart';
import '../services/image_processing_service.dart';

class ImageEnhancementScreen extends StatefulWidget {
  final DocumentPage page;
  final Function(DocumentPage)? onSave;

  ImageEnhancementScreen({required this.page, this.onSave});

  @override
  _ImageEnhancementScreenState createState() => _ImageEnhancementScreenState();
}

class _ImageEnhancementScreenState extends State<ImageEnhancementScreen> {
  final ImageProcessingService _imageService = ImageProcessingService();
  
  late DocumentPage _currentPage;
  bool _isProcessing = false;
  String _selectedFilter = 'original';

  final List<FilterOption> _filters = [
    FilterOption('original', 'Original', Icons.image),
    FilterOption('enhance', 'Enhanced', Icons.auto_fix_high),
    FilterOption('grayscale', 'Grayscale', Icons.filter_b_and_w),
    FilterOption('blackwhite', 'B&W', Icons.contrast),
  ];

  @override
  void initState() {
    super.initState();
    _currentPage = widget.page;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Enhance Image'),
        actions: [
          TextButton(
            onPressed: _isProcessing ? null : _saveAndClose,
            child: Text(
              'Save',
              style: TextStyle(
                color: _isProcessing ? Colors.grey : Color(0xFF667eea),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Image preview
          Expanded(
            flex: 3,
            child: Container(
              width: double.infinity,
              margin: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _isProcessing
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: Color(0xFF667eea)),
                            SizedBox(height: 16),
                            Text('Processing...'),
                          ],
                        ),
                      )
                    : Image.file(
                        _currentPage.imageFile,
                        fit: BoxFit.contain,
                      ),
              ),
            ),
          ),
          
          // Filters
          Container(
            height: 120,
            padding: EdgeInsets.symmetric(vertical: 16),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 16),
              itemCount: _filters.length,
              itemBuilder: (context, index) {
                final filter = _filters[index];
                final isSelected = _selectedFilter == filter.id;
                
                return GestureDetector(
                  onTap: () => _applyFilter(filter.id),
                  child: Container(
                    width: 80,
                    margin: EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? Color(0xFF667eea) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? Color(0xFF667eea) : Colors.grey[300]!,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          filter.icon,
                          color: isSelected ? Colors.white : Colors.grey[600],
                          size: 24,
                        ),
                        SizedBox(height: 8),
                        Text(
                          filter.name,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.grey[600],
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          
          // Action buttons
          Container(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _cropImage,
                    icon: Icon(Icons.crop),
                    label: Text('Crop'),
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _rotateImage,
                    icon: Icon(Icons.rotate_90_degrees_ccw),
                    label: Text('Rotate'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _applyFilter(String filterId) async {
    if (filterId == _selectedFilter || _isProcessing) return;
    
    setState(() {
      _isProcessing = true;
    });
    
    try {
      File processedFile;
      
      switch (filterId) {
        case 'enhance':
          processedFile = await _imageService.enhanceDocument(widget.page.imageFile);
          break;
        case 'grayscale':
          processedFile = await _imageService.convertToGrayscale(widget.page.imageFile);
          break;
        case 'blackwhite':
          processedFile = await _imageService.convertToBlackAndWhite(widget.page.imageFile);
          break;
        default:
          processedFile = widget.page.imageFile;
      }
      
      _currentPage = DocumentPage(
        id: _currentPage.id,
        name: _currentPage.name,
        imageFile: processedFile,
        width: _currentPage.width,
        height: _currentPage.height,
        size: await processedFile.length(),
        isProcessed: filterId != 'original',
      );
      
      setState(() {
        _selectedFilter = filterId;
        _isProcessing = false;
      });
      
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error applying filter: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _cropImage() {
    // Implement crop functionality
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Crop feature coming soon!')),
    );
  }

  void _rotateImage() async {
    setState(() {
      _isProcessing = true;
    });
    
    try {
      final rotatedFile = await _imageService.rotateImage(_currentPage.imageFile, 90);
      
      _currentPage = DocumentPage(
        id: _currentPage.id,
        name: _currentPage.name,
        imageFile: rotatedFile,
        width: _currentPage.height, // Swap dimensions
        height: _currentPage.width,
        size: await rotatedFile.length(),
        isProcessed: true,
      );
      
      setState(() {
        _isProcessing = false;
      });
      
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error rotating image: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _saveAndClose() {
    if (widget.onSave != null) {
      widget.onSave!(_currentPage);
    }
    Navigator.pop(context, _currentPage);
  }
}

class FilterOption {
  final String id;
  final String name;
  final IconData icon;

  FilterOption(this.id, this.name, this.icon);
}
