import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../utils/qr_image_decoder.dart';

class QrScannerModal extends StatefulWidget {
  final Function(String code) onScanned;
  final List<dynamic>? availableRooms;
  final List<dynamic>? availableEquipments;
  final String? title;
  final String? subtitle;

  const QrScannerModal({
    super.key,
    required this.onScanned,
    this.availableRooms,
    this.availableEquipments,
    this.title,
    this.subtitle,
  });

  /// Hàm tiện ích mở Scanner dưới dạng Dialog đẹp mắt
  static Future<void> show({
    required BuildContext context,
    required Function(String code) onScanned,
    List<dynamic>? availableRooms,
    List<dynamic>? availableEquipments,
    String? title,
    String? subtitle,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => QrScannerModal(
        onScanned: onScanned,
        availableRooms: availableRooms,
        availableEquipments: availableEquipments,
        title: title,
        subtitle: subtitle,
      ),
    );
  }

  @override
  State<QrScannerModal> createState() => _QrScannerModalState();
}

class _QrScannerModalState extends State<QrScannerModal>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _scannerController;
  late final AnimationController _animController;
  late final Animation<double> _scanLineAnimation;

  final TextEditingController _quickInputCtrl = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  bool _hasDetected = false;
  bool _torchEnabled = false;
  bool _isDecodingImage = false;
  String? _uploadError;
  Uint8List? _uploadedPreviewBytes;

  @override
  void initState() {
    super.initState();

    // Khởi tạo camera - webcam trước trên Web, camera sau trên Android/LDPlayer
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: kIsWeb ? CameraFacing.front : CameraFacing.back,
      returnImage: false,
    );

    // Hiệu ứng tia laser quét lên xuống
    _animController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);

    _scanLineAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _scannerController.dispose();
    _quickInputCtrl.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_hasDetected) return;

    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue?.trim();
      if (code != null && code.isNotEmpty) {
        _hasDetected = true;
        Navigator.of(context).pop();
        widget.onScanned(code);
        break;
      }
    }
  }

  void _selectCode(String code) {
    if (_hasDetected) return;
    _hasDetected = true;
    Navigator.of(context).pop();
    widget.onScanned(code.trim());
  }

  /// Tải hình ảnh chứa mã QR từ máy tính / thư viện ảnh và tự động giải mã
  Future<void> _pickAndScanQrImage() async {
    if (_isDecodingImage || _hasDetected) return;

    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );
      if (picked == null || !mounted) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      setState(() {
        _isDecodingImage = true;
        _uploadError = null;
        _uploadedPreviewBytes = bytes;
      });

      String? decodedCode;

      if (kIsWeb) {
        final lowerName = picked.name.toLowerCase();
        String mimeType = 'image/png';
        if (lowerName.endsWith('.jpg') || lowerName.endsWith('.jpeg')) {
          mimeType = 'image/jpeg';
        } else if (lowerName.endsWith('.webp')) {
          mimeType = 'image/webp';
        } else if (lowerName.endsWith('.gif')) {
          mimeType = 'image/gif';
        }
        decodedCode = await decodeQrImageBytes(bytes, mimeType: mimeType);
      } else {
        final BarcodeCapture? capture = await _scannerController.analyzeImage(picked.path);
        if (capture != null) {
          for (final barcode in capture.barcodes) {
            final value = barcode.rawValue?.trim();
            if (value != null && value.isNotEmpty) {
              decodedCode = value;
              break;
            }
          }
        }
      }

      if (!mounted) return;

      if (decodedCode != null && decodedCode.isNotEmpty) {
        setState(() {
          _isDecodingImage = false;
        });
        _selectCode(decodedCode);
      } else {
        setState(() {
          _isDecodingImage = false;
          _uploadError = 'Không tìm thấy mã QR hợp lệ trong ảnh. Vui lòng chọn ảnh rõ nét và không bị cắt mất góc mã QR.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDecodingImage = false;
        _uploadError = 'Lỗi khi đọc ảnh mã QR: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final dialogWidth = screenWidth > 500 ? 460.0 : screenWidth * 0.92;
    const boxSize = 220.0;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.white,
      child: SizedBox(
        width: dialogWidth,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. THANH TIÊU ĐỀ
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: const BoxDecoration(
                  color: Color(0xFF0D47A1),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title ?? 'QUÉT MÃ QR PHÒNG / THIẾT BỊ',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            widget.subtitle ?? 'Đưa camera vào mã QR hoặc tải hình ảnh mã QR lên',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white, size: 22),
                      tooltip: 'Đóng',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              // 2. KHUNG CAMERA SCANNER CÓ KHUNG NGẮM & TIA LASER
              Container(
                color: Colors.black,
                height: 280,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Camera stream
                    MobileScanner(
                      controller: _scannerController,
                      onDetect: _onDetect,
                      errorBuilder: (context, error, child) {
                        return Container(
                          color: const Color(0xFF1E293B),
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.videocam_off_outlined,
                                color: Colors.amber,
                                size: 40,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Không thể kết nối Camera / Webcam',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Vui lòng kiểm tra quyền truy cập máy ảnh hoặc bấm nút tải ảnh mã QR lên bên dưới.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                    // Lớp phủ tối xung quanh khung quét (Overlay)
                    IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                        ),
                      ),
                    ),

                    // Khung ngắm quét mã (Viewfinder Box)
                    SizedBox(
                      width: boxSize,
                      height: boxSize,
                      child: Stack(
                        children: [
                          // 4 Góc bo viền xanh lá / cyan phong cách scanner
                          Positioned(
                            top: 0,
                            left: 0,
                            child: _buildCorner(isTop: true, isLeft: true),
                          ),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: _buildCorner(isTop: true, isLeft: false),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            child: _buildCorner(isTop: false, isLeft: true),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: _buildCorner(isTop: false, isLeft: false),
                          ),

                          // Tia laser quét chuyển động lên xuống
                          AnimatedBuilder(
                            animation: _scanLineAnimation,
                            builder: (context, child) {
                              return Positioned(
                                top: _scanLineAnimation.value * (boxSize - 4),
                                left: 8,
                                right: 8,
                                child: Container(
                                  height: 3,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Colors.transparent,
                                        Color(0xFF00E5FF),
                                        Colors.white,
                                        Color(0xFF00E5FF),
                                        Colors.transparent,
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF00E5FF).withValues(alpha: 0.8),
                                        blurRadius: 8,
                                        spreadRadius: 2,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    // Nút tải ảnh mã QR nhanh ở góc trên bên trái khung camera
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D47A1).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.add_photo_alternate_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          tooltip: 'Tải hình ảnh mã QR lên',
                          onPressed: _isDecodingImage ? null : _pickAndScanQrImage,
                        ),
                      ),
                    ),

                    // Nút điều khiển camera: Đổi camera & Bật/Tắt flash
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Row(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: IconButton(
                              icon: Icon(
                                _torchEnabled ? Icons.flash_on : Icons.flash_off,
                                color: _torchEnabled ? Colors.amber : Colors.white,
                                size: 20,
                              ),
                              tooltip: 'Bật/Tắt đèn Flash',
                              onPressed: () async {
                                await _scannerController.toggleTorch();
                                setState(() {
                                  _torchEnabled = !_torchEnabled;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: IconButton(
                              icon: const Icon(
                                Icons.flip_camera_ios,
                                color: Colors.white,
                                size: 20,
                              ),
                              tooltip: 'Đổi Camera (Trước / Sau / Webcam)',
                              onPressed: () => _scannerController.switchCamera(),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Gợi ý bên dưới khung quét
                    Positioned(
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.center_focus_strong, color: Color(0xFF00E5FF), size: 14),
                            SizedBox(width: 4),
                            Text(
                              'Căn chỉnh mã QR vào giữa khung',
                              style: TextStyle(color: Colors.white, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Lớp phủ loading khi đang giải mã ảnh tải lên
                    if (_isDecodingImage)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.75),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircularProgressIndicator(color: Color(0xFF00E5FF)),
                              SizedBox(height: 12),
                              Text(
                                'Đang đọc mã QR từ hình ảnh...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 3. KHU VỰC TẢI ẢNH MÃ QR, CHỌN NHANH & NHẬP TAY
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Nút tải hình ảnh mã QR từ máy / thư viện
                    SizedBox(
                      height: 44,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE3F2FD),
                          foregroundColor: const Color(0xFF0D47A1),
                          elevation: 0,
                          side: const BorderSide(color: Color(0xFF0D47A1), width: 1.2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _isDecodingImage ? null : _pickAndScanQrImage,
                        icon: _isDecodingImage
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF0D47A1),
                                ),
                              )
                            : const Icon(Icons.upload_file_rounded, size: 20),
                        label: Text(
                          _isDecodingImage
                              ? 'Đang phân tích hình ảnh mã QR...'
                              : 'Tải hình ảnh mã QR từ máy / thư viện',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),

                    // Hiển thị cảnh báo nếu ảnh tải lên không chứa mã QR hợp lệ
                    if (_uploadError != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            if (_uploadedPreviewBytes != null) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Image.memory(
                                  _uploadedPreviewBytes!,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 10),
                            ] else ...[
                              Icon(Icons.error_outline, color: Colors.red.shade700, size: 22),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                _uploadError!,
                                style: TextStyle(
                                  color: Colors.red.shade800,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    // Danh sách mã thiết bị của phòng (nếu đang quét mã thiết bị)
                    if (widget.availableEquipments != null &&
                        widget.availableEquipments!.isNotEmpty) ...[
                      const Row(
                        children: [
                          Icon(Icons.devices_other, size: 15, color: Color(0xFF00695C)),
                          SizedBox(width: 4),
                          Text(
                            'Hoặc bấm chọn nhanh mã thiết bị trong phòng:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF00695C),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: widget.availableEquipments!.take(8).map((eq) {
                          final qr = (eq['ma_qr_thiet_bi'] ?? eq['ma_tai_san'] ?? '').toString();
                          final name = (eq['ten_thiet_bi'] ?? qr).toString();
                          return ActionChip(
                            avatar: const Icon(Icons.qr_code_2, size: 15, color: Color(0xFF00695C)),
                            label: Text(
                              '$qr • $name',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF00695C),
                              ),
                            ),
                            backgroundColor: Colors.teal.shade50,
                            side: BorderSide(color: Colors.teal.shade200),
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                            onPressed: () => _selectCode(qr),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Danh sách mã phòng mẫu TVU để test nhanh
                    if (widget.availableRooms != null &&
                        widget.availableRooms!.isNotEmpty) ...[
                      const Row(
                        children: [
                          Icon(Icons.touch_app, size: 15, color: Color(0xFF0D47A1)),
                          SizedBox(width: 4),
                          Text(
                            'Hoặc bấm chọn nhanh phòng học mẫu TVU:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0D47A1),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: widget.availableRooms!
                            .where((r) => r['dang_su_dung'] != 0 && r['dang_su_dung'] != false)
                            .take(6)
                            .map((r) {
                          final qr = r['ma_qr_dinh_danh'] ?? 'TVU-${r['so_phong']}';
                          final shortName = r['so_phong_day_du'] ??
                              (r['so_phong'] != null ? 'B21.${r['so_phong']}' : qr);
                          return ActionChip(
                            avatar: const Icon(Icons.qr_code, size: 15, color: Color(0xFF0D47A1)),
                            label: Text(
                              shortName,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0D47A1),
                              ),
                            ),
                            backgroundColor: Colors.blue.shade50,
                            side: BorderSide(color: Colors.blue.shade200),
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                            onPressed: () => _selectCode(qr),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Ô nhập tay số phòng nếu quét không tiện
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _quickInputCtrl,
                            decoration: InputDecoration(
                              labelText: widget.availableEquipments != null
                                  ? 'Gõ mã thiết bị (VD: TVU-B21-102-ML01)'
                                  : 'Gõ mã phòng hoặc mã thiết bị',
                              hintText: widget.availableEquipments != null
                                  ? 'TVU-B21-102-ML01'
                                  : 'B21.102 hoặc TVU-B21-102-ML01',
                              prefixIcon: const Icon(Icons.qr_code, size: 18),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            ),
                            onSubmitted: (val) {
                              if (val.trim().isNotEmpty) _selectCode(val.trim());
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0D47A1),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('Chọn', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                          onPressed: () {
                            final val = _quickInputCtrl.text.trim();
                            if (val.isNotEmpty) _selectCode(val);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Vẽ 4 góc khung ngắm quét mã
  Widget _buildCorner({required bool isTop, required bool isLeft}) {
    const size = 26.0;
    const thickness = 4.0;
    const color = Color(0xFF00E5FF);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        border: Border(
          top: isTop ? const BorderSide(color: color, width: thickness) : BorderSide.none,
          bottom: !isTop ? const BorderSide(color: color, width: thickness) : BorderSide.none,
          left: isLeft ? const BorderSide(color: color, width: thickness) : BorderSide.none,
          right: !isLeft ? const BorderSide(color: color, width: thickness) : BorderSide.none,
        ),
      ),
    );
  }
}
