import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String _prefHostKey = 'custom_server_host';

  /// Địa chỉ mặc định:
  /// - Web: tự động theo host trình duyệt đang mở
  /// - Android (LDPlayer / Máy thật): IP máy tính hiện tại (192.168.2.29:8000)
  static String get defaultBaseUrl {
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.isNotEmpty) {
        return 'http://$host:8000/api';
      }
      return 'http://localhost:8000/api';
    }
    return 'http://192.168.2.29:8000/api';
  }

  static String get baseUrl => _instance._dio.options.baseUrl;

  /// Định dạng URL hình ảnh từ máy chủ để hiển thị chuẩn xác trên cả Flutter Web và Android/LDPlayer
  static String formatImageUrl(dynamic raw) {
    if (raw == null) return '';
    String url = '';
    if (raw is String) {
      url = raw;
    } else if (raw is Map) {
      url = (raw['duong_dan_anh'] ?? raw['url'] ?? '').toString();
    } else {
      url = raw.toString();
    }
    url = url.trim();
    if (url.isEmpty) return '';

    // Lấy host gốc của server hiện tại (bỏ đuôi /api)
    final serverBase = baseUrl.replaceAll(RegExp(r'/api/?$'), '');

    // Nếu URL chứa localhost hoặc IP máy ảo mặc định 10.0.2.2 hoặc 127.0.0.1
    if (url.startsWith('http://localhost:8000') ||
        url.startsWith('http://127.0.0.1:8000') ||
        url.startsWith('http://10.0.2.2:8000')) {
      final uri = Uri.tryParse(url);
      if (uri != null) {
        return '$serverBase${uri.path}';
      }
    }

    // Nếu URL là đường dẫn tương đối (ví dụ /storage/incidents/... hoặc storage/incidents/...)
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      final cleanPath = url.startsWith('/') ? url : '/$url';
      return '$serverBase$cleanPath';
    }

    return url;
  }

  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  late final Dio _dio;
  String? _token;

  ApiService._internal() {
    _dio = Dio(
      BaseOptions(
        baseUrl: defaultBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Accept': 'application/json',
        },
      ),
    );
  }

  /// Tải địa chỉ Server đã lưu (nếu người dùng cấu hình IP riêng cho điện thoại thật/LDPlayer)
  Future<void> loadSavedServerHost() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedHost = prefs.getString(_prefHostKey);
      if (savedHost != null && savedHost.trim().isNotEmpty) {
        _dio.options.baseUrl = _formatBaseUrl(savedHost.trim());
      } else {
        _dio.options.baseUrl = defaultBaseUrl;
      }
    } catch (_) {}
  }

  Future<void> setCustomServerHost(String host) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = host.trim();
    if (clean.isEmpty) {
      await prefs.remove(_prefHostKey);
      _dio.options.baseUrl = defaultBaseUrl;
    } else {
      await prefs.setString(_prefHostKey, clean);
      _dio.options.baseUrl = _formatBaseUrl(clean);
    }
  }

  String _formatBaseUrl(String host) {
    var h = host.replaceAll(RegExp(r'^https?://'), '').replaceAll(RegExp(r'/+$'), '');
    if (h.endsWith('/api')) {
      return 'http://$h';
    }
    if (!h.contains(':')) {
      h = '$h:8000';
    }
    return 'http://$h/api';
  }

  void setToken(String token) {
    _token = token;
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  void clearToken() {
    _token = null;
    _dio.options.headers.remove('Authorization');
  }

  bool get isAuthenticated => _token != null;

  // 1. Đăng nhập
  Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      final response = await _dio.post(
        '/login',
        data: {'username': username, 'password': password},
      );
      if (response.data['status'] == 'success' && response.data['token'] != null) {
        setToken(response.data['token']);
      }
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data;
      }
      return {'status': 'error', 'message': 'Không thể kết nối đến máy chủ: ${e.message}'};
    }
  }

  // 2. Lấy danh sách phòng học
  Future<List<dynamic>> getRooms({bool all = false}) async {
    try {
      final response = await _dio.get('/rooms', queryParameters: all ? {'all': 1} : null);
      if (response.data['status'] == 'success') {
        return response.data['data'] as List<dynamic>;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // 3. Lấy danh mục loại sự cố
  Future<List<dynamic>> getIncidentTypes() async {
    try {
      final response = await _dio.get('/incident-types');
      if (response.data['status'] == 'success') {
        return response.data['data'] as List<dynamic>;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // 4. Lấy thông tin phòng qua mã QR
  Future<Map<String, dynamic>?> getRoomByQr(String qrCode) async {
    try {
      final code = Uri.encodeComponent(qrCode.trim());
      final response = await _dio.get('/room/$code');
      if (response.data['status'] == 'success') {
        return response.data['data'] as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // 4b. Kiểm tra chi tiết mã QR (Bao gồm cảnh báo phòng tạm ngưng/đã ẩn)
  Future<Map<String, dynamic>> checkRoomQr(String qrCode) async {
    try {
      final code = Uri.encodeComponent(qrCode.trim());
      final response = await _dio.get('/room/$code');
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': e.message ?? 'Lỗi kết nối máy chủ'};
    } catch (e) {
      return {'status': 'error', 'message': e.toString()};
    }
  }

  // 5. Gửi báo cáo sự cố mới (Hỗ trợ tối đa 5 ảnh chụp/chọn & gắn 1 hoặc nhiều mã thiết bị)
  Future<Map<String, dynamic>> createIncident({
    required int roomId,
    required int typeId,
    required String description,
    int? equipmentId,
    List<int>? equipmentIds,
    String? location,
    dynamic imageBytes,
    String? imageName,
    List<dynamic>? imagesBytesList,
    List<String>? imagesNamesList,
  }) async {
    try {
      final List<int> allEqIds = [
        if (equipmentIds != null) ...equipmentIds,
        if (equipmentId != null && (equipmentIds == null || !equipmentIds.contains(equipmentId))) equipmentId,
      ];
      final Map<String, dynamic> map = {
        'ma_phong_hoc': roomId,
        if (allEqIds.isNotEmpty) 'ma_thiet_bi': allEqIds.first,
        if (allEqIds.isNotEmpty) 'ma_thiet_bi_list': allEqIds.join(','),
        'ma_loai_su_co': typeId,
        'mo_ta_hu_hong': description,
        'vi_tri_trong_phong': location ?? '',
      };

      // Đính kèm danh sách nhiều ảnh (tối đa 5 ảnh)
      if (imagesBytesList != null && imagesBytesList.isNotEmpty) {
        for (int i = 0; i < imagesBytesList.length && i < 5; i++) {
          final bytes = imagesBytesList[i];
          final name = (imagesNamesList != null && i < imagesNamesList.length)
              ? imagesNamesList[i]
              : 'incident_img_$i.jpg';
          map['hinh_anh_$i'] = MultipartFile.fromBytes(
            bytes,
            filename: name,
          );
        }
      } else if (imageBytes != null && imageName != null) {
        map['hinh_anh_0'] = MultipartFile.fromBytes(
          imageBytes,
          filename: imageName,
        );
      }

      final formData = FormData.fromMap(map);
      final response = await _dio.post('/incidents', data: formData);
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data;
      }
      return {'status': 'error', 'message': 'Gửi báo cáo thất bại: ${e.message}'};
    }
  }

  // 6. Lấy danh sách sự cố của tôi
  Future<List<dynamic>> getMyIncidents() async {
    try {
      final response = await _dio.get('/my-incidents');
      if (response.data['status'] == 'success') {
        return response.data['data'] as List<dynamic>;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // 7. Lấy tất cả sự cố (Dành cho Admin & Kỹ thuật viên)
  Future<List<dynamic>> getAllIncidents({bool? assignedToMe}) async {
    try {
      final response = await _dio.get(
        '/all-incidents',
        queryParameters: assignedToMe == true ? {'assigned_to_me': 'true'} : null,
      );
      if (response.data['status'] == 'success') {
        return response.data['data'] as List<dynamic>;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // 8. Lấy danh sách nhân viên kỹ thuật
  Future<List<dynamic>> getTechnicians() async {
    try {
      final response = await _dio.get('/technicians');
      if (response.data['status'] == 'success') {
        return response.data['data'] as List<dynamic>;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // 9. Admin phân công sự cố cho KTV
  Future<Map<String, dynamic>> assignTechnician(int incidentId, int technicianId) async {
    try {
      final response = await _dio.post(
        '/incidents/$incidentId/assign',
        data: {'ky_thuat_vien_id': technicianId},
      );
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi phân công: $e'};
    }
  }

  // 10. KTV cập nhật trạng thái sự cố (Kèm danh sách ảnh nghiệm thu tối đa 5 ảnh)
  Future<Map<String, dynamic>> updateIncidentStatus(
    int incidentId,
    String status, {
    String? note,
    dynamic imageBytes,
    String? imageName,
    List<dynamic>? imagesBytesList,
    List<String>? imagesNamesList,
  }) async {
    try {
      final Map<String, dynamic> map = {
        'trang_thai': status,
        'ghi_chu': note ?? 'Cập nhật bởi kỹ thuật viên',
      };

      if (imagesBytesList != null && imagesBytesList.isNotEmpty) {
        for (int i = 0; i < imagesBytesList.length && i < 5; i++) {
          final bytes = imagesBytesList[i];
          final name = (imagesNamesList != null && i < imagesNamesList.length)
              ? imagesNamesList[i]
              : 'proof_resolved_$i.jpg';
          map['hinh_anh_nghiem_thu_$i'] = MultipartFile.fromBytes(
            bytes,
            filename: name,
          );
        }
      } else if (imageBytes != null && imageName != null) {
        map['hinh_anh_nghiem_thu'] = MultipartFile.fromBytes(
          imageBytes,
          filename: imageName,
        );
      }

      final formData = FormData.fromMap(map);
      final response = await _dio.post(
        '/incidents/$incidentId/update-status',
        data: formData,
      );
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi cập nhật: $e'};
    }
  }

  // 11. Thống kê
  Future<Map<String, dynamic>?> getStats() async {
    try {
      final response = await _dio.get('/stats');
      if (response.data['status'] == 'success') {
        return response.data['data'] as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // 12.0 Admin: Lấy danh sách Khu & Thêm Khu
  Future<List<dynamic>> getCampuses() async {
    try {
      final response = await _dio.get('/admin/campuses');
      if (response.data['status'] == 'success') {
        return response.data['data'] as List<dynamic>;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> addCampus({
    required String name,
    required String shortCode,
    String? address,
    String? description,
  }) async {
    try {
      final response = await _dio.post('/admin/campuses', data: {
        'ten_khuon_vien': name,
        'ma_viet_tat': shortCode,
        'dia_chi': address ?? 'Đại học Trà Vinh',
        'mo_ta': description,
      });
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi thêm khu: $e'};
    }
  }

  // 12.1 Admin: Lấy danh sách Tòa & Thêm Tòa
  Future<List<dynamic>> getBuildings() async {
    try {
      final response = await _dio.get('/admin/buildings');
      if (response.data['status'] == 'success') {
        return response.data['data'] as List<dynamic>;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>> addBuilding({
    required String buildingCode,
    required int campusId,
    String? buildingName,
    int floorCount = 4,
  }) async {
    try {
      final response = await _dio.post('/admin/buildings', data: {
        'ma_toa': buildingCode.toUpperCase(),
        'ma_khuon_vien': campusId,
        'ten_day_nha': buildingName ?? 'Tòa nhà ${buildingCode.toUpperCase()}',
        'tong_so_tang': floorCount,
      });
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi thêm tòa: $e'};
    }
  }

  // 12.2 Admin: Thêm phòng học & Sinh mã QR định danh
  Future<Map<String, dynamic>> addRoom({
    required String roomNumber,
    int? floor,
    int? buildingId,
    String? buildingCode,
    int? campusId,
    String roomType = 'Lý thuyết',
    int acCount = 2,
    int fanCount = 2,
    int tvCount = 1,
    int hdmiCount = 1,
    int boardCount = 1,
    int studentDeskCount = 20,
    int teacherDeskCount = 1,
    int computerCount = 0,
    int keyboardCount = 0,
    int cpuCount = 0,
    int mouseCount = 0,
  }) async {
    try {
      final response = await _dio.post('/admin/rooms', data: {
        'so_phong': roomNumber,
        'tang_so': floor,
        if (buildingId != null) 'ma_day_nha': buildingId,
        if (buildingCode != null) 'ma_toa': buildingCode,
        if (campusId != null) 'ma_khuon_vien': campusId,
        'loai_phong': roomType,
        'so_may_lanh': acCount,
        'so_quat': fanCount,
        'so_tivi': tvCount,
        'so_cong_hdmi': hdmiCount,
        'so_bang_viet': boardCount,
        'so_ban_sinh_vien': studentDeskCount,
        'so_ban_giao_vien': teacherDeskCount,
        'so_may_tinh': computerCount,
        'so_ban_phim': keyboardCount,
        'so_cpu': cpuCount,
        'so_chuot': mouseCount,
      });
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi thêm phòng: $e'};
    }
  }

  // 12.3 Admin: Xóa phòng học
  Future<Map<String, dynamic>> deleteRoom(int roomId) async {
    try {
      final response = await _dio.delete('/admin/rooms/$roomId');
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi xóa phòng: $e'};
    }
  }

  // 13. Admin: Thêm / Cập nhật thiết bị cho phòng học
  Future<Map<String, dynamic>> updateRoomEquipments(
    int roomId, {
    required int acCount,
    required int fanCount,
    required int tvCount,
    int hdmiCount = 1,
    int boardCount = 1,
    int studentDeskCount = 20,
    int teacherDeskCount = 1,
    int computerCount = 0,
    int keyboardCount = 0,
    int cpuCount = 0,
    int mouseCount = 0,
  }) async {
    try {
      final response = await _dio.post('/admin/rooms/$roomId/equipments', data: {
        'so_may_lanh': acCount,
        'so_quat': fanCount,
        'so_tivi': tvCount,
        'so_cong_hdmi': hdmiCount,
        'so_bang_viet': boardCount,
        'so_ban_sinh_vien': studentDeskCount,
        'so_ban_giao_vien': teacherDeskCount,
        'so_may_tinh': computerCount,
        'so_ban_phim': keyboardCount,
        'so_cpu': cpuCount,
        'so_chuot': mouseCount,
      });
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi cập nhật thiết bị: $e'};
    }
  }

  // 14. Admin: Thêm người dùng (Giảng viên, Sinh viên, Kỹ thuật viên)
  Future<Map<String, dynamic>> addUser({
    required String username,
    required String fullName,
    required String role,
    String? phone,
    String? unitOrClass,
    String? password,
  }) async {
    try {
      final response = await _dio.post('/admin/users', data: {
        'ten_dang_nhap': username,
        'ho_va_ten': fullName,
        'vai_tro': role,
        'so_dien_thoai': phone ?? '0987654321',
        'lop_hoac_don_vi': unitOrClass ?? 'TVU',
        'mat_khau': password ?? '123456',
      });
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi thêm người dùng: $e'};
    }
  }

  // 14b. Admin: Bật / Tắt trạng thái hoạt động của phòng (Ẩn phòng không còn sử dụng)
  Future<Map<String, dynamic>> toggleRoomStatus(int roomId, {int? status}) async {
    try {
      final data = <String, dynamic>{};
      if (status != null) {
        data['dang_su_dung'] = status;
      }
      final response = await _dio.post('/admin/rooms/$roomId/toggle-status', data: data);
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Lỗi kết nối: ${e.message}'};
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi hệ thống: $e'};
    }
  }

  // 14c. Admin: Lấy danh sách toàn bộ người dùng
  Future<List<dynamic>> getUsers({String? role, String? search}) async {
    try {
      final query = <String, dynamic>{};
      if (role != null && role != 'Tất cả') query['vai_tro'] = role;
      if (search != null && search.isNotEmpty) query['search'] = search;
      final response = await _dio.get('/admin/users', queryParameters: query);
      if (response.data['status'] == 'success') {
        return response.data['data'] as List<dynamic>;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // 14d. Admin: Cập nhật thông tin tài khoản
  Future<Map<String, dynamic>> updateUser(
    int userId, {
    required String fullName,
    required String role,
    String? email,
    String? phone,
    String? unitOrClass,
    int? isActive,
    String? newPassword,
  }) async {
    try {
      final data = <String, dynamic>{
        'ho_va_ten': fullName,
        'vai_tro': role,
      };
      if (email != null) data['email_tvu'] = email;
      if (phone != null) data['so_dien_thoai'] = phone;
      if (unitOrClass != null) data['lop_hoac_don_vi'] = unitOrClass;
      if (isActive != null) data['dang_hoat_dong'] = isActive;
      if (newPassword != null && newPassword.isNotEmpty) {
        data['mat_khau_moi'] = newPassword;
      }

      final response = await _dio.put('/admin/users/$userId', data: data);
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi cập nhật người dùng: $e'};
    }
  }

  // 14e. Admin: Đặt lại mật khẩu tài khoản
  Future<Map<String, dynamic>> resetUserPassword(int userId, {String? newPassword}) async {
    try {
      final response = await _dio.post('/admin/users/$userId/reset-password', data: {
        'mat_khau_moi': newPassword ?? '123456',
      });
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi đặt lại mật khẩu: $e'};
    }
  }

  // 14f. Admin: Xóa tài khoản người dùng
  Future<Map<String, dynamic>> deleteUser(int userId) async {
    try {
      final response = await _dio.delete('/admin/users/$userId');
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi xóa người dùng: $e'};
    }
  }

  // 14g. Cá nhân: Cập nhật ảnh đại diện (Avatar)
  Future<Map<String, dynamic>> updateAvatar(XFile image) async {
    try {
      final bytes = await image.readAsBytes();
      final formData = FormData.fromMap({
        'avatar': MultipartFile.fromBytes(
          bytes,
          filename: image.name.isNotEmpty ? image.name : 'avatar.jpg',
        ),
      });
      final response = await _dio.post('/profile/avatar', data: formData);
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Lỗi tải ảnh đại diện: ${e.message}'};
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi tải ảnh đại diện: $e'};
    }
  }

  // 14h. Cá nhân: Tự đổi mật khẩu
  Future<Map<String, dynamic>> changePassword(String oldPassword, String newPassword) async {
    try {
      final response = await _dio.post('/profile/change-password', data: {
        'old_password': oldPassword,
        'new_password': newPassword,
      });
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Lỗi đổi mật khẩu: ${e.message}'};
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi đổi mật khẩu: $e'};
    }
  }

  // 14i. Vòng đời & Bảo trì thiết bị theo phòng / theo mã QR thiết bị
  Future<Map<String, dynamic>> getEquipmentByQr(String code) async {
    try {
      final encoded = Uri.encodeComponent(code.trim());
      final response = await _dio.get('/equipment/qr/$encoded');
      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Phản hồi máy chủ không hợp lệ'};
    } on DioException catch (e) {
      final msg = (e.response?.data is Map) ? (e.response?.data['message']?.toString() ?? e.message) : e.message;
      return {'status': 'error', 'message': msg ?? 'Không tìm thấy thiết bị'};
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi tra cứu thiết bị: $e'};
    }
  }

  Future<Map<String, dynamic>> getRoomEquipments(int roomId) async {
    try {
      final response = await _dio.get('/rooms/$roomId/equipments');
      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Phản hồi máy chủ không hợp lệ'};
    } on DioException catch (e) {
      final msg = (e.response?.data is Map) ? (e.response?.data['message']?.toString() ?? e.message) : e.message;
      return {'status': 'error', 'message': 'Lỗi tải thiết bị: ${msg ?? 'Không thể kết nối máy chủ'}'};
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi tải thiết bị: $e'};
    }
  }

  Future<Map<String, dynamic>> addEquipment(Map<String, dynamic> data) async {
    try {
      final response = await _dio.post('/equipments', data: data);
      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Phản hồi máy chủ không hợp lệ'};
    } on DioException catch (e) {
      final msg = (e.response?.data is Map) ? (e.response?.data['message']?.toString() ?? e.message) : e.message;
      return {'status': 'error', 'message': 'Lỗi thêm thiết bị: ${msg ?? 'Không thể kết nối máy chủ'}'};
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi thêm thiết bị: $e'};
    }
  }

  Future<Map<String, dynamic>> addEquipmentMaintenance(int equipmentId, Map<String, dynamic> data) async {
    try {
      final response = await _dio.post('/equipments/$equipmentId/maintenance', data: data);
      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Phản hồi máy chủ không hợp lệ'};
    } on DioException catch (e) {
      final msg = (e.response?.data is Map) ? (e.response?.data['message']?.toString() ?? e.message) : e.message;
      return {'status': 'error', 'message': 'Lỗi ghi nhận bảo trì: ${msg ?? 'Không thể kết nối máy chủ'}'};
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi ghi nhận bảo trì: $e'};
    }
  }

  Future<List<dynamic>> getMaintenanceDue() async {
    try {
      final response = await _dio.get('/equipments/maintenance-due');
      if (response.data['status'] == 'success') {
        return response.data['data'] as List<dynamic>;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  // 14j. Admin: Sửa, Ẩn/Hiện, Xóa Khuôn viên & Tòa nhà
  Future<Map<String, dynamic>> updateCampus(int id, Map<String, dynamic> data) async {
    try {
      final response = await _dio.put('/admin/campuses/$id', data: data);
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Lỗi cập nhật khu: ${e.message}'};
    }
  }

  Future<Map<String, dynamic>> toggleCampusStatus(int id) async {
    try {
      final response = await _dio.post('/admin/campuses/$id/toggle-status');
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi đổi trạng thái khu: $e'};
    }
  }

  Future<Map<String, dynamic>> deleteCampus(int id) async {
    try {
      final response = await _dio.delete('/admin/campuses/$id');
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Lỗi xóa khu: ${e.message}'};
    }
  }

  Future<Map<String, dynamic>> updateBuilding(int id, Map<String, dynamic> data) async {
    try {
      final response = await _dio.put('/admin/buildings/$id', data: data);
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Lỗi cập nhật tòa: ${e.message}'};
    }
  }

  Future<Map<String, dynamic>> toggleBuildingStatus(int id) async {
    try {
      final response = await _dio.post('/admin/buildings/$id/toggle-status');
      return response.data;
    } catch (e) {
      return {'status': 'error', 'message': 'Lỗi đổi trạng thái tòa: $e'};
    }
  }

  Future<Map<String, dynamic>> deleteBuilding(int id) async {
    try {
      final response = await _dio.delete('/admin/buildings/$id');
      return response.data;
    } on DioException catch (e) {
      if (e.response != null && e.response?.data is Map<String, dynamic>) {
        return e.response!.data as Map<String, dynamic>;
      }
      return {'status': 'error', 'message': 'Lỗi xóa tòa: ${e.message}'};
    }
  }

  // 15. Đăng xuất
  Future<void> logout() async {
    try {
      await _dio.post('/logout');
    } catch (_) {}
    clearToken();
  }
}
