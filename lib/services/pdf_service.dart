import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import '../screens/pdf_maker_screen.dart';

class PDFService {
  
  Future<File> createPDF({
    required List<DocumentPage> pages,
    required String title,
    required PageFormat format,
  }) async {
    final pdf = pw.Document();
    
    // Add pages to PDF
    for (int i = 0; i < pages.length; i++) {
      final pageImage = await _loadImageFromFile(pages[i].imageFile);
      
      pdf.addPage(
        pw.Page(
          pageFormat: _getPageFormat(format),
          margin: pw.EdgeInsets.all(20),
          build: (context) {
            return pw.Center(
              child: pw.Image(
                pageImage,
                fit: pw.BoxFit.contain,
              ),
            );
          },
        ),
      );
    }
    
    // Save PDF
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/${title.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf');
    
    await file.writeAsBytes(await pdf.save());
    
    return file;
  }

  Future<pw.ImageProvider> _loadImageFromFile(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    return pw.MemoryImage(bytes);
  }

  PdfPageFormat _getPageFormat(PageFormat format) {
    switch (format) {
      case PageFormat.a4:
        return PdfPageFormat.a4;
      case PageFormat.a3:
        return PdfPageFormat.a3;
      case PageFormat.letter:
        return PdfPageFormat.letter;
      case PageFormat.legal:
        return PdfPageFormat.legal;
    }
  }
}
