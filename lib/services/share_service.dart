import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/car_quotation.dart';
import 'pdf_generator_service.dart';

class ShareService {
  ShareService({PdfGeneratorService? pdfGeneratorService})
      : _pdfGenerator = pdfGeneratorService ?? PdfGeneratorService();

  final PdfGeneratorService _pdfGenerator;

  Future<void> shareQuotationPdf(CarQuotation quotation) async {
    final summary = _buildShareText(quotation);
    final fileName = _buildFileName(quotation.carModel, 'pdf');

    if (kIsWeb) {
      final bytes = await _pdfGenerator.generateQuotationPdfBytes(quotation);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'application/pdf',
              name: fileName,
            ),
          ],
          text: summary,
          subject: 'Car Quotation - ${quotation.fullModelName}',
        ),
      );
      return;
    }

    final pdfFile = await _pdfGenerator.generateQuotationPdf(quotation);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(pdfFile.path, mimeType: 'application/pdf')],
        text: summary,
        subject: 'Car Quotation - ${quotation.fullModelName}',
      ),
    );
  }

  Future<void> shareQuotationImage({
    required GlobalKey repaintBoundaryKey,
    required CarQuotation quotation,
  }) async {
    final boundary = repaintBoundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('Quotation preview is not ready to capture.');
    }

    final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Failed to encode quotation preview image.');
    }

    final pngBytes = byteData.buffer.asUint8List();
    final fileName = _buildFileName(quotation.carModel, 'png');

    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              pngBytes,
              mimeType: 'image/png',
              name: fileName,
            ),
          ],
          text: _buildShareText(quotation),
          subject: 'Car Quotation - ${quotation.fullModelName}',
        ),
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final filePath = p.join(tempDir.path, fileName);
    final imageFile = File(filePath);
    await imageFile.writeAsBytes(pngBytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(imageFile.path, mimeType: 'image/png')],
        text: _buildShareText(quotation),
        subject: 'Car Quotation - ${quotation.fullModelName}',
      ),
    );
  }

  String _buildFileName(String carModel, String extension) {
    final safeModel = carModel
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return 'quotation_${safeModel.isEmpty ? 'vehicle' : safeModel}_${DateTime.now().millisecondsSinceEpoch}.$extension';
  }

  String _buildShareText(CarQuotation quotation) {
    return 'Quotation for ${quotation.fullModelName} (${quotation.color}) - '
        'Final Price: ${PdfGeneratorService.formatCurrency(quotation.finalPrice)}';
  }
}
