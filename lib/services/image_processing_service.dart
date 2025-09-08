import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

class ImageProcessingService {
  
  // Auto-enhance scanned document
  Future<File> enhanceDocument(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(bytes);
      
      if (image == null) throw Exception('Unable to decode image');
      
      // Apply document enhancement filters
      image = _adjustContrast(image, 1.2);
      image = _adjustBrightness(image, 10);
      image = _sharpenImage(image);
      image = _removeNoise(image);
      
      // Save enhanced image
      final tempDir = await getTemporaryDirectory();
      final enhancedFile = File('${tempDir.path}/enhanced_${DateTime.now().millisecondsSinceEpoch}.jpg');
      
      await enhancedFile.writeAsBytes(img.encodeJpg(image, quality: 95));
      
      return enhancedFile;
    } catch (e) {
      throw Exception('Enhancement failed: $e');
    }
  }

  // Auto-detect document edges and crop
  Future<File> autoDetectAndCrop(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(bytes);
      
      if (image == null) throw Exception('Unable to decode image');
      
      // Simple auto-crop implementation (you can enhance this with edge detection)
      final croppedImage = _autoDetectDocumentBounds(image);
      
      final tempDir = await getTemporaryDirectory();
      final croppedFile = File('${tempDir.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.jpg');
      
      await croppedFile.writeAsBytes(img.encodeJpg(croppedImage, quality: 95));
      
      return croppedFile;
    } catch (e) {
      // Return original if cropping fails
      return imageFile;
    }
  }

  // Convert to grayscale
  Future<File> convertToGrayscale(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    img.Image? image = img.decodeImage(bytes);
    
    if (image == null) throw Exception('Unable to decode image');
    
    image = img.grayscale(image);
    
    final tempDir = await getTemporaryDirectory();
    final grayFile = File('${tempDir.path}/gray_${DateTime.now().millisecondsSinceEpoch}.jpg');
    
    await grayFile.writeAsBytes(img.encodeJpg(image, quality: 95));
    
    return grayFile;
  }

  // Apply black and white filter
  Future<File> convertToBlackAndWhite(File imageFile, {int threshold = 128}) async {
    final bytes = await imageFile.readAsBytes();
    img.Image? image = img.decodeImage(bytes);
    
    if (image == null) throw Exception('Unable to decode image');
    
    // Convert to grayscale first
    image = img.grayscale(image);
    
    // Apply threshold
    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        final luminance = img.getLuminance(pixel);
        final newColor = luminance > threshold ? 0xFFFFFFFF : 0xFF000000;
        image.setPixel(x, y, newColor as img.Color);
      }
    }
    
    final tempDir = await getTemporaryDirectory();
    final bwFile = File('${tempDir.path}/bw_${DateTime.now().millisecondsSinceEpoch}.jpg');
    
    await bwFile.writeAsBytes(img.encodeJpg(image, quality: 95));
    
    return bwFile;
  }

  // Rotate image
  Future<File> rotateImage(File imageFile, int degrees) async {
    final bytes = await imageFile.readAsBytes();
    img.Image? image = img.decodeImage(bytes);
    
    if (image == null) throw Exception('Unable to decode image');
    
    image = img.copyRotate(image, angle: degrees);
    
    final tempDir = await getTemporaryDirectory();
    final rotatedFile = File('${tempDir.path}/rotated_${DateTime.now().millisecondsSinceEpoch}.jpg');
    
    await rotatedFile.writeAsBytes(img.encodeJpg(image, quality: 95));
    
    return rotatedFile;
  }

  // Compress image
  Future<File> compressImage(File imageFile, {int quality = 85}) async {
    final tempDir = await getTemporaryDirectory();
    final compressedFile = File('${tempDir.path}/compressed_${DateTime.now().millisecondsSinceEpoch}.jpg');
    
    final result = await FlutterImageCompress.compressAndGetFile(
      imageFile.absolute.path,
      compressedFile.path,
      quality: quality,
    );
    
    return result != null ? File(result.path) : imageFile;
  }

  // Private helper methods
  img.Image _adjustContrast(img.Image image, double contrast) {
    return img.adjustColor(image, contrast: contrast);
  }

  img.Image _adjustBrightness(img.Image image, int brightness) {
    return img.adjustColor(image, brightness: brightness);
  }

  img.Image _sharpenImage(img.Image image) {
    // Simple sharpening kernel
    const sharpenKernel = [
      0, -1, 0,
      -1, 5, -1,
      0, -1, 0
    ];
    
    return img.convolution(image, filter: sharpenKernel);
  }

  img.Image _removeNoise(img.Image image) {
    // Simple noise reduction using blur
    return img.gaussianBlur(image, radius: 1);
  }

  img.Image _autoDetectDocumentBounds(img.Image image) {
    // Simple implementation - crop 5% from each edge
    final cropX = (image.width * 0.05).round();
    final cropY = (image.height * 0.05).round();
    final cropWidth = image.width - (cropX * 2);
    final cropHeight = image.height - (cropY * 2);
    
    return img.copyCrop(image, 
      x: cropX, 
      y: cropY, 
      width: cropWidth, 
      height: cropHeight
    );
  }
}
