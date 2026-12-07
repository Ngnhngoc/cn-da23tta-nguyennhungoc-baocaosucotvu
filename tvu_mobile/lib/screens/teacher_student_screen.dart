import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/qr_scanner_modal.dart';
import '../widgets/tvu_chrome.dart';
import '../widgets/user_profile_dialog.dart';
import 'create_report_screen.dart';
import 'login_screen.dart';

class TeacherStudentScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const TeacherStudentScreen({super.key, required this.user});

  @override
  State<TeacherStudentScreen> createState() => _TeacherStudentScreenState();
}

class _TeacherStudentScreenState extends State<TeacherStudentScreen> {
  final ApiService _api = ApiService();
  int _currentTabIndex = 0; // 0: Trang chủ (Danh sách sự cố), 1: Biểu mẫu báo cáo
  List<dynamic> _incidents = [];
  List<dynamic> _buildings = [];
  List<dynamic> _campuses = [];
  bool _isLoading = true;

  // Phòng & Thiết bị được quét từ mã QR để chuyển sang tab Báo Cáo
  Map<String, dynamic>? _scannedRoom;
  Map<String, dynamic>? _scannedEquipment;

  // Bộ lọc trạng thái: 'all', 'Chờ tiếp nhận', 'Đã phân công', 'Đang xử lý', 'Hoàn thành'
  String _selectedFilter = 'all';

  // Bộ lọc tìm kiếm phòng, khu, tòa
  String _searchQuery = '';
  String _campusFilter = 'Tất cả';
  String _buildingFilter = 'Tất cả';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      _api.getMyIncidents(),
      _api.getBuildings(),
      _api.getCampuses(),
    ]);
    if (mounted) {
      setState(() {
        _incidents = results[0] as List<dynamic>;
        _buildings = results[1] as List<dynamic>;
        _campuses = results[2] as List<dynamic>;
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
      _selectedFilter != 'all';

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _searchQuery = '';
      _selectedFilter = 'all';
      _campusFilter = 'Tất cả';
      _buildingFilter = 'Tất cả';
    });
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
        selectedColor: const Color(0xFF0D47A1),
        backgroundColor: Colors.white,
        checkmarkColor: Colors.white,
        showCheckmark: isSelected,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isSelected ? const Color(0xFF0D47A1) : Colors.grey.shade300,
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
        selectedColor: const Color(0xFF0D47A1),
        backgroundColor: Colors.white,
        checkmarkColor: Colors.white,
        showCheckmark: isSelected,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isSelected ? const Color(0xFF0D47A1) : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  // Mở Camera Quét Mã QR -> Hỗ trợ cả Quét QR Phòng (ra danh sách thiết bị) lẫn Quét thẳng QR Thiết Bị
  Future<void> _openQrScannerAndCreateReport() async {
    final rooms = await _api.getRooms();
    if (!mounted) return;

    QrScannerModal.show(
      context: context,
      availableRooms: rooms,
      onScanned: (qrCode) async {
        final trimmed = qrCode.trim();
        if (trimmed.isEmpty) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('🔍 Đang kiểm tra mã QR: $trimmed...'),
            duration: const Duration(seconds: 1),
          ),
        );

        final checkRes = await _api.checkRoomQr(trimmed);
        if (!mounted) return;

        if (checkRes['status'] == 'inactive') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(checkRes['message'] ?? 'Phòng học này đang tạm ngưng hoạt động!'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }

        if (checkRes['status'] == 'success' && checkRes['data'] != null) {
          final foundRoom = Map<String, dynamic>.from(checkRes['data'] as Map);
          final foundEq = checkRes['equipment'] is Map
              ? Map<String, dynamic>.from(checkRes['equipment'] as Map)
              : null;
          final roomName = foundRoom['so_phong_day_du'] ?? 'Phòng ${foundRoom['so_phong']}';

          setState(() {
            _scannedRoom = foundRoom;
            _scannedEquipment = foundEq;
            _currentTabIndex = 1;
          });

          if (foundEq != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('✅ Đã quét thiết bị [${foundEq['ma_tai_san']}] ${foundEq['ten_thiet_bi']} ($roomName)!'),
                backgroundColor: Colors.teal.shade700,
                duration: const Duration(seconds: 3),
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('✅ Đã nhận diện $roomName! Hãy quét mã QR từng thiết bị hoặc chọn thiết bị bên dưới.'),
                backgroundColor: Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } else {
          setState(() => _currentTabIndex = 1);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(checkRes['message'] ?? '⚠️ Mã QR "$trimmed" không khớp phòng hoặc thiết bị nào.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      },
    );
  }

  Color _getStatusColor(String? status) {
    switch (status) {
      case 'Chờ tiếp nhận':
        return Colors.orange;
      case 'Đang xử lý':
        return Colors.blue;
      case 'Hoàn thành':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  // Lọc danh sách sự cố theo bộ lọc
  List<dynamic> _getFilteredIncidents() {
    return _incidents.where((item) {
      // 1. Lọc theo trạng thái
      if (_selectedFilter != 'all') {
        if (_selectedFilter == 'Đã phân công') {
          if (item['ktv_info'] == null) return false;
        } else if (item['trang_thai'] != _selectedFilter) {
          return false;
        }
      }

      final room = item['phong_hoc'] ?? item['phongHoc'];
      final roomMap = room is Map ? room : <String, dynamic>{};
      final roomNum = (roomMap['so_phong_day_du'] ?? roomMap['so_phong'] ?? '').toString().toLowerCase();
      final pureRoom = (roomMap['so_phong'] ?? '').toString().toLowerCase();
      final ticketCode = (item['ma_phieu_su_co'] ?? '').toString().toLowerCase();
      final desc = (item['mo_ta_hu_hong'] ?? '').toString().toLowerCase();
      final pos = (item['vi_tri_trong_phong'] ?? '').toString().toLowerCase();

      // 2. Tìm kiếm theo số phòng, mã phiếu, mô tả
      final q = _searchQuery.trim().toLowerCase();
      if (q.isNotEmpty) {
        final matches = roomNum.contains(q) ||
            pureRoom.contains(q) ||
            ticketCode.contains(q) ||
            desc.contains(q) ||
            pos.contains(q);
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

  // Xem lịch sử chi tiết tiến độ xử lý của phiếu sự cố
  void _showIncidentHistoryModal(Map<String, dynamic> item) {
    final historyList = (item['lich_su_list'] as List<dynamic>?) ?? [];
    final room = item['phong_hoc'];
    final soPhong = room != null ? (room['so_phong_day_du'] ?? 'B21.${room['so_phong']}') : '${item['ma_phong_hoc']}';
    var khu = room != null ? (room['ten_khu'] ?? 'Tòa B').toString() : 'Tòa B';
    if (khu.startsWith('Khu ')) khu = khu.replaceFirst('Khu ', 'Tòa ');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thanh gạt modal
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),

            // Tiêu đề phiếu
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lịch Sử Phiếu: ${item['ma_phieu_su_co'] ?? 'Sự Cố'}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0D47A1)),
                      ),
                      const SizedBox(height: 2),
                      Text('Phòng $soPhong ($khu)', style: TextStyle(color: Colors.grey[700], fontSize: 13)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getStatusColor(item['trang_thai']).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item['trang_thai'] ?? 'Chờ tiếp nhận',
                    style: TextStyle(color: _getStatusColor(item['trang_thai']), fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),

            // Chi tiết mô tả ban đầu
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Mô tả hư hỏng báo cáo:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  Text(item['mo_ta_hu_hong'] ?? '', style: const TextStyle(fontSize: 13.5)),
                  if (item['ktv_info'] != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.engineering, size: 16, color: Color(0xFF0D47A1)),
                        const SizedBox(width: 6),
                        Text(
                          'KTV phụ trách: ${item['ktv_info']['ho_va_ten']} (SĐT: ${item['ktv_info']['so_dien_thoai']})',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0D47A1)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),
            const Text('Tiến độ xử lý:', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),

            // Timeline các bước xử lý
            Expanded(
              child: historyList.isEmpty
                  ? Center(
                      child: Text(
                        'Đã ghi nhận báo cáo vào hệ thống.\nĐang chờ Ban Quản lý tiếp nhận & phân công KTV.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                    )
                  : ListView.builder(
                      itemCount: historyList.length,
                      itemBuilder: (context, idx) {
                        final h = historyList[idx];
                        final timeStr = h['thoi_gian_cap_nhat'] != null
                            ? h['thoi_gian_cap_nhat'].toString().replaceAll('T', ' ').split('.').first
                            : '';
                        final isLast = idx == historyList.length - 1;

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              children: [
                                Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: isLast ? const Color(0xFF0D47A1) : Colors.grey[400],
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                ),
                                if (!isLast)
                                  Container(
                                    width: 2,
                                    height: 50,
                                    color: Colors.grey[300],
                                  ),
                              ],
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          h['trang_thai_moi'] ?? 'Cập nhật',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                        ),
                                        Text(timeStr, style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      h['noi_dung_ghi_chu'] ?? '',
                                      style: TextStyle(color: Colors.grey[800], fontSize: 12.5),
                                    ),
                                    if (h['nguoi_thuc_hien_ten'] != null)
                                      Text(
                                        'Thực hiện: ${h['nguoi_thuc_hien_ten']} (${h['nguoi_thuc_hien_vaitro'] ?? 'BQL'})',
                                        style: TextStyle(color: Colors.grey[500], fontSize: 11),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),

            // Nút đóng
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D47A1), foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('ĐÓNG'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userName = widget.user['ho_va_ten'] ?? 'Người dùng';
    final userRole = widget.user['vai_tro'] ?? 'Sinh viên';
    final userUnit = widget.user['lop_don_vi'] ?? 'TVU';
    final bool isDesktop = MediaQuery.of(context).size.width >= 760;

    return Scaffold(
      backgroundColor: TvuColors.surfaceBg,
      body: Column(
        children: [
          TvuHeader(
            portalSubtitle: 'Cổng $userRole • Quét QR & Báo Cáo Sự Cố Cơ Sở Vật Chất',
            user: widget.user,
            currentNavIndex: _currentTabIndex,
            onNavSelected: (idx) => setState(() => _currentTabIndex = idx),
            navItems: const [
              TvuNavItem(label: 'Sự Cố Của Tôi', icon: Icons.assignment_outlined),
              TvuNavItem(label: 'Báo Cáo Mới', icon: Icons.add_circle_outline),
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
            onRefresh: _loadData,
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
            child: _currentTabIndex == 0
                ? _buildHomeScreen(userName, userRole, userUnit)
                : CreateReportScreen(
                    user: widget.user,
                    initialRoom: _scannedRoom,
                    initialEquipment: _scannedEquipment,
                    onReportCreated: () {
                      _loadData();
                      setState(() {
                        _scannedRoom = null;
                        _scannedEquipment = null;
                        _currentTabIndex = 0;
                      });
                    },
                  ),
          ),
        ],
      ),

      // NÚT QUÉT MÃ QR NHANH: Góc dưới bên phải trên Web/Desktop (chỉ hiện ở tab Sự Cố Của Tôi), giữa BottomAppBar trên Mobile
      floatingActionButton: isDesktop
          ? (_currentTabIndex == 0
              ? FloatingActionButton.extended(
                  backgroundColor: TvuColors.navy,
                  foregroundColor: Colors.white,
                  elevation: 6,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: TvuColors.yellow, width: 1.5),
                  ),
                  tooltip: 'Quét Mã QR Phòng / Thiết Bị Nhanh',
                  onPressed: _openQrScannerAndCreateReport,
                  icon: const Icon(Icons.qr_code_scanner, color: TvuColors.yellow, size: 22),
                  label: const Text(
                    'Quét Mã QR Nhanh',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                )
              : null)
          : FloatingActionButton(
              backgroundColor: TvuColors.navy,
              foregroundColor: Colors.white,
              elevation: 4,
              shape: const CircleBorder(),
              tooltip: 'Quét Mã QR & Báo Cáo Sự Cố',
              onPressed: _openQrScannerAndCreateReport,
              child: const Icon(Icons.qr_code_scanner, size: 30),
            ),
      floatingActionButtonLocation: isDesktop
          ? FloatingActionButtonLocation.endFloat
          : FloatingActionButtonLocation.centerDocked,

      // THANH ĐIỀU HƯỚNG DƯỚI ĐÁY CÓ RÃNH KHOÉT (chỉ hiện trên Mobile)
      bottomNavigationBar: isDesktop
          ? null
          : BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8.0,
        color: Colors.white,
        elevation: 10,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // Nút 1: Trang chủ sự cố đã báo cáo
              InkWell(
                onTap: () => setState(() => _currentTabIndex = 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.assignment,
                      color: _currentTabIndex == 0 ? const Color(0xFF0D47A1) : Colors.grey,
                      size: 24,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Sự Cố Của Tôi',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: _currentTabIndex == 0 ? FontWeight.bold : FontWeight.normal,
                        color: _currentTabIndex == 0 ? const Color(0xFF0D47A1) : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 48), // Khoảng trống cho nút QR ở giữa

              // Nút 2: Báo cáo sự cố mới
              InkWell(
                onTap: () => setState(() => _currentTabIndex = 1),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_circle_outline,
                      color: _currentTabIndex == 1 ? const Color(0xFF0D47A1) : Colors.grey,
                      size: 24,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Báo Cáo Mới',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: _currentTabIndex == 1 ? FontWeight.bold : FontWeight.normal,
                        color: _currentTabIndex == 1 ? const Color(0xFF0D47A1) : Colors.grey,
                      ),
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

  // Giao diện Trang chủ: Danh sách các sự cố đã báo cáo kèm bộ lọc
  Widget _buildHomeScreen(String userName, String userRole, String userUnit) {
    final filteredList = _getFilteredIncidents();

    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Card Thông tin Người dùng
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: const Color(0xFF0D47A1),
                      child: Icon(
                        userRole == 'Giảng viên' ? Icons.school : Icons.person,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(userName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text('Vai trò: $userRole • $userUnit', style: TextStyle(color: Colors.grey[700], fontSize: 12.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // TIÊU ĐỀ 3 MÀU TVU & BỘ LỌC TRẠNG THÁI
            TvuSectionHeader(
              title: 'Sự cố đã báo cáo',
              padding: const EdgeInsets.only(bottom: 4),
              trailing: Text(
                '${filteredList.length}/${_incidents.length} phiếu',
                style: TextStyle(color: Colors.grey[600], fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),

            // THANH FILTER CHIPS: Tất cả, Chờ tiếp nhận, Đã phân công, Đang xử lý, Hoàn thành
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('Tất cả', 'all', _incidents.length),
                  _buildFilterChip('Chờ tiếp nhận', 'Chờ tiếp nhận', _incidents.where((i) => i['trang_thai'] == 'Chờ tiếp nhận').length),
                  _buildFilterChip('Đã phân công', 'Đã phân công', _incidents.where((i) => i['ktv_info'] != null).length),
                  _buildFilterChip('Đang xử lý', 'Đang xử lý', _incidents.where((i) => i['trang_thai'] == 'Đang xử lý').length),
                  _buildFilterChip('Hoàn thành', 'Hoàn thành', _incidents.where((i) => i['trang_thai'] == 'Hoàn thành').length),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // KHU VỰC BỘ LỌC TÌM KIẾM SỐ PHÒNG, KHU VÀ TÒA NHÀ
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. THANH TÌM KIẾM SỐ PHÒNG, MÃ PHIẾU, MÔ TẢ
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Tìm theo số phòng (VD: B21.102, 102...), mã phiếu, mô tả...',
                      hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
                      prefixIcon: const Icon(Icons.search, size: 20, color: Color(0xFF0D47A1)),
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
                        borderSide: const BorderSide(color: Color(0xFF0D47A1), width: 1.5),
                      ),
                      isDense: true,
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                  const SizedBox(height: 6),

                  // 2. HÀNG KHUÔN VIÊN
                  _buildFilterRow(
                    icon: '🏛️',
                    title: 'Khu',
                    badgeColor: Colors.indigo.shade50,
                    badgeTextColor: const Color(0xFF0D47A1),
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

                  // 3. HÀNG TÒA NHÀ (CHỈ HIỂN THỊ CÁC TÒA THUỘC KHU ĐÃ CHỌN)
                  _buildFilterRow(
                    icon: '🏢',
                    title: 'Tòa',
                    badgeColor: Colors.blue.shade50,
                    badgeTextColor: const Color(0xFF0D47A1),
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

            const SizedBox(height: 12),

            if (_isLoading)
              const Center(child: Padding(padding: EdgeInsets.all(40.0), child: CircularProgressIndicator()))
            else if (filteredList.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  children: [
                    Icon(Icons.assignment_outlined, size: 50, color: Colors.grey[400]),
                    const SizedBox(height: 10),
                    Text(
                      _selectedFilter == 'all'
                          ? 'Bạn chưa gửi báo cáo sự cố nào'
                          : 'Không có sự cố nào ở trạng thái "$_selectedFilter"',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D47A1),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.qr_code_scanner, size: 18),
                      label: const Text('Quét QR Báo Cáo Ngay'),
                      onPressed: _openQrScannerAndCreateReport,
                    ),
                  ],
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredList.length,
                itemBuilder: (context, index) {
                  final item = filteredList[index];
                  final status = item['trang_thai'] ?? 'Chờ tiếp nhận';
                  final room = item['phong_hoc'];
                  String roomText;
                  if (room != null) {
                    final soPhong = room['so_phong_day_du'] ?? 'B21.${room['so_phong']}';
                    var khu = (room['ten_khu'] ?? 'Tòa B').toString();
                    if (khu.startsWith('Khu ')) khu = khu.replaceFirst('Khu ', 'Tòa ');
                    roomText = 'Phòng $soPhong ($khu)';
                  } else {
                    roomText = 'Phòng #${item['ma_phong_hoc']}';
                  }
                  final dateText = item['ngay_gui_bao_cao'] ?? '';
                  final imagesList = (item['hinh_anh_list'] as List<dynamic>?) ?? [];

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 1.5,
                    child: Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(item['ma_phieu_su_co'] ?? 'Phiếu SC', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _getStatusColor(status).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  status,
                                  style: TextStyle(color: _getStatusColor(status), fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 16),
                          Text(item['mo_ta_hu_hong'] ?? '', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.meeting_room_outlined, size: 16, color: Color(0xFF0D47A1)),
                              const SizedBox(width: 4),
                              Text(roomText, style: const TextStyle(color: Color(0xFF0D47A1), fontSize: 12.5, fontWeight: FontWeight.bold)),
                              if (item['vi_tri_trong_phong'] != null && (item['vi_tri_trong_phong'] as String).isNotEmpty) ...[
                                const SizedBox(width: 8),
                                const Icon(Icons.place_outlined, size: 15, color: Colors.grey),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item['vi_tri_trong_phong'],
                                    style: TextStyle(color: Colors.grey[700], fontSize: 12),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),

                          // Badge danh sách mã thiết bị cụ thể (hỗ trợ hiển thị 1 hoặc nhiều thiết bị)
                          Builder(builder: (_) {
                            final List<dynamic> eqList = (item['thiet_bi_list'] is List && (item['thiet_bi_list'] as List).isNotEmpty)
                                ? (item['thiet_bi_list'] as List)
                                : (item['thiet_bi_info'] is Map ? [item['thiet_bi_info']] : []);
                            if (eqList.isEmpty) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: eqList.map((tb) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.teal.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: Colors.teal.shade200),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.qr_code_2, size: 14, color: Colors.teal.shade800),
                                        const SizedBox(width: 5),
                                        Text(
                                          '[${tb['ma_tai_san']}] ${tb['ten_thiet_bi']}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.teal.shade900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            );
                          }),

                          // Ảnh chụp hiện trường nếu có (hỗ trợ hiển thị nhiều ảnh)
                          if (imagesList.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 70,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: imagesList.length,
                                itemBuilder: (context, imgIdx) {
                                  final raw = imagesList[imgIdx];
                                  final imgUrl = ApiService.formatImageUrl(raw);
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: InkWell(
                                      onTap: () => _showZoomImage(context, imgUrl),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          imgUrl,
                                          height: 70,
                                          width: 70,
                                          fit: BoxFit.cover,
                                          errorBuilder: (c, e, s) => Container(
                                            width: 70,
                                            height: 70,
                                            color: Colors.grey.shade200,
                                            child: const Icon(Icons.image, size: 20, color: Colors.grey),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],

                          // Thông tin KTV phụ trách
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: (item['ktv_info'] != null) ? Colors.blue.shade50 : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: (item['ktv_info'] != null) ? Colors.blue.shade200 : Colors.grey.shade300,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  (item['ktv_info'] != null) ? Icons.engineering : Icons.access_time,
                                  size: 15,
                                  color: (item['ktv_info'] != null) ? Colors.blue.shade800 : Colors.grey.shade600,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    (item['ktv_info'] != null)
                                        ? 'KTV phụ trách: ${item['ktv_info']['ho_va_ten']} • SĐT: ${item['ktv_info']['so_dien_thoai']}'
                                        : 'Đang chờ Ban Quản lý phân công KTV...',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: (item['ktv_info'] != null) ? FontWeight.bold : FontWeight.normal,
                                      color: (item['ktv_info'] != null) ? Colors.blue.shade900 : Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Nút Xem Lịch Sử Báo Cáo & Ngày gửi
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                dateText.isNotEmpty ? 'Ngày gửi: ${dateText.toString().split('T').first}' : '',
                                style: TextStyle(color: Colors.grey[500], fontSize: 11),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF0D47A1),
                                  side: const BorderSide(color: Color(0xFF0D47A1)),
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                ),
                                icon: const Icon(Icons.timeline, size: 16),
                                label: const Text('Xem Lịch Sử Báo Cáo', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                onPressed: () => _showIncidentHistoryModal(item),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 28),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: const TvuFooter(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, String filterKey, int count) {
    final isSelected = _selectedFilter == filterKey;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text('$label ($count)'),
        selected: isSelected,
        onSelected: (val) {
          setState(() {
            _selectedFilter = filterKey;
          });
        },
        selectedColor: const Color(0xFF0D47A1),
        checkmarkColor: Colors.white,
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : Colors.black87,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 12,
        ),
        backgroundColor: Colors.white,
        side: BorderSide(color: isSelected ? const Color(0xFF0D47A1) : Colors.grey.shade300),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      ),
    );
  }

  void _showZoomImage(BuildContext context, String url) {
    if (url.isEmpty) return;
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
                  url,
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
}
