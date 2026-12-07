import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../widgets/equipment_lifecycle_dialog.dart';
import '../widgets/tvu_chrome.dart';
import '../widgets/user_profile_dialog.dart';
import 'login_screen.dart';

class TechnicianScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const TechnicianScreen({super.key, required this.user});

  @override
  State<TechnicianScreen> createState() => _TechnicianScreenState();
}

class _TechnicianScreenState extends State<TechnicianScreen> {
  final ApiService _api = ApiService();
  int _currentTabIndex = 0; // 0: Báo cáo sự cố, 1: Thiết bị & Bảo trì định kỳ
  List<dynamic> _incidents = [];
  List<dynamic> _rooms = [];
  List<dynamic> _maintenanceDue = [];
  List<dynamic> _buildings = [];
  List<dynamic> _campuses = [];
  bool _isLoading = true;
  bool _onlyAssignedToMe = true;

  // Bộ lọc KTV (Tab Sự cố)
  String _selectedStatus = 'Tất cả';
  String _searchQuery = '';
  String _campusFilter = 'Tất cả';
  String _buildingFilter = 'Tất cả';
  final TextEditingController _searchCtrl = TextEditingController();

  // Bộ lọc Phòng & Thiết bị (Tab Bảo trì định kỳ)
  String _roomSearchQuery = '';
  String _roomCampusFilter = 'Tất cả';
  String _roomBuildingFilter = 'Tất cả';
  String _roomDueFilter = 'Tất cả';
  final TextEditingController _roomSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _roomSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      _api.getAllIncidents(assignedToMe: _onlyAssignedToMe),
      _api.getBuildings(),
      _api.getCampuses(),
      _api.getRooms(),
      _api.getMaintenanceDue(),
    ]);

    if (mounted) {
      setState(() {
        _incidents = results[0];
        _buildings = results[1];
        _campuses = results[2];
        _rooms = results[3];
        _maintenanceDue = results[4];
        _isLoading = false;
      });
    }
  }

  Future<void> _loadIncidents() async {
    setState(() => _isLoading = true);
    final incidents = await _api.getAllIncidents(assignedToMe: _onlyAssignedToMe);
    if (mounted) {
      setState(() {
        _incidents = incidents;
        _isLoading = false;
      });
    }
  }

  String _getRoomCampusName(dynamic r) {
    if (r is! Map) return 'Khu I';
    final dn = r['day_nha'] ?? r['dayNha'];
    if (dn != null && dn is Map) {
      final kv = dn['khuon_vien'] ?? dn['khuonVien'];
      if (kv != null && kv is Map) {
        final name = (kv['ma_viet_tat'] ?? kv['ten_khuon_vien'] ?? '').toString().trim();
        if (name.isNotEmpty) return name;
      }
    }
    if (r['ten_khu'] != null && r['ten_khu'].toString().trim().isNotEmpty) {
      return r['ten_khu'].toString().trim();
    }
    final maToa = (r['ma_toa'] ?? '').toString().toUpperCase();
    if (maToa == 'A24') return 'Khu II';
    return 'Khu I';
  }

  String _getRoomBuildingName(dynamic r) {
    if (r is! Map) return 'Tòa nhà B21';
    if (r['ten_day_nha'] != null && r['ten_day_nha'].toString().isNotEmpty) {
      return r['ten_day_nha'].toString();
    }
    final dn = r['day_nha'] ?? r['dayNha'];
    if (dn != null && dn is Map && dn['ten_day_nha'] != null) {
      return dn['ten_day_nha'].toString();
    }
    final qr = (r['ma_qr_dinh_danh'] ?? '').toString();
    final match = RegExp(r'^TVU-([A-Z0-9]+)-', caseSensitive: false).firstMatch(qr);
    if (match != null) {
      return 'Tòa nhà ${match.group(1)}';
    }
    return 'Tòa nhà B21';
  }

  String _getBuildingCampus(dynamic b) {
    if (b is! Map) return 'Khu I';
    final kv = b['khuon_vien'] ?? b['khuonVien'];
    if (kv != null && kv is Map) {
      final name = (kv['ma_viet_tat'] ?? kv['ten_khuon_vien'] ?? '').toString().trim();
      if (name.isNotEmpty) return name;
    }
    final maToa = (b['ma_toa'] ?? '').toString().toUpperCase();
    if (maToa == 'A24') return 'Khu II';
    return 'Khu I';
  }

  List<String> get _uniqueCampusList {
    final Set<String> list = {};
    for (final c in _campuses) {
      if (c is Map) {
        final name = (c['ma_viet_tat'] ?? c['ten_khuon_vien'] ?? '').toString().trim();
        if (name.isNotEmpty) list.add(name);
      }
    }
    for (final b in _buildings) {
      if (b is Map) {
        final name = _getBuildingCampus(b);
        if (name.isNotEmpty) list.add(name);
      }
    }
    if (list.isEmpty) return ['Khu I', 'Khu II'];
    final sorted = list.toList()..sort();
    return sorted;
  }

  List<dynamic> get _availableBuildings {
    if (_campusFilter == 'Tất cả') {
      return _buildings;
    }
    return _buildings.where((b) {
      if (b is! Map) return false;
      final campus = _getBuildingCampus(b).trim().toLowerCase();
      final filter = _campusFilter.trim().toLowerCase();
      return campus == filter;
    }).toList();
  }

  bool get _hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _campusFilter != 'Tất cả' ||
      _buildingFilter != 'Tất cả' ||
      _selectedStatus != 'Tất cả';

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _searchQuery = '';
      _selectedStatus = 'Tất cả';
      _campusFilter = 'Tất cả';
      _buildingFilter = 'Tất cả';
    });
  }

  List<dynamic> get _filteredIncidents {
    return _incidents.where((item) {
      // 1. Lọc theo trạng thái
      if (_selectedStatus != 'Tất cả' && (item['trang_thai'] ?? '') != _selectedStatus) {
        return false;
      }

      final room = item['phongHoc'] ?? item['phong_hoc'];
      final roomMap = room is Map ? room : <String, dynamic>{};
      final roomNum = (roomMap['so_phong_day_du'] ?? roomMap['so_phong'] ?? '').toString().toLowerCase();
      final pureRoom = (roomMap['so_phong'] ?? '').toString().toLowerCase();
      final ticketCode = (item['ma_phieu_su_co'] ?? '').toString().toLowerCase();
      final desc = (item['mo_ta_hu_hong'] ?? '').toString().toLowerCase();
      final reporter = item['nguoi_bao_cao_info'] ?? item['nguoiBaoCao'];
      final reporterName = (reporter != null ? (reporter['ho_va_ten'] ?? '') : '').toString().toLowerCase();

      // 2. Tìm kiếm theo số phòng, mã phiếu, mô tả, người báo
      final q = _searchQuery.trim().toLowerCase();
      if (q.isNotEmpty) {
        final matches = roomNum.contains(q) ||
            pureRoom.contains(q) ||
            ticketCode.contains(q) ||
            desc.contains(q) ||
            reporterName.contains(q);
        if (!matches) return false;
      }

      // 3. Lọc theo Khu
      if (_campusFilter != 'Tất cả') {
        final campusName = _getRoomCampusName(roomMap).trim().toLowerCase();
        final cFilter = _campusFilter.trim().toLowerCase();
        if (campusName != cFilter) {
          return false;
        }
      }

      // 4. Lọc theo Tòa
      if (_buildingFilter != 'Tất cả') {
        final bName = _getRoomBuildingName(roomMap).toLowerCase();
        final maToa = (roomMap['ma_toa'] ?? (roomMap['day_nha'] != null ? roomMap['day_nha']['ma_toa'] : '')).toString().toLowerCase();
        final bFilter = _buildingFilter.toLowerCase().replaceAll('tòa', '').trim();
        final matchesB = bName.contains(bFilter) ||
            maToa == bFilter ||
            'tòa $maToa' == _buildingFilter.toLowerCase() ||
            bName.contains(_buildingFilter.toLowerCase());
        if (!matchesB) return false;
      }

      return true;
    }).toList();
  }

  Widget _buildFilterRow({
    required String icon,
    required String title,
    required Color badgeColor,
    required Color badgeTextColor,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 76,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: badgeTextColor.withValues(alpha: 0.15)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(icon, style: const TextStyle(fontSize: 12)),
                const SizedBox(width: 4),
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: badgeTextColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildCampusChip(String label) {
    final bool isSelected = _campusFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : Colors.black87,
          ),
        ),
        selected: isSelected,
        onSelected: (val) {
          setState(() {
            _campusFilter = label;
            _buildingFilter = 'Tất cả';
          });
        },
        selectedColor: const Color(0xFF1B5E20),
        backgroundColor: Colors.white,
        checkmarkColor: Colors.white,
        showCheckmark: isSelected,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isSelected ? const Color(0xFF1B5E20) : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _buildBuildingChip(String label) {
    final bool isSelected = _buildingFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : Colors.black87,
          ),
        ),
        selected: isSelected,
        onSelected: (val) {
          setState(() => _buildingFilter = label);
        },
        selectedColor: const Color(0xFF1B5E20),
        backgroundColor: Colors.white,
        checkmarkColor: Colors.white,
        showCheckmark: isSelected,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isSelected ? const Color(0xFF1B5E20) : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _buildStatusChip(String label) {
    final bool isSelected = _selectedStatus == label;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : Colors.black87,
          ),
        ),
        selected: isSelected,
        onSelected: (val) {
          setState(() => _selectedStatus = label);
        },
        selectedColor: const Color(0xFF1B5E20),
        backgroundColor: Colors.white,
        checkmarkColor: Colors.white,
        showCheckmark: isSelected,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isSelected ? const Color(0xFF1B5E20) : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  void _showZoomImage(BuildContext context, String url) {
    final imgUrl = ApiService.formatImageUrl(url);
    if (imgUrl.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imgUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (c, e, s) => Container(
                    padding: const EdgeInsets.all(24),
                    color: Colors.white,
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.broken_image, size: 48, color: Colors.grey),
                        SizedBox(height: 8),
                        Text('Không thể tải ảnh'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: InkWell(
                onTap: () => Navigator.pop(ctx),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                  child: const Icon(Icons.close, color: Colors.white, size: 22),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showUpdateStatusDialog(Map<String, dynamic> item, String targetStatus) {
    final noteCtrl = TextEditingController(
      text: targetStatus == 'Đang xử lý' 
          ? 'Kỹ thuật viên đã tiếp nhận và đang tiến hành kiểm tra sửa chữa.' 
          : 'Đã thay thế linh kiện, kiểm tra hoạt động tốt và dọn dẹp hiện trường.',
    );
    bool isSaving = false;
    final List<Uint8List> resolvedImagesBytesList = [];
    final List<String> resolvedImagesNamesList = [];
    final ImagePicker picker = ImagePicker();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) {
          // 1. Chụp ảnh từ camera điện thoại
          Future<void> captureFromCamera() async {
            if (resolvedImagesBytesList.length >= 5) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('⚠️ Đã đạt tối đa 5 ảnh bằng chứng nghiệm thu!')),
              );
              return;
            }
            try {
              final XFile? photo = await picker.pickImage(
                source: ImageSource.camera,
                maxWidth: 1280,
                maxHeight: 1280,
                imageQuality: 85,
              );
              if (photo != null) {
                final bytes = await photo.readAsBytes();
                setDlgState(() {
                  if (resolvedImagesBytesList.length < 5) {
                    resolvedImagesBytesList.add(bytes);
                    resolvedImagesNamesList.add(photo.name);
                  }
                });
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Lỗi mở máy ảnh: $e')),
                );
              }
            }
          }

          // 2. Tải ảnh từ thư viện thiết bị (hỗ trợ chọn nhiều ảnh cùng lúc)
          Future<void> pickFromGallery() async {
            if (resolvedImagesBytesList.length >= 5) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('⚠️ Đã đạt tối đa 5 ảnh bằng chứng nghiệm thu!')),
              );
              return;
            }
            try {
              final List<XFile> photos = await picker.pickMultiImage(
                maxWidth: 1280,
                maxHeight: 1280,
                imageQuality: 85,
              );
              if (photos.isNotEmpty) {
                for (final photo in photos) {
                  if (resolvedImagesBytesList.length >= 5) break;
                  final bytes = await photo.readAsBytes();
                  resolvedImagesBytesList.add(bytes);
                  resolvedImagesNamesList.add(photo.name);
                }
                setDlgState(() {});
              }
            } catch (_) {
              // Fallback nếu pickMultiImage không khả dụng
              try {
                final XFile? photo = await picker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 1280,
                  maxHeight: 1280,
                  imageQuality: 85,
                );
                if (photo != null) {
                  final bytes = await photo.readAsBytes();
                  setDlgState(() {
                    if (resolvedImagesBytesList.length < 5) {
                      resolvedImagesBytesList.add(bytes);
                      resolvedImagesNamesList.add(photo.name);
                    }
                  });
                }
              } catch (err) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Lỗi mở thư viện: $err')),
                  );
                }
              }
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Icon(
                  targetStatus == 'Đang xử lý' ? Icons.play_circle_fill : Icons.verified,
                  color: targetStatus == 'Hoàn thành' ? Colors.green : const Color(0xFF0D47A1),
                  size: 24,
                ),
                const SizedBox(width: 8),
                Text(
                  targetStatus == 'Đang xử lý' ? 'TIẾP NHẬN SỰ CỐ' : 'HOÀN TẤT & NGHIỆM THU',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Mã phiếu: ${item['ma_phieu_su_co']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0D47A1))),
                          const SizedBox(height: 2),
                          Builder(builder: (_) {
                            final r = item['phongHoc'] ?? item['phong_hoc'];
                            final soPhong = r != null ? (r['so_phong_day_du'] ?? 'B21.${r['so_phong']}') : '${item['ma_phong_hoc']}';
                            var khu = r != null ? (r['ten_khu'] ?? 'Tòa B').toString() : 'Tòa B';
                            if (khu.startsWith('Khu ')) khu = khu.replaceFirst('Khu ', 'Tòa ');
                            return Text('Phòng học: $soPhong ($khu)', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600));
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Ghi chú xử lý / Biên bản khắc phục: *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: noteCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Nhập chi tiết linh kiện thay thế, giải pháp xử lý...',
                        isDense: true,
                      ),
                    ),
                    if (targetStatus == 'Hoàn thành') ...[
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Ảnh bằng chứng nghiệm thu: *',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1B5E20)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: resolvedImagesBytesList.isNotEmpty ? Colors.green.shade50 : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: resolvedImagesBytesList.isNotEmpty ? Colors.green.shade400 : Colors.grey.shade300,
                              ),
                            ),
                            child: Text(
                              '${resolvedImagesBytesList.length}/5 ảnh',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: resolvedImagesBytesList.isNotEmpty ? Colors.green.shade800 : Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Chụp ảnh máy ảnh điện thoại hoặc tải ảnh hiện trường sau khi sửa (tối đa 5 ảnh):',
                        style: TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),

                      // Danh sách thumbnail ảnh đã chụp / tải lên
                      if (resolvedImagesBytesList.isNotEmpty) ...[
                        SizedBox(
                          height: 88,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: resolvedImagesBytesList.length,
                            separatorBuilder: (c, i) => const SizedBox(width: 8),
                            itemBuilder: (context, idx) {
                              final bytes = resolvedImagesBytesList[idx];
                              return Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.green.shade600, width: 2),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: Image.memory(
                                        bytes,
                                        width: 84,
                                        height: 84,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: -5,
                                    right: -5,
                                    child: InkWell(
                                      onTap: () => setDlgState(() {
                                        resolvedImagesBytesList.removeAt(idx);
                                        resolvedImagesNamesList.removeAt(idx);
                                      }),
                                      child: Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: const BoxDecoration(
                                          color: Colors.red,
                                          shape: BoxShape.circle,
                                          boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)],
                                        ),
                                        child: const Icon(Icons.close, color: Colors.white, size: 14),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],

                      // 2 Nút: Mở Camera & Thư viện ảnh
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF1B5E20),
                                side: const BorderSide(color: Color(0xFF1B5E20), width: 1.5),
                                padding: const EdgeInsets.symmetric(vertical: 9),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.camera_alt, size: 17),
                              label: const Text('Mở Camera', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                              onPressed: resolvedImagesBytesList.length < 5 ? () => captureFromCamera() : null,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.teal.shade800,
                                side: BorderSide(color: Colors.teal.shade700, width: 1.5),
                                padding: const EdgeInsets.symmetric(vertical: 9),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.photo_library, size: 17),
                              label: const Text('Thư Viện Ảnh', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                              onPressed: resolvedImagesBytesList.length < 5 ? () => pickFromGallery() : null,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Hủy'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: targetStatus == 'Hoàn thành' ? Colors.green.shade700 : const Color(0xFF0D47A1),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: isSaving 
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.check, size: 18),
                onPressed: isSaving
                    ? null
                    : () async {
                        setDlgState(() => isSaving = true);
                        final res = await _api.updateIncidentStatus(
                          item['ma_su_co_id'],
                          targetStatus,
                          note: noteCtrl.text.trim(),
                          imagesBytesList: resolvedImagesBytesList,
                          imagesNamesList: resolvedImagesNamesList,
                        );
                        setDlgState(() => isSaving = false);

                        if (context.mounted) {
                          Navigator.pop(ctx);
                          if (res['status'] == 'success') {
                            final count = resolvedImagesBytesList.length;
                            final msg = count > 0 
                                ? '✅ Đã hoàn tất và lưu $count ảnh bằng chứng nghiệm thu!' 
                                : '✅ Đã cập nhật trạng thái: $targetStatus';
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg), backgroundColor: Colors.green),
                            );
                            _loadIncidents();
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res['message'] ?? 'Thất bại'), backgroundColor: Colors.red),
                            );
                          }
                        }
                      },
                label: Text(
                  targetStatus == 'Hoàn thành' ? 'Xác Nhận Hoàn Thành & Nghiệm Thu' : 'Xác Nhận Tiếp Nhận',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showReporterDialog(Map<String, dynamic> item) {
    final rep = item['nguoi_bao_cao_info'] ?? item['nguoiBaoCao'];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.person, color: Color(0xFF1B5E20)),
            SizedBox(width: 8),
            Text('THÔNG TIN NGƯỜI BÁO CÁO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoRow('Họ và tên:', rep != null ? (rep['ho_va_ten'] ?? 'Nguyễn Như Ngọc') : 'Nguyễn Như Ngọc'),
            _buildInfoRow('Mã SV / GV:', rep != null ? (rep['ten_dang_nhap'] ?? '110123030') : '110123030'),
            _buildInfoRow('Vai trò:', rep != null ? (rep['vai_tro'] ?? 'Sinh viên') : 'Sinh viên'),
            _buildInfoRow('Lớp / Đơn vị:', rep != null ? (rep['lop_don_vi'] ?? rep['lop_hoac_don_vi'] ?? 'DA23TTA') : 'DA23TTA'),
            _buildInfoRow('Số điện thoại:', rep != null ? (rep['so_dien_thoai'] ?? '0912345678') : '0912345678'),
            _buildInfoRow('Email TVU:', rep != null ? (rep['email_tvu'] ?? '110123030@st.tvu.edu.vn') : '110123030@st.tvu.edu.vn'),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1B5E20)),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.grey)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.black87)),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'Chờ tiếp nhận': return Colors.orange;
      case 'Đang xử lý': return Colors.blue;
      case 'Hoàn thành': return Colors.green;
      default: return Colors.grey;
    }
  }

  Widget _buildPhotoThumbnails(List<dynamic> list, String label, Color badgeColor) {
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: badgeColor)),
            const SizedBox(width: 6),
            Text('(${list.length} ảnh)', style: TextStyle(fontSize: 11, color: Colors.grey[600])),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 70,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: list.length,
            separatorBuilder: (c, i) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final raw = list[idx];
              final imgUrl = ApiService.formatImageUrl(raw);
              return InkWell(
                onTap: () => _showZoomImage(context, imgUrl),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.network(
                      imgUrl,
                      width: 70,
                      height: 70,
                      fit: BoxFit.cover,
                      errorBuilder: (c, e, s) => Container(
                        width: 70,
                        height: 70,
                        color: Colors.grey.shade100,
                        child: const Icon(Icons.broken_image, size: 24, color: Colors.grey),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  List<dynamic> get _availableRoomBuildings {
    if (_roomCampusFilter == 'Tất cả') {
      return _buildings;
    }
    return _buildings.where((b) {
      if (b is! Map) return false;
      final campus = _getBuildingCampus(b).trim().toLowerCase();
      final filter = _roomCampusFilter.trim().toLowerCase();
      return campus == filter;
    }).toList();
  }

  List<dynamic> _getDueItemsForRoom(int roomId) {
    return _maintenanceDue.where((m) {
      if (m is! Map) return false;
      final id = int.tryParse((m['ma_phong_hoc'] ?? '').toString());
      return id == roomId;
    }).toList();
  }

  bool _isDueItemOverdue(Map<String, dynamic> item) {
    final status = (item['tinh_trang_bao_tri'] ?? '').toString();
    if (status == 'Quá hạn') return true;
    final days = int.tryParse((item['so_ngay_con_lai'] ?? '').toString());
    if (days != null && days < 0) return true;
    final nextStr = (item['ngay_bao_tri_tiep_theo'] ?? '').toString();
    final nextDate = DateTime.tryParse(nextStr);
    if (nextDate != null) {
      return nextDate.isBefore(DateTime.now());
    }
    return false;
  }

  bool get _hasActiveRoomFilters =>
      _roomSearchQuery.isNotEmpty ||
      _roomCampusFilter != 'Tất cả' ||
      _roomBuildingFilter != 'Tất cả' ||
      _roomDueFilter != 'Tất cả';

  void _resetRoomFilters() {
    _roomSearchCtrl.clear();
    setState(() {
      _roomSearchQuery = '';
      _roomCampusFilter = 'Tất cả';
      _roomBuildingFilter = 'Tất cả';
      _roomDueFilter = 'Tất cả';
    });
  }

  List<dynamic> get _filteredRooms {
    return _rooms.where((r) {
      if (r is! Map) return false;
      // Chỉ hiển thị phòng đang sử dụng cho KTV đi bảo trì
      if (r['dang_su_dung'] == 0 || r['dang_su_dung'] == false) return false;

      final roomId = int.tryParse((r['ma_phong_hoc'] ?? '').toString()) ?? 0;
      final soPhong = (r['so_phong_day_du'] ?? r['so_phong'] ?? '').toString().toLowerCase();
      final pureRoom = (r['so_phong'] ?? '').toString().toLowerCase();
      final bName = _getRoomBuildingName(r).toLowerCase();
      final maToa = (r['ma_toa'] ?? (r['day_nha'] is Map ? r['day_nha']['ma_toa'] : '') ?? '').toString().toLowerCase();
      final cName = _getRoomCampusName(r).trim().toLowerCase();

      // 1. Tìm kiếm số phòng / tòa
      final q = _roomSearchQuery.trim().toLowerCase();
      if (q.isNotEmpty) {
        if (!soPhong.contains(q) && !pureRoom.contains(q) && !bName.contains(q) && !maToa.contains(q)) {
          return false;
        }
      }

      // 2. Lọc theo Khu
      if (_roomCampusFilter != 'Tất cả') {
        if (cName != _roomCampusFilter.trim().toLowerCase()) return false;
      }

      // 3. Lọc theo Tòa
      if (_roomBuildingFilter != 'Tất cả') {
        final bFilter = _roomBuildingFilter.toLowerCase().replaceAll('tòa', '').trim();
        final matchesB = bName.contains(bFilter) ||
            maToa == bFilter ||
            'tòa $maToa' == _roomBuildingFilter.toLowerCase() ||
            bName.contains(_roomBuildingFilter.toLowerCase());
        if (!matchesB) return false;
      }

      // 4. Lọc theo tình trạng bảo trì định kỳ
      if (_roomDueFilter != 'Tất cả') {
        final dueList = _getDueItemsForRoom(roomId);
        if (_roomDueFilter == 'Cần bảo trì' && dueList.isEmpty) return false;
        if (_roomDueFilter == 'Quá hạn') {
          final hasOverdue = dueList.any((item) => item is Map<String, dynamic> && _isDueItemOverdue(item));
          if (!hasOverdue) return false;
        }
      }

      return true;
    }).toList();
  }

  void _openRoomMaintenanceDialog(int roomId, String roomDisplayName, {int? highlightEquipmentId}) {
    showDialog(
      context: context,
      builder: (_) => EquipmentLifecycleDialog(
        roomId: roomId,
        roomName: roomDisplayName,
        canEdit: true,
        highlightEquipmentId: highlightEquipmentId,
        onUpdated: () {
          _loadAllData();
        },
        onIncidentTap: (inc) {
          final code = (inc['ma_phieu_su_co'] ?? '').toString().trim();
          if (code.isEmpty) return;
          final bool existsInCurrentList = _incidents.any(
            (e) => (e['ma_phieu_su_co'] ?? '').toString().trim().toLowerCase() == code.toLowerCase(),
          );
          _searchCtrl.text = code;
          setState(() {
            _currentTabIndex = 0;
            _selectedStatus = 'Tất cả';
            _campusFilter = 'Tất cả';
            _buildingFilter = 'Tất cả';
            _searchQuery = code;
            if (!existsInCurrentList && _onlyAssignedToMe) {
              _onlyAssignedToMe = false;
            }
          });
          if (!existsInCurrentList) {
            _loadIncidents();
          }
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('🔎 Đang mở phiếu sự cố $code'),
              backgroundColor: const Color(0xFF1B5E20),
              duration: const Duration(seconds: 2),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEquipMiniBadge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildMaintenanceSummaryCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade800, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomChip(String label, bool isSelected, VoidCallback onTap, {Color? selectedColor}) {
    final activeColor = selectedColor ?? const Color(0xFF1B5E20);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : Colors.black87,
          ),
        ),
        selected: isSelected,
        onSelected: (_) => onTap(),
        selectedColor: activeColor,
        backgroundColor: Colors.white,
        checkmarkColor: Colors.white,
        showCheckmark: isSelected,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isSelected ? activeColor : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _buildMaintenanceTab() {
    final activeRooms = _rooms.where((r) => r is Map && r['dang_su_dung'] != 0 && r['dang_su_dung'] != false).toList();
    final overdueList = _maintenanceDue
        .where((item) => item is Map<String, dynamic> && _isDueItemOverdue(item))
        .toList();
    final upcomingList = _maintenanceDue
        .where((item) => item is Map<String, dynamic> && !_isDueItemOverdue(item))
        .toList();
    final filteredRooms = _filteredRooms;

    return RefreshIndicator(
      onRefresh: _loadAllData,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // 1. BANNER TỔNG QUAN BẢO TRÌ ĐỊNH KỲ
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1B5E20), Color(0xFF00695C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.engineering, color: Colors.white, size: 24),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'THIẾT BỊ PHÒNG & BẢO TRÌ ĐỊNH KỲ',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.5),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Theo dõi vòng đời thiết bị từng phòng và ghi nhận lịch bảo dưỡng định kỳ',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. 3 THẺ THỐNG KÊ NHANH
          Row(
            children: [
              _buildMaintenanceSummaryCard(
                'Phòng hoạt động',
                '${activeRooms.length}',
                Icons.meeting_room_outlined,
                const Color(0xFF0D47A1),
              ),
              const SizedBox(width: 8),
              _buildMaintenanceSummaryCard(
                'Quá hạn bảo trì',
                '${overdueList.length}',
                Icons.warning_amber_rounded,
                Colors.red.shade700,
              ),
              const SizedBox(width: 8),
              _buildMaintenanceSummaryCard(
                'Sắp đến hạn (30 ngày)',
                '${upcomingList.length}',
                Icons.schedule,
                Colors.orange.shade800,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 3. DANH SÁCH ƯU TIÊN THIẾT BỊ CẦN BẢO TRÌ ĐỊNH KỲ
          if (_maintenanceDue.isNotEmpty) ...[
            TvuSectionHeader(
              title: 'Cần bảo trì định kỳ',
              padding: const EdgeInsets.only(bottom: 6),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  '${_maintenanceDue.length} thiết bị',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.red.shade800),
                ),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 124,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _maintenanceDue.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final item = _maintenanceDue[idx] as Map<String, dynamic>;
                  final overdue = _isDueItemOverdue(item);
                  final accent = overdue ? Colors.red.shade700 : Colors.orange.shade800;
                  final roomId = int.tryParse((item['ma_phong_hoc'] ?? '').toString()) ?? 0;
                  final equipmentId = int.tryParse((item['ma_thiet_bi'] ?? '').toString());
                  final roomLabel = (item['so_phong_day_du'] ?? item['so_phong'] ?? 'Phòng #$roomId').toString();
                  final nextDate = (item['ngay_bao_tri_tiep_theo'] ?? '').toString();

                  return Container(
                    width: 248,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: accent.withValues(alpha: 0.4), width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Phòng $roomLabel',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0D47A1)),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                overdue ? 'Quá hạn' : 'Sắp đến hạn',
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: accent),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          (item['ten_thiet_bi'] ?? 'Thiết bị').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '📅 Hạn bảo trì: $nextDate',
                          style: TextStyle(fontSize: 11.5, color: accent, fontWeight: FontWeight.w500),
                        ),
                        const Spacer(),
                        Align(
                          alignment: Alignment.centerRight,
                          child: InkWell(
                            onTap: () => _openRoomMaintenanceDialog(
                              roomId,
                              'Phòng $roomLabel',
                              highlightEquipmentId: equipmentId,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.teal.shade700,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.build, size: 12, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text(
                                    'Bảo trì ngay',
                                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 4. BỘ LỌC PHÒNG HỌC ĐA TẦNG
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _roomSearchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Tìm số phòng (VD: B21.102, D71.102, 101...)...',
                    hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
                    prefixIcon: const Icon(Icons.search, size: 20, color: Color(0xFF1B5E20)),
                    suffixIcon: _roomSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _roomSearchCtrl.clear();
                              setState(() => _roomSearchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF1B5E20), width: 1.5),
                    ),
                    isDense: true,
                  ),
                  onChanged: (val) => setState(() => _roomSearchQuery = val),
                ),
                const SizedBox(height: 8),

                // Lọc theo Khu
                _buildFilterRow(
                  icon: '🏛️',
                  title: 'Khu',
                  badgeColor: Colors.green.shade50,
                  badgeTextColor: const Color(0xFF1B5E20),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildRoomChip('Tất cả', _roomCampusFilter == 'Tất cả', () {
                          setState(() {
                            _roomCampusFilter = 'Tất cả';
                            _roomBuildingFilter = 'Tất cả';
                          });
                        }),
                        ..._uniqueCampusList.map((name) => _buildRoomChip(
                              name,
                              _roomCampusFilter == name,
                              () {
                                setState(() {
                                  _roomCampusFilter = name;
                                  _roomBuildingFilter = 'Tất cả';
                                });
                              },
                            )),
                      ],
                    ),
                  ),
                ),

                // Lọc theo Tòa
                _buildFilterRow(
                  icon: '🏢',
                  title: 'Tòa',
                  badgeColor: Colors.lightGreen.shade50,
                  badgeTextColor: const Color(0xFF1B5E20),
                  child: _availableRoomBuildings.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            'Không có tòa nhà nào trong khu này',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
                          ),
                        )
                      : SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildRoomChip('Tất cả', _roomBuildingFilter == 'Tất cả', () {
                                setState(() => _roomBuildingFilter = 'Tất cả');
                              }),
                              ..._availableRoomBuildings.map<Widget>((b) {
                                final code = b['ma_toa'] ?? '';
                                final label = 'Tòa $code';
                                return _buildRoomChip(label, _roomBuildingFilter == label, () {
                                  setState(() => _roomBuildingFilter = label);
                                });
                              }),
                            ],
                          ),
                        ),
                ),

                // Lọc theo hạn bảo trì
                _buildFilterRow(
                  icon: '🔧',
                  title: 'Bảo trì',
                  badgeColor: Colors.teal.shade50,
                  badgeTextColor: Colors.teal.shade800,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildRoomChip('Tất cả', _roomDueFilter == 'Tất cả', () {
                          setState(() => _roomDueFilter = 'Tất cả');
                        }),
                        _buildRoomChip(
                          'Cần bảo trì',
                          _roomDueFilter == 'Cần bảo trì',
                          () => setState(() => _roomDueFilter = 'Cần bảo trì'),
                          selectedColor: Colors.orange.shade800,
                        ),
                        _buildRoomChip(
                          'Quá hạn',
                          _roomDueFilter == 'Quá hạn',
                          () => setState(() => _roomDueFilter = 'Quá hạn'),
                          selectedColor: Colors.red.shade700,
                        ),
                      ],
                    ),
                  ),
                ),

                if (_hasActiveRoomFilters) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: Colors.red.shade700,
                      ),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Đặt lại bộ lọc', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      onPressed: _resetRoomFilters,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 5. DANH SÁCH CÁC PHÒNG HỌC & THIẾT BỊ
          TvuSectionHeader(
            title: 'Danh sách Phòng & Thiết bị',
            padding: const EdgeInsets.only(bottom: 6),
            trailing: Text(
              '${filteredRooms.length} phòng',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: Colors.grey.shade700),
            ),
          ),
          const SizedBox(height: 4),

          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filteredRooms.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Icon(Icons.meeting_room_outlined, size: 48, color: Colors.grey.shade400),
                  const SizedBox(height: 8),
                  Text(
                    _hasActiveRoomFilters
                        ? 'Không tìm thấy phòng học nào khớp bộ lọc'
                        : 'Chưa có phòng học nào đang hoạt động',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          else
            ...filteredRooms.map((r) {
              final room = r as Map<String, dynamic>;
              final roomId = int.tryParse((room['ma_phong_hoc'] ?? '').toString()) ?? 0;
              final roomCode = (room['so_phong_day_du'] ?? room['so_phong'] ?? '#$roomId').toString();
              final roomDisplayName = 'Phòng $roomCode';
              final bName = _getRoomBuildingName(room);
              final cName = _getRoomCampusName(room);
              final tang = room['tang'] ?? 1;
              final loaiPhong = (room['loai_phong'] ?? 'Lý thuyết').toString();

              final dueItems = _getDueItemsForRoom(roomId);
              final overdueCount = dueItems.where((m) => m is Map<String, dynamic> && _isDueItemOverdue(m)).length;
              final upcomingCount = dueItems.length - overdueCount;

              final acCount = int.tryParse((room['so_may_lanh'] ?? 0).toString()) ?? 0;
              final fanCount = int.tryParse((room['so_quat'] ?? 0).toString()) ?? 0;
              final tvCount = int.tryParse((room['so_tivi'] ?? 0).toString()) ?? 0;
              final pcCount = int.tryParse((room['so_may_tinh'] ?? 0).toString()) ?? 0;
              final deskCount = int.tryParse((room['so_ban_sinh_vien'] ?? 0).toString()) ?? 0;

              Color statusBg = Colors.green.shade50;
              Color statusTextCol = Colors.green.shade800;
              String statusLabel = 'Ổn định';
              if (overdueCount > 0) {
                statusBg = Colors.red.shade50;
                statusTextCol = Colors.red.shade700;
                statusLabel = '$overdueCount TB quá hạn bảo trì';
              } else if (upcomingCount > 0) {
                statusBg = Colors.orange.shade50;
                statusTextCol = Colors.orange.shade800;
                statusLabel = '$upcomingCount TB sắp đến hạn';
              }

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: overdueCount > 0 ? Colors.red.shade200 : Colors.grey.shade200,
                  ),
                ),
                elevation: 1.5,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B5E20).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.meeting_room, color: Color(0xFF1B5E20), size: 22),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  roomDisplayName,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0D47A1)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$bName ($cName) • Tầng $tang • $loaiPhong',
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: statusTextCol.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusTextCol),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (acCount > 0) _buildEquipMiniBadge(Icons.ac_unit, 'Máy lạnh: $acCount', Colors.cyan.shade800),
                          if (fanCount > 0) _buildEquipMiniBadge(Icons.air, 'Quạt: $fanCount', Colors.blue.shade700),
                          if (tvCount > 0) _buildEquipMiniBadge(Icons.tv, 'TV/Chiếu: $tvCount', Colors.purple.shade700),
                          if (pcCount > 0) _buildEquipMiniBadge(Icons.computer, 'Máy tính: $pcCount', Colors.indigo.shade700),
                          if (deskCount > 0) _buildEquipMiniBadge(Icons.chair_alt, 'Bàn SV: $deskCount', Colors.brown.shade600),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal.shade700,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.build_circle_outlined, size: 18),
                          label: const Text(
                            'Xem Thiết Bị & Bảo Trì Định Kỳ',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          onPressed: () => _openRoomMaintenanceDialog(roomId, roomDisplayName),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 24),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: const TvuFooter(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userName = widget.user['ho_va_ten'] ?? 'Kỹ thuật viên';
    final userUnit = widget.user['lop_don_vi'] ?? 'Tổ Kỹ Thuật TVU';
    final dueCount = _maintenanceDue.length;
    final bool isDesktop = MediaQuery.of(context).size.width >= 760;

    return Scaffold(
      backgroundColor: TvuColors.surfaceBg,
      bottomNavigationBar: isDesktop
          ? null
          : BottomNavigationBar(
              currentIndex: _currentTabIndex,
              selectedItemColor: TvuColors.navy,
              unselectedItemColor: Colors.grey.shade600,
              backgroundColor: Colors.white,
              type: BottomNavigationBarType.fixed,
              onTap: (index) => setState(() => _currentTabIndex = index),
              items: [
                const BottomNavigationBarItem(
                  icon: Icon(Icons.assignment_outlined),
                  activeIcon: Icon(Icons.assignment),
                  label: 'Báo Cáo Sự Cố',
                ),
                BottomNavigationBarItem(
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.build_circle_outlined),
                      if (dueCount > 0)
                        Positioned(
                          right: -6,
                          top: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                            child: Text(
                              '$dueCount',
                              style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                    ],
                  ),
                  activeIcon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.build_circle),
                      if (dueCount > 0)
                        Positioned(
                          right: -6,
                          top: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                            child: Text(
                              '$dueCount',
                              style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                    ],
                  ),
                  label: 'Thiết Bị & Bảo Trì',
                ),
              ],
            ),
      body: Column(
        children: [
          TvuHeader(
            portalSubtitle: _currentTabIndex == 0
                ? 'Cổng Kỹ Thuật Viên • Tiếp Nhận & Xử Lý Sự Cố'
                : 'Cổng Kỹ Thuật Viên • Thiết Bị Phòng & Bảo Trì Định Kỳ',
            user: widget.user,
            currentNavIndex: _currentTabIndex,
            onNavSelected: (index) => setState(() => _currentTabIndex = index),
            navItems: [
              const TvuNavItem(label: 'Báo Cáo Sự Cố', icon: Icons.assignment_outlined),
              TvuNavItem(
                label: 'Thiết Bị & Bảo Trì',
                icon: Icons.build_circle_outlined,
                badgeCount: dueCount,
              ),
            ],
            onProfileTap: () {
              showDialog(
                context: context,
                builder: (_) => UserProfileDialog(
                  user: widget.user,
                  onAvatarUpdated: (_) => setState(() {}),
                ),
              );
            },
            onRefresh: _loadAllData,
            onLogout: () async {
              final nav = Navigator.of(context);
              await _api.logout();
              if (!mounted) return;
              nav.pushReplacement(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              );
            },
          ),
          Expanded(
            child: _currentTabIndex == 1
                ? _buildMaintenanceTab()
                : Column(
        children: [
          // Header KTV
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 26,
                  backgroundColor: Color(0xFF1B5E20),
                  child: Icon(Icons.handyman, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(userName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text('$userUnit', style: TextStyle(color: Colors.grey[700], fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Tab lọc
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Được giao cho tôi')),
                    selected: _onlyAssignedToMe,
                    onSelected: (val) {
                      setState(() => _onlyAssignedToMe = true);
                      _loadIncidents();
                    },
                    selectedColor: const Color(0xFF1B5E20),
                    labelStyle: TextStyle(
                      color: _onlyAssignedToMe ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Tất cả sự cố')),
                    selected: !_onlyAssignedToMe,
                    onSelected: (val) {
                      setState(() => _onlyAssignedToMe = false);
                      _loadIncidents();
                    },
                    selectedColor: const Color(0xFF1B5E20),
                    labelStyle: TextStyle(
                      color: !_onlyAssignedToMe ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // KHU VỰC BỘ LỌC TÌM KIẾM, KHU VÀ TÒA NHÀ
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. THANH TÌM KIẾM SỐ PHÒNG, MÃ PHIẾU, MÔ TẢ
                TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Tìm theo số phòng (VD: B21.102, 102...), mã phiếu, mô tả...',
                    hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
                    prefixIcon: const Icon(Icons.search, size: 20, color: Color(0xFF1B5E20)),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF1B5E20), width: 1.5),
                    ),
                    isDense: true,
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
                const SizedBox(height: 6),

                // 2. HÀNG TRẠNG THÁI
                _buildFilterRow(
                  icon: '📌',
                  title: 'Trạng thái',
                  badgeColor: Colors.teal.shade50,
                  badgeTextColor: const Color(0xFF1B5E20),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildStatusChip('Tất cả'),
                        _buildStatusChip('Chờ tiếp nhận'),
                        _buildStatusChip('Đang xử lý'),
                        _buildStatusChip('Hoàn thành'),
                      ],
                    ),
                  ),
                ),

                // 3. HÀNG KHUÔN VIÊN
                _buildFilterRow(
                  icon: '🏛️',
                  title: 'Khu',
                  badgeColor: Colors.green.shade50,
                  badgeTextColor: const Color(0xFF1B5E20),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildCampusChip('Tất cả'),
                        ..._uniqueCampusList.map((name) => _buildCampusChip(name)),
                      ],
                    ),
                  ),
                ),

                // 4. HÀNG TÒA NHÀ (CHỈ HIỂN THỊ CÁC TÒA THUỘC KHU ĐÃ CHỌN)
                _buildFilterRow(
                  icon: '🏢',
                  title: 'Tòa',
                  badgeColor: Colors.lightGreen.shade50,
                  badgeTextColor: const Color(0xFF1B5E20),
                  child: _availableBuildings.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            'Không có tòa nhà nào trong khu này',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
                          ),
                        )
                      : SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildBuildingChip('Tất cả'),
                              ..._availableBuildings.map<Widget>((b) {
                                final code = b['ma_toa'] ?? '';
                                return _buildBuildingChip('Tòa $code');
                              }),
                            ],
                          ),
                        ),
                ),

                if (_hasActiveFilters) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: Colors.red.shade700,
                      ),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Đặt lại bộ lọc', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      onPressed: _resetFilters,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const Divider(height: 1),

          // Danh sách sự cố
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredIncidents.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_circle_outline, size: 60, color: Colors.grey[400]),
                            const SizedBox(height: 10),
                            Text(
                              _hasActiveFilters
                                  ? 'Không tìm thấy sự cố nào khớp với bộ lọc'
                                  : (_onlyAssignedToMe ? 'Bạn chưa có sự cố nào được phân công' : 'Chưa có sự cố nào trong hệ thống'),
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadIncidents,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: _filteredIncidents.length + 1,
                          itemBuilder: (context, index) {
                            if (index == _filteredIncidents.length) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: const TvuFooter(),
                                ),
                              );
                            }
                            final item = _filteredIncidents[index];
                            final status = item['trang_thai'] ?? 'Chờ tiếp nhận';
                            final room = item['phongHoc'] ?? item['phong_hoc'];
                            String roomText;
                            if (room != null) {
                              final soPhong = room['so_phong_day_du'] ?? 'B21.${room['so_phong']}';
                              var khu = (room['ten_khu'] ?? 'Tòa B').toString();
                              if (khu.startsWith('Khu ')) khu = khu.replaceFirst('Khu ', 'Tòa ');
                              roomText = 'Phòng $soPhong ($khu)';
                            } else {
                              roomText = 'Phòng #${item['ma_phong_hoc']}';
                            }
                            final reporter = item['nguoiBaoCao'] ?? item['nguoi_bao_cao'];
                            final reporterName = reporter != null ? reporter['ho_va_ten'] : 'Sinh viên TVU';

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 2,
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          item['ma_phieu_su_co'] ?? 'Phiếu SC',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: _getStatusColor(status).withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            status,
                                            style: TextStyle(
                                              color: _getStatusColor(status),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item['mo_ta_hu_hong'] ?? '',
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        const Icon(Icons.meeting_room, size: 15, color: Colors.grey),
                                        const SizedBox(width: 4),
                                        Text(roomText, style: TextStyle(color: Colors.grey[800], fontSize: 13, fontWeight: FontWeight.w500)),
                                        const SizedBox(width: 14),
                                        const Icon(Icons.person, size: 15, color: Colors.grey),
                                        const SizedBox(width: 4),
                                        Text('Báo bởi: $reporterName', style: TextStyle(color: Colors.grey[700], fontSize: 12)),
                                      ],
                                    ),
                                    if (item['vi_tri_trong_phong'] != null && (item['vi_tri_trong_phong'] as String).isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text('Vị trí: ${item['vi_tri_trong_phong']}', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                    ],

                                    // Hiển thị ảnh hiện trường & ảnh bằng chứng nghiệm thu của KTV
                                    Builder(builder: (context) {
                                      final rawImages = (item['hinh_anh_list'] as List<dynamic>?) ?? [];
                                      final reportImages = rawImages.where((i) => (i is Map && i['loai_hinh_anh'] != 'Nghiệm thu') || (i is String && !i.contains('resolved'))).toList();
                                      final proofImages = rawImages.where((i) => (i is Map && i['loai_hinh_anh'] == 'Nghiệm thu') || (i is String && i.contains('resolved'))).toList();

                                      return Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          _buildPhotoThumbnails(reportImages, '📷 Ảnh hiện trường ban đầu', const Color(0xFF0D47A1)),
                                          _buildPhotoThumbnails(proofImages, '🛠️ Bằng chứng nghiệm thu của KTV', const Color(0xFF1B5E20)),
                                        ],
                                      );
                                    }),

                                    const Divider(height: 18),

                                    // Các nút thao tác của Kỹ thuật viên
                                    Builder(builder: (context) {
                                      final myId = (widget.user['ma_nguoi_dung'] ?? widget.user['id'] ?? '').toString();
                                      final assignedKtvId = (item['ky_thuat_vien_id'] ?? '').toString();
                                      final bool hasKtv = assignedKtvId.isNotEmpty && assignedKtvId != '0' && assignedKtvId != 'null';
                                      final bool isAssignedToMe = hasKtv && (assignedKtvId == myId);
                                      final bool isAssignedToOther = hasKtv && (assignedKtvId != myId);
                                      final String assignedName = (item['ktv_ten'] != null && item['ktv_ten'] != 'Chưa phân công')
                                          ? item['ktv_ten']
                                          : (item['ktv_info'] != null ? item['ktv_info']['ho_va_ten'] : 'Khác');

                                      return Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: const Color(0xFF1B5E20),
                                              side: BorderSide(color: Colors.green.shade300),
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            icon: const Icon(Icons.badge_outlined, size: 15),
                                            label: const Text('Xem Người Báo', style: TextStyle(fontSize: 12)),
                                            onPressed: () => _showReporterDialog(item),
                                          ),
                                          Row(
                                            children: [
                                              // 1. Nếu phiếu "Chờ tiếp nhận": Hiện nút "Tiếp Nhận" (chưa được nghiệm thu ngay)
                                              if (status == 'Chờ tiếp nhận') ...[
                                                if (isAssignedToOther)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6)),
                                                    child: Text('🔒 Đã giao cho $assignedName', style: TextStyle(color: Colors.grey.shade700, fontSize: 11.5, fontStyle: FontStyle.italic)),
                                                  )
                                                else
                                                  ElevatedButton.icon(
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: Colors.blue.shade700,
                                                      foregroundColor: Colors.white,
                                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                      visualDensity: VisualDensity.compact,
                                                    ),
                                                    icon: const Icon(Icons.play_arrow, size: 16),
                                                    label: const Text('Tiếp Nhận', style: TextStyle(fontSize: 12)),
                                                    onPressed: () => _showUpdateStatusDialog(item, 'Đang xử lý'),
                                                  ),
                                              ],

                                              // 2. Nếu phiếu "Đang xử lý" (đã tiếp nhận hoặc đã được phân công): Cho phép Hoàn Tất & Nghiệm Thu
                                              if (status == 'Đang xử lý') ...[
                                                if (isAssignedToMe)
                                                  ElevatedButton.icon(
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: Colors.green.shade700,
                                                      foregroundColor: Colors.white,
                                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                      visualDensity: VisualDensity.compact,
                                                    ),
                                                    icon: const Icon(Icons.check_circle, size: 16),
                                                    label: const Text('Hoàn Tất & Nghiệm Thu', style: TextStyle(fontSize: 12)),
                                                    onPressed: () => _showUpdateStatusDialog(item, 'Hoàn thành'),
                                                  )
                                                else if (isAssignedToOther)
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(6)),
                                                    child: Text('🛠️ Đang xử lý bởi $assignedName', style: const TextStyle(color: Color(0xFF1565C0), fontSize: 11.5, fontWeight: FontWeight.bold)),
                                                  )
                                                else
                                                  ElevatedButton.icon(
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: Colors.blue.shade700,
                                                      foregroundColor: Colors.white,
                                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                                      visualDensity: VisualDensity.compact,
                                                    ),
                                                    icon: const Icon(Icons.play_arrow, size: 16),
                                                    label: const Text('Tiếp Nhận', style: TextStyle(fontSize: 12)),
                                                    onPressed: () => _showUpdateStatusDialog(item, 'Đang xử lý'),
                                                  ),
                                              ],

                                              // 3. Nếu phiếu đã hoàn thành:
                                              if (status == 'Hoàn thành') ...[
                                                const Text('✅ Đã hoàn tất', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12.5)),
                                              ],
                                            ],
                                          ),
                                        ],
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
          ),
        ],
      ),
    );
  }
}
