import 'dart:typed_data';

/// Trên nền tảng Mobile/Desktop native, việc giải mã ảnh QR được xử lý bằng
/// `MobileScannerController.analyzeImage(filePath)`.
Future<String?> decodeQrImageBytes(Uint8List bytes, {String mimeType = 'image/png'}) async {
  return null;
}
