import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/document_service.dart';
import 'document_viewer_screen.dart';
import 'dart:async';

class SearchScreen extends StatefulWidget {
  @override
  _SearchScreenState createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> with TickerProviderStateMixin {
  final DocumentService _documentService = DocumentService();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  
  String _searchQuery = '';
  List<String> _recentSearches = [];
  List<String> _searchSuggestions = [];
  String _selectedFilter = 'All';
  bool _isSearching = false;
  Timer? _debounceTimer;
  
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final List<String> _filterOptions = ['All', 'PDF', 'DOC', 'TXT', 'Images'];
  final List<String> _sortOptions = ['Name', 'Date', 'Size', 'Type'];
  String _selectedSort = 'Date';

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _loadRecentSearches();
    _searchFocusNode.addListener(_onFocusChange);
  }

  void _setupAnimations() {
    _fadeController = AnimationController(
      duration: Duration(milliseconds: 600),
      vsync: this,
    );
    
    _slideController = AnimationController(
      duration: Duration(milliseconds: 400),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeIn),
    );

    _slideAnimation = Tween<Offset>(
      begin: Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController, 
      curve: Curves.easeOutBack,
    ));

    _fadeController.forward();
    _slideController.forward();
  }

  void _onFocusChange() {
    if (_searchFocusNode.hasFocus) {
      _generateSearchSuggestions();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              _buildSearchHeader(),
              if (_searchQuery.isNotEmpty) _buildFiltersRow(),
              Expanded(
                child: SlideTransition(
                  position: _slideAnimation,
                  child: _buildSearchContent(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchHeader() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.arrow_back, color: Color(0xFF2D3748)),
                onPressed: () => Navigator.pop(context),
              ),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(
                      color: _searchFocusNode.hasFocus 
                          ? Color(0xFF667eea) 
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    decoration: InputDecoration(
                      hintText: 'Search documents, files, content...',
                      prefixIcon: Icon(
                        _isSearching ? Icons.hourglass_empty : Icons.search,
                        color: Color(0xFF667eea),
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear, color: Colors.grey[600]),
                              onPressed: _clearSearch,
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      hintStyle: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 16,
                      ),
                    ),
                    style: TextStyle(
                      color: Color(0xFF2D3748),
                      fontSize: 16,
                    ),
                    onChanged: _onSearchChanged,
                    onSubmitted: _onSearchSubmitted,
                  ),
                ),
              ),
              if (_searchQuery.isNotEmpty) ...[
                SizedBox(width: 8),
                IconButton(
                  icon: Icon(Icons.tune, color: Color(0xFF667eea)),
                  onPressed: _showAdvancedFilters,
                ),
              ],
            ],
          ),
          if (_searchSuggestions.isNotEmpty && _searchFocusNode.hasFocus)
            _buildSearchSuggestions(),
        ],
      ),
    );
  }

  Widget _buildSearchSuggestions() {
    return Container(
      margin: EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: _searchSuggestions.take(5).map((suggestion) {
          return ListTile(
            dense: true,
            leading: Icon(Icons.search, size: 18, color: Colors.grey[400]),
            title: Text(
              suggestion,
              style: TextStyle(fontSize: 14),
            ),
            onTap: () => _selectSuggestion(suggestion),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildFiltersRow() {
    return Container(
      height: 50,
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _filterOptions.length,
              itemBuilder: (context, index) {
                String filter = _filterOptions[index];
                bool isSelected = filter == _selectedFilter;
                
                return Container(
                  margin: EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(filter),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        _selectedFilter = selected ? filter : 'All';
                      });
                    },
                    selectedColor: Color(0xFF667eea).withOpacity(0.2),
                    checkmarkColor: Color(0xFF667eea),
                    labelStyle: TextStyle(
                      color: isSelected ? Color(0xFF667eea) : Colors.grey[700],
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                );
              },
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.sort, color: Color(0xFF667eea)),
            onSelected: (value) {
              setState(() {
                _selectedSort = value;
              });
            },
            itemBuilder: (context) => _sortOptions.map((sort) {
              return PopupMenuItem(
                value: sort,
                child: Row(
                  children: [
                    Icon(
                      _getSortIcon(sort),
                      size: 18,
                      color: sort == _selectedSort ? Color(0xFF667eea) : Colors.grey,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Sort by $sort',
                      style: TextStyle(
                        color: sort == _selectedSort ? Color(0xFF667eea) : null,
                        fontWeight: sort == _selectedSort ? FontWeight.w600 : null,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchContent() {
    if (_searchQuery.isEmpty) {
      return _buildInitialState();
    } else {
      return _buildSearchResults();
    }
  }

  Widget _buildInitialState() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_recentSearches.isNotEmpty) _buildRecentSearches(),
          SizedBox(height: 24),
          _buildQuickFilters(),
          SizedBox(height: 24),
          _buildSearchTips(),
        ],
      ),
    );
  }

  Widget _buildRecentSearches() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Searches',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3748),
              ),
            ),
            TextButton(
              onPressed: _clearRecentSearches,
              child: Text(
                'Clear All',
                style: TextStyle(
                  color: Color(0xFF667eea),
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _recentSearches.take(10).map((search) {
            return InputChip(
              label: Text(search),
              avatar: Icon(Icons.history, size: 16),
              onPressed: () => _selectRecentSearch(search),
              onDeleted: () => _removeRecentSearch(search),
              backgroundColor: Colors.white,
              elevation: 2,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildQuickFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Filters',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF2D3748),
          ),
        ),
        SizedBox(height: 16),
        GridView.count(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          childAspectRatio: 3,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          children: [
            _buildQuickFilterCard('PDF Files', Icons.picture_as_pdf, Colors.red, () {
              _applyQuickFilter('PDF');
            }),
            _buildQuickFilterCard('Word Docs', Icons.description, Colors.blue, () {
              _applyQuickFilter('DOC');
            }),
            _buildQuickFilterCard('Images', Icons.image, Colors.green, () {
              _applyQuickFilter('Images');
            }),
            _buildQuickFilterCard('Recent', Icons.access_time, Colors.orange, () {
              _applyQuickFilter('Recent');
            }),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickFilterCard(String title, IconData icon, Color color, VoidCallback onTap) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchTips() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lightbulb_outline, color: Color(0xFF667eea)),
                SizedBox(width: 8),
                Text(
                  'Search Tips',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            _buildTipItem('Use quotes for exact phrases: "project report"'),
            _buildTipItem('Search by file type: filetype:pdf'),
            _buildTipItem('Use wildcards: document*'),
            _buildTipItem('Combine terms: invoice AND 2024'),
          ],
        ),
      ),
    );
  }

  Widget _buildTipItem(String tip) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: EdgeInsets.only(top: 6),
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              color: Color(0xFF667eea),
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              tip,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    return StreamBuilder<QuerySnapshot>(
      stream: _getFilteredStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingState();
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _buildNoResults();
        }

        var filteredDocs = _applyClientSideFilters(snapshot.data!.docs);

        return Column(
          children: [
            _buildResultsHeader(filteredDocs.length),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.symmetric(horizontal: 16),
                itemCount: filteredDocs.length,
                itemBuilder: (context, index) {
                  return _buildSearchResultCard(filteredDocs[index]);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildResultsHeader(int count) {
    return Container(
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          Text(
            '$count result${count != 1 ? 's' : ''} found',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
          ),
          Spacer(),
          Text(
            'for "$_searchQuery"',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFF667eea)),
          SizedBox(height: 16),
          Text(
            'Searching documents...',
            style: TextStyle(color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 80,
            color: Colors.grey[400],
          ),
          SizedBox(height: 16),
          Text(
            'No documents found',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Try different keywords or adjust your filters',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _clearSearch,
            icon: Icon(Icons.clear_all),
            label: Text('Clear Search'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF667eea),
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResultCard(QueryDocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    String fileName = data['fileName'] ?? 'Unknown';
    String fileExtension = data['fileExtension'] ?? '';
    int fileSize = data['fileSize'] ?? 0;
    bool isFavorite = data['isFavorite'] ?? false;

    // Highlight search terms
    String highlightedName = _highlightSearchTerms(fileName, _searchQuery);

    return Card(
      elevation: 2,
      margin: EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () => _openDocument(doc),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _getFileColor(fileExtension),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _getFileIcon(fileExtension),
                  color: Colors.white,
                  size: 24,
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2D3748),
                        ),
                        children: _buildHighlightedText(fileName, _searchQuery),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _getFileColor(fileExtension).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            fileExtension.toUpperCase().replaceFirst('.', ''),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _getFileColor(fileExtension),
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        Text(
                          _formatFileSize(fileSize),
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                        if (isFavorite) ...[
                          SizedBox(width: 8),
                          Icon(
                            Icons.favorite,
                            size: 16,
                            color: Colors.red,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Colors.grey[400],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper Methods
  void _onSearchChanged(String value) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    
    _debounceTimer = Timer(Duration(milliseconds: 300), () {
      setState(() {
        _searchQuery = value.trim();
        _isSearching = value.isNotEmpty;
      });
      
      if (value.isNotEmpty) {
        _generateSearchSuggestions();
      }
    });
  }

  void _onSearchSubmitted(String value) {
    if (value.trim().isNotEmpty) {
      _addToRecentSearches(value.trim());
      setState(() {
        _searchQuery = value.trim();
        _searchFocusNode.unfocus();
      });
    }
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _isSearching = false;
      _selectedFilter = 'All';
    });
    _searchFocusNode.unfocus();
  }

  void _selectSuggestion(String suggestion) {
    _searchController.text = suggestion;
    _onSearchSubmitted(suggestion);
  }

  void _selectRecentSearch(String search) {
    _searchController.text = search;
    _onSearchSubmitted(search);
  }

  void _applyQuickFilter(String filter) {
    setState(() {
      if (filter == 'Recent') {
        _selectedSort = 'Date';
      } else {
        _selectedFilter = filter;
      }
    });
    
    // Auto-focus search if not searching yet
    if (_searchQuery.isEmpty) {
      _searchFocusNode.requestFocus();
    }
  }

  void _generateSearchSuggestions() {
    // In a real app, this would fetch from a suggestions API or database
    List<String> commonTerms = [
      'invoice', 'report', 'contract', 'presentation', 'spreadsheet',
      'image', 'document', 'pdf', 'project', 'meeting notes'
    ];
    
    String query = _searchController.text.toLowerCase();
    _searchSuggestions = commonTerms
        .where((term) => term.contains(query) && term != query)
        .toList();
  }

Stream<QuerySnapshot> _getFilteredStream() {
  // Return the stream directly from DocumentService
  if (_searchQuery.isNotEmpty) {
    return _documentService.searchDocuments(_searchQuery);
  } else {
    // Return all user documents if no search query
    return _documentService.getUserDocuments();
  }
}


  List<QueryDocumentSnapshot> _applyClientSideFilters(List<QueryDocumentSnapshot> docs) {
    var filtered = docs;
    
    // Apply file type filter
    if (_selectedFilter != 'All') {
      filtered = filtered.where((doc) {
        var data = doc.data() as Map<String, dynamic>;
        String extension = data['fileExtension'] ?? '';
        
        switch (_selectedFilter) {
          case 'PDF':
            return extension.toLowerCase() == '.pdf';
          case 'DOC':
            return ['.doc', '.docx'].contains(extension.toLowerCase());
          case 'TXT':
            return extension.toLowerCase() == '.txt';
          case 'Images':
            return ['.jpg', '.jpeg', '.png', '.gif'].contains(extension.toLowerCase());
          default:
            return true;
        }
      }).toList();
    }
    
    // Apply sorting
    filtered.sort((a, b) {
      var dataA = a.data() as Map<String, dynamic>;
      var dataB = b.data() as Map<String, dynamic>;
      
      switch (_selectedSort) {
        case 'Name':
          return (dataA['fileName'] ?? '').compareTo(dataB['fileName'] ?? '');
        case 'Size':
          return (dataB['fileSize'] ?? 0).compareTo(dataA['fileSize'] ?? 0);
        case 'Type':
          return (dataA['fileExtension'] ?? '').compareTo(dataB['fileExtension'] ?? '');
        case 'Date':
        default:
          var timestampA = dataA['uploadedAt'] as Timestamp?;
          var timestampB = dataB['uploadedAt'] as Timestamp?;
          if (timestampA == null || timestampB == null) return 0;
          return timestampB.compareTo(timestampA);
      }
    });
    
    return filtered;
  }

  List<TextSpan> _buildHighlightedText(String text, String searchQuery) {
    if (searchQuery.isEmpty) {
      return [TextSpan(text: text)];
    }
    
    List<TextSpan> spans = [];
    String lowerText = text.toLowerCase();
    String lowerQuery = searchQuery.toLowerCase();
    
    int start = 0;
    int index = lowerText.indexOf(lowerQuery);
    
    while (index != -1) {
      // Add text before the match
      if (index > start) {
        spans.add(TextSpan(text: text.substring(start, index)));
      }
      
      // Add highlighted match
      spans.add(TextSpan(
        text: text.substring(index, index + searchQuery.length),
        style: TextStyle(
          backgroundColor: Color(0xFF667eea).withOpacity(0.3),
          fontWeight: FontWeight.bold,
        ),
      ));
      
      start = index + searchQuery.length;
      index = lowerText.indexOf(lowerQuery, start);
    }
    
    // Add remaining text
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }
    
    return spans;
  }

  String _highlightSearchTerms(String text, String searchQuery) {
    if (searchQuery.isEmpty) return text;
    return text.replaceAllMapped(
      RegExp(searchQuery, caseSensitive: false),
      (match) => '**${match.group(0)}**',
    );
  }

  void _showAdvancedFilters() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Advanced Filters',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 20),
            Text('File Types'),
            // Add more filter options here
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Apply Filters'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF667eea),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDocument(QueryDocumentSnapshot doc) {
    _addToRecentSearches(_searchQuery);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DocumentViewerScreen(document: doc),
      ),
    );
  }

  // Recent searches management
  Future<void> _loadRecentSearches() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      _recentSearches = prefs.getStringList('recent_searches') ?? [];
    });
  }

  Future<void> _addToRecentSearches(String query) async {
    if (query.isEmpty || _recentSearches.contains(query)) return;
    
    setState(() {
      _recentSearches.remove(query);
      _recentSearches.insert(0, query);
      if (_recentSearches.length > 20) {
        _recentSearches = _recentSearches.take(20).toList();
      }
    });
    
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setStringList('recent_searches', _recentSearches);
  }

  Future<void> _removeRecentSearch(String search) async {
    setState(() {
      _recentSearches.remove(search);
    });
    
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setStringList('recent_searches', _recentSearches);
  }

  Future<void> _clearRecentSearches() async {
    setState(() {
      _recentSearches.clear();
    });
    
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.remove('recent_searches');
  }

  IconData _getSortIcon(String sort) {
    switch (sort) {
      case 'Name': return Icons.sort_by_alpha;
      case 'Date': return Icons.access_time;
      case 'Size': return Icons.data_usage;
      case 'Type': return Icons.category;
      default: return Icons.sort;
    }
  }

  // File helper methods (same as before)
  Color _getFileColor(String extension) {
    switch (extension.toLowerCase()) {
      case '.pdf': return Colors.red;
      case '.doc':
      case '.docx': return Colors.blue;
      case '.txt': return Colors.grey;
      case '.jpg':
      case '.jpeg':
      case '.png': return Colors.green;
      default: return Colors.orange;
    }
  }

  IconData _getFileIcon(String extension) {
    switch (extension.toLowerCase()) {
      case '.pdf': return Icons.picture_as_pdf;
      case '.doc':
      case '.docx': return Icons.description;
      case '.txt': return Icons.text_snippet;
      case '.jpg':
      case '.jpeg':
      case '.png': return Icons.image;
      default: return Icons.insert_drive_file;
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _fadeController.dispose();
    _slideController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }
}
