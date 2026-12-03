import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('decodeQrFromDataUrl')
external JSPromise<JSString> _decodeQrFromDataUrl(JSString dataUrl);

/// Giải mã QR từ dữ liệu ảnh trên Flutter Web thông qua hàm JS `window.decodeQrFromDataUrl`.
Future<String?> decodeQrImageBytes(Uint8List bytes, {String mimeType = 'image/png'}) async {
  try {
    final base64Data = base64Encode(bytes);
    final dataUrl = 'data:$mimeType;base64,$base64Data';
    final jsResult = await _decodeQrFromDataUrl(dataUrl.toJS).toDart;
    final value = jsResult.toDart.trim();
    return value.isEmpty ? null : value;
  } catch (_) {
    return null;
  }
}
