import 'package:document_vault/screens/passcode_setup_screen.dart';
import 'package:document_vault/services/passcode_service.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart' as firebase_storage;
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import '../services/auth_service.dart';
import '../services/document_service.dart';
import 'auth_screen.dart';
import 'document_viewer_screen.dart';

class ProfileScreen extends StatefulWidget {
  @override
  _ProfileScreenState createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with TickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final DocumentService _documentService = DocumentService();
  final ImagePicker _picker = ImagePicker();

  Map<String, dynamic>? _userData;
  File? _profileImageFile;
  bool _isLoading = true;
  bool _isDarkMode = false;
  bool _isEditingName = false;
  bool _notificationsEnabled = true;
  bool _biometricEnabled = false;

  final TextEditingController _nameController = TextEditingController();

  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _loadUserData();
    _loadPreferences();
  }

  // Add this method to ProfileScreen
  Future<void> _updateProfileImage() async {
    try {
      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(color: Color(0xFF667eea)),
              SizedBox(width: 16),
              Text('Updating profile picture...'),
            ],
          ),
        ),
      );

      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() {
          _profileImageFile = File(pickedFile.path);
        });

        // Upload to Firebase Storage
        User? user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          String fileName = 'profile_pictures/${user.uid}.jpg';
          firebase_storage.Reference ref = firebase_storage
              .FirebaseStorage
              .instance
              .ref()
              .child(fileName);

          firebase_storage.UploadTask uploadTask = ref.putFile(
            _profileImageFile!,
          );

          await uploadTask;
          String downloadUrl = await ref.getDownloadURL();

          // Update Firebase Auth user photoURL
          await user.updatePhotoURL(downloadUrl);

          // Update Firestore user document
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .update({
                'photoURL': downloadUrl,
                'updatedAt': FieldValue.serverTimestamp(),
              });

          Navigator.pop(context); // Close loading dialog

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Profile picture updated successfully!'),
              backgroundColor: Colors.green,
            ),
          );

          // Reload user data to reflect changes
          await _loadUserData();
        }
      } else {
        Navigator.pop(context); // Close loading dialog if no image selected
      }
    } catch (e) {
      Navigator.pop(context); // Close loading dialog
      print('Failed to update profile image: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update profile picture: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Update the biometric toggle method
  Future<void> _toggleBiometricLock(bool value) async {
    if (value) {
      // Check if biometric is available before enabling
      final LocalAuthentication localAuth = LocalAuthentication();
      final bool canCheckBiometrics = await localAuth.canCheckBiometrics;
      final bool isDeviceSupported = await localAuth.isDeviceSupported();

      if (!canCheckBiometrics && !isDeviceSupported) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Biometric authentication not available on this device',
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Test authentication before enabling
      try {
        final bool didAuthenticate = await localAuth.authenticate(
          localizedReason: 'Verify your biometric to enable lock',
          options: AuthenticationOptions(biometricOnly: true, stickyAuth: true),
        );

        if (!didAuthenticate) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Biometric authentication failed'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error testing biometric authentication'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    // Save preference
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometric_enabled', value);

    setState(() {
      _biometricEnabled = value;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          value ? 'Biometric lock enabled' : 'Biometric lock disabled',
        ),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _setupAnimations() {
    _fadeController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );

    _slideController = AnimationController(
      duration: Duration(milliseconds: 600),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeIn));

    _slideAnimation = Tween<Offset>(begin: Offset(0, 0.3), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _slideController, curve: Curves.easeOutBack),
        );

    _fadeController.forward();
    _slideController.forward();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: _isLoading ? _buildLoadingState() : _buildProfileContent(),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFF667eea), strokeWidth: 3),
          SizedBox(height: 16),
          Text(
            'Loading your profile...',
            style: TextStyle(color: Colors.grey[600], fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileContent() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: CustomScrollView(
          slivers: [
            _buildSliverAppBar(),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  children: [
                    _buildUserInfoCard(),
                    SizedBox(height: 20),
                    _buildStatsGrid(),
                    SizedBox(height: 20),
                    _buildStorageProgressCard(),
                    SizedBox(height: 20),
                    _buildRecentActivityCard(),
                    SizedBox(height: 20),
                    _buildSettingsSection(),
                    SizedBox(height: 20),
                    _buildQuickActionsSection(),
                    SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar() {
    User? user = FirebaseAuth.instance.currentUser;

    return SliverAppBar(
      expandedHeight: 280,
      floating: false,
      pinned: true,
      backgroundColor: Color(0xFF667eea),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF667eea), Color(0xFF764ba2)],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: 60),
              _buildProfileAvatar(user),
              SizedBox(height: 16),
              _buildUserNameSection(user),
              SizedBox(height: 8),
              _buildUserEmail(user),
              SizedBox(height: 12),
              _buildVerificationBadge(user),
            ],
          ),
        ),
      ),
      actions: [
        IconButton(
          icon: Icon(Icons.edit, color: Colors.white),
          onPressed: _showEditProfileDialog,
        ),
        IconButton(
          icon: Icon(Icons.settings, color: Colors.white),
          onPressed: _showAdvancedSettings,
        ),
      ],
    );
  }

  Widget _buildProfileAvatar(User? user) {
    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        Hero(
          tag: 'profile_avatar',
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 60,
              backgroundColor: Colors.white,
              backgroundImage: _profileImageFile != null
                  ? FileImage(_profileImageFile!)
                  : (user?.photoURL != null
                        ? NetworkImage(user!.photoURL!) as ImageProvider
                        : null),
              child: (_profileImageFile == null && user?.photoURL == null)
                  ? Text(
                      (user?.displayName ?? user?.email ?? 'U')[0]
                          .toUpperCase(),
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF667eea),
                      ),
                    )
                  : null,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Color(0xFF667eea),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: IconButton(
            icon: Icon(Icons.camera_alt, color: Colors.white, size: 20),
            onPressed: _updateProfileImage,
          ),
        ),
      ],
    );
  }

  Widget _buildUserNameSection(User? user) {
    return _isEditingName
        ? Container(
            width: 250,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameController,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.white),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.white),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.white, width: 2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.check, color: Colors.white),
                  onPressed: _updateUserName,
                ),
                IconButton(
                  icon: Icon(Icons.close, color: Colors.white70),
                  onPressed: () {
                    setState(() {
                      _isEditingName = false;
                    });
                  },
                ),
              ],
            ),
          )
        : GestureDetector(
            onTap: () {
              setState(() {
                _isEditingName = true;
                _nameController.text =
                    _userData?['fullName'] ?? user?.displayName ?? '';
              });
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _userData?['fullName'] ?? user?.displayName ?? 'User',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 8),
                Icon(Icons.edit, color: Colors.white70, size: 18),
              ],
            ),
          );
  }

  Widget _buildUserEmail(User? user) {
    return Text(
      user?.email ?? 'No email',
      style: TextStyle(fontSize: 16, color: Colors.white70),
    );
  }

  Widget _buildVerificationBadge(User? user) {
    bool isVerified = user?.emailVerified ?? false;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isVerified ? Colors.green : Colors.orange,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isVerified ? Icons.verified : Icons.warning,
            color: Colors.white,
            size: 16,
          ),
          SizedBox(width: 4),
          Text(
            isVerified ? 'Verified' : 'Unverified',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserInfoCard() {
    User? user = FirebaseAuth.instance.currentUser;

    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.person, color: Color(0xFF667eea)),
                SizedBox(width: 8),
                Text(
                  'Account Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            _buildInfoRow('User ID', user?.uid ?? 'N/A'),
            _buildInfoRow('Account Type', _getAccountType()),
            _buildInfoRow('Member Since', _getMemberSince()),
            _buildInfoRow('Last Login', _getLastLogin()),
            if (!user!.emailVerified)
              Padding(
                padding: EdgeInsets.only(top: 16),
                child: ElevatedButton.icon(
                  onPressed: _sendVerificationEmail,
                  icon: Icon(Icons.email),
                  label: Text('Verify Email'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: Color(0xFF2D3748),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Documents',
            '${_userData?['documentsCount'] ?? 0}',
            Icons.folder,
            Colors.blue,
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'Favorites',
            _getFavoritesCount(),
            Icons.favorite,
            Colors.red,
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'Uploads',
            _getUploadsThisMonth(),
            Icons.upload,
            Colors.green,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3748),
              ),
            ),
            Text(
              title,
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStorageProgressCard() {
    int usedBytes = _userData?['storageUsed'] ?? 0;
    int totalBytes = 5 * 1024 * 1024 * 1024; // 5 GB
    double progress = usedBytes / totalBytes;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.cloud, color: Color(0xFF667eea)),
                SizedBox(width: 8),
                Text(
                  'Storage Usage',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
                Spacer(),
                Text(
                  '${(progress * 100).toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF667eea),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 12,
                backgroundColor: Colors.grey[300],
                valueColor: AlwaysStoppedAnimation<Color>(
                  progress > 0.8 ? Colors.red : Color(0xFF667eea),
                ),
              ),
            ),
            SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatFileSize(usedBytes),
                  style: TextStyle(color: Colors.grey[600]),
                ),
                Text(
                  _formatFileSize(totalBytes),
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ),
            if (progress > 0.8)
              Padding(
                padding: EdgeInsets.only(top: 12),
                child: Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning, color: Colors.orange),
                      SizedBox(width: 8),
                      Text(
                        'Storage almost full! Consider upgrading.',
                        style: TextStyle(color: Colors.orange[800]),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivityCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.history, color: Color(0xFF667eea)),
                SizedBox(width: 8),
                Text(
                  'Recent Activity',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('documents')
                  .where(
                    'userId',
                    isEqualTo: FirebaseAuth.instance.currentUser?.uid,
                  )
                  .orderBy('uploadedAt', descending: true)
                  .limit(3)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return Center(child: CircularProgressIndicator());
                }

                if (snapshot.data!.docs.isEmpty) {
                  return _buildEmptyActivity();
                }

                return Column(
                  children: snapshot.data!.docs.map<Widget>((doc) {
                    var data = doc.data() as Map<String, dynamic>;
                    return _buildActivityItem(doc, data);
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyActivity() {
    return Container(
      padding: EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(Icons.inbox, size: 48, color: Colors.grey[400]),
          SizedBox(height: 12),
          Text('No recent activity', style: TextStyle(color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildActivityItem(
    QueryDocumentSnapshot doc,
    Map<String, dynamic> data,
  ) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _getFileColor(data['fileExtension'] ?? ''),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          _getFileIcon(data['fileExtension'] ?? ''),
          color: Colors.white,
          size: 20,
        ),
      ),
      title: Text(
        data['fileName'] ?? 'Unknown',
        style: TextStyle(fontWeight: FontWeight.w500),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        _formatDate(data['uploadedAt']),
        style: TextStyle(fontSize: 12),
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DocumentViewerScreen(document: doc),
          ),
        );
      },
    );
  }

  Widget _buildSettingsSection() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(Icons.settings, color: Color(0xFF667eea)),
                SizedBox(width: 8),
                Text(
                  'Preferences',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ],
            ),
          ),
          _buildToggleSettingItem(
            Icons.notifications,
            'Push Notifications',
            'Receive notifications for uploads and shares',
            _notificationsEnabled,
            (value) {
              setState(() {
                _notificationsEnabled = value;
              });
            },
          ),
          // Add this to your settings section in ProfileScreen
          _buildToggleSettingItem(
            Icons.pin,
            'Change Passcode',
            'Update your app unlock passcode',
            false, // This is not a toggle, just an action
            (value) async {
              bool? success = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      PasscodeSetupScreen(isFirstTime: false, isUpdate: true),
                ),
              );

              if (success == true) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Passcode updated successfully'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
          ),

          _buildToggleSettingItem(
            Icons.fingerprint,
            'Biometric Lock',
            'Use fingerprint or face unlock',
            _biometricEnabled,
            _toggleBiometricLock, // Use the new method
          ),
          _buildToggleSettingItem(
            Icons.dark_mode,
            'Dark Mode',
            'Use dark theme',
            _isDarkMode,
            (value) {
              setState(() {
                _isDarkMode = value;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildToggleSettingItem(
    IconData icon,
    String title,
    String subtitle,
    bool value,
    Function(bool) onChanged,
  ) {
    return ListTile(
      leading: Container(
        padding: EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Color(0xFF667eea).withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: Color(0xFF667eea), size: 20),
      ),
      title: Text(title, style: TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: Color(0xFF667eea),
      ),
    );
  }

  Widget _buildQuickActionsSection() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.flash_on, color: Color(0xFF667eea)),
                SizedBox(width: 8),
                Text(
                  'Quick Actions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildQuickActionButton(
                    'Backup Data',
                    Icons.backup,
                    Colors.green,
                    _showBackupDialog,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildQuickActionButton(
                    'Export Data',
                    Icons.file_download,
                    Colors.blue,
                    _showExportDialog,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildQuickActionButton(
                    'Help & Support',
                    Icons.help,
                    Colors.orange,
                    _showHelpDialog,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildQuickActionButton(
                    'Sign Out',
                    Icons.logout,
                    Colors.red,
                    _showSignOutDialog,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionButton(
    String title,
    IconData icon,
    Color color,
    VoidCallback onPressed,
  ) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(title, style: TextStyle(fontSize: 12)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  // Action Methods
  Future<void> _loadUserData() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        DocumentSnapshot doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        if (doc.exists) {
          setState(() {
            _userData = doc.data() as Map<String, dynamic>;
            _nameController.text =
                _userData?['fullName'] ?? user.displayName ?? '';
            _isLoading = false;
          });
        } else {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('Error loading user data: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadPreferences() async {
    // Load stored preferences (implement shared_preferences)
  }

  Future<void> _updateUserName() async {
    String newName = _nameController.text.trim();
    if (newName.isEmpty) return;

    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'fullName': newName});

        setState(() {
          _isEditingName = false;
          _userData?['fullName'] = newName;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Name updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update name'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _sendVerificationEmail() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('No user logged in');
      }

      if (user.emailVerified) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Email is already verified!'),
            backgroundColor: Colors.green,
          ),
        );
        return;
      }

      // Check if user can send verification (rate limiting)
      await user.reload();
      user = FirebaseAuth.instance.currentUser;

      await user?.sendEmailVerification();

      // Show success dialog with instructions
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.email, color: Colors.green),
              SizedBox(width: 8),
              Text('Verification Email Sent'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('A verification email has been sent to:'),
              SizedBox(height: 8),
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  user?.email ?? '',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              SizedBox(height: 16),
              Text(
                '• Check your inbox and spam folder\n'
                '• Click the verification link in the email\n'
                '• Return to the app and refresh',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('OK'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _checkEmailVerified();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF667eea),
                foregroundColor: Colors.white,
              ),
              child: Text('Check Status'),
            ),
          ],
        ),
      );
    } catch (e) {
      String errorMessage = 'Failed to send verification email';

      if (e.toString().contains('too-many-requests')) {
        errorMessage = 'Too many requests. Please wait before trying again.';
      } else if (e.toString().contains('user-disabled')) {
        errorMessage = 'This account has been disabled.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage), backgroundColor: Colors.red),
      );
    }
  }

  // Add method to check email verification status
  Future<void> _checkEmailVerified() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      await user?.reload();
      user = FirebaseAuth.instance.currentUser;

      if (user?.emailVerified == true) {
        // Update Firestore
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user!.uid)
            .update({
              'emailVerified': true,
              'verifiedAt': FieldValue.serverTimestamp(),
            });

        setState(() {
          // Trigger rebuild to update UI
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Email verified successfully! ✅'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Email not yet verified. Please check your email.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error checking verification status'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Dialog Methods
  void _showEditProfileDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Edit Profile'),
        content: Text('Full profile editing coming soon!'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showAdvancedSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Advanced Settings',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 20),
            ListTile(
              leading: Icon(Icons.security),
              title: Text('Security Settings'),
              onTap: () {
                Navigator.pop(context);
                // Navigate to security settings
              },
            ),
            ListTile(
              leading: Icon(Icons.privacy_tip),
              title: Text('Privacy Policy'),
              onTap: () {
                Navigator.pop(context);
                // Navigate to privacy policy
              },
            ),
            ListTile(
              leading: Icon(Icons.info),
              title: Text('About'),
              onTap: () {
                Navigator.pop(context);
                // Navigate to about page
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showBackupDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Backup Data'),
        content: Text('Backup feature coming soon!'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showExportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Export Data'),
        content: Text('Export feature coming soon!'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Help & Support'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Need help? Contact us:'),
            SizedBox(height: 8),
            Text('Email: support@documentvault.com'),
            Text('Phone: +1-234-567-8900'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showSignOutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Sign Out'),
        content: Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);

              // Clear passcode when signing out
              await PasscodeService().deletePasscode();

              // Sign out from Firebase
              await FirebaseAuth.instance.signOut();

              // Navigation will be handled automatically by AuthStateHandler
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  // Helper Methods
  String _getAccountType() {
    return _userData?['accountType'] ?? 'Free';
  }

  String _getMemberSince() {
    if (_userData?['createdAt'] != null) {
      Timestamp timestamp = _userData!['createdAt'];
      DateTime date = timestamp.toDate();
      return '${date.day}/${date.month}/${date.year}';
    }
    return 'Unknown';
  }

  String _getLastLogin() {
    User? user = FirebaseAuth.instance.currentUser;
    if (user?.metadata.lastSignInTime != null) {
      DateTime date = user!.metadata.lastSignInTime!;
      return '${date.day}/${date.month}/${date.year}';
    }
    return 'Unknown';
  }

  String _getFavoritesCount() {
    // This would need to be calculated from documents with isFavorite = true
    return '0'; // Placeholder
  }

  String _getUploadsThisMonth() {
    // This would need to be calculated from documents uploaded this month
    return '0'; // Placeholder
  }

  Color _getFileColor(String extension) {
    switch (extension.toLowerCase()) {
      case '.pdf':
        return Colors.red;
      case '.doc':
      case '.docx':
        return Colors.blue;
      case '.txt':
        return Colors.grey;
      case '.jpg':
      case '.jpeg':
      case '.png':
        return Colors.green;
      default:
        return Colors.orange;
    }
  }

  IconData _getFileIcon(String extension) {
    switch (extension.toLowerCase()) {
      case '.pdf':
        return Icons.picture_as_pdf;
      case '.doc':
      case '.docx':
        return Icons.description;
      case '.txt':
        return Icons.text_snippet;
      case '.jpg':
      case '.jpeg':
      case '.png':
        return Icons.image;
      default:
        return Icons.insert_drive_file;
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return 'Unknown';
    if (timestamp is Timestamp) {
      DateTime date = timestamp.toDate();
      return '${date.day}/${date.month}/${date.year}';
    }
    return 'Unknown';
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _nameController.dispose();
    super.dispose();
  }
}
