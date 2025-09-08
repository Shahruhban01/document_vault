import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';

class PermissionService {
  
  // Request camera and storage permissions
  static Future<bool> requestCameraAndStoragePermissions(BuildContext context) async {
    try {
      // For Android 13+ (API 33+), use photos instead of storage
      List<Permission> permissions = [
        Permission.camera,
      ];
      
      // Add appropriate storage permissions based on Android version
      if (await _isAndroid13OrAbove()) {
        permissions.addAll([
          Permission.photos,
          Permission.videos,
        ]);
      } else {
        permissions.add(Permission.storage);
      }
      
      Map<Permission, PermissionStatus> statuses = await permissions.request();
      
      // Check if all permissions are granted
      bool allGranted = true;
      for (var permission in permissions) {
        if (statuses[permission]?.isGranted != true) {
          allGranted = false;
          break;
        }
      }
      
      if (!allGranted) {
        await _showPermissionDialog(context, statuses);
      }
      
      return allGranted;
    } catch (e) {
      print('Error requesting permissions: $e');
      return false;
    }
  }
  
  // Check if running on Android 13+
  static Future<bool> _isAndroid13OrAbove() async {
    // This is a simplified check - you might want to use platform_device_id
    // or device_info_plus package for more accurate version detection
    return true; // Assume modern Android for safety
  }
  
  // Show permission explanation dialog
  static Future<void> _showPermissionDialog(
    BuildContext context, 
    Map<Permission, PermissionStatus> statuses
  ) async {
    List<String> deniedPermissions = [];
    
    statuses.forEach((permission, status) {
      if (!status.isGranted) {
        switch (permission) {
          case Permission.camera:
            deniedPermissions.add('Camera');
            break;
          case Permission.storage:
          case Permission.photos:
            deniedPermissions.add('Storage/Photos');
            break;
          case Permission.videos:
            deniedPermissions.add('Videos');
            break;
        }
      }
    });
    
    if (deniedPermissions.isNotEmpty) {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Permissions Required'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('The following permissions are required for the app to function:'),
              SizedBox(height: 8),
              ...deniedPermissions.map((perm) => Text('• $perm')),
              SizedBox(height: 16),
              Text('You can grant these permissions in app settings.'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Later'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                openAppSettings();
              },
              child: Text('Open Settings'),
            ),
          ],
        ),
      );
    }
  }
  
  // Check individual permissions
  static Future<bool> hasCameraPermission() async {
    return await Permission.camera.isGranted;
  }
  
  static Future<bool> hasStoragePermission() async {
    if (await _isAndroid13OrAbove()) {
      return await Permission.photos.isGranted;
    } else {
      return await Permission.storage.isGranted;
    }
  }
}
