import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/tvu_chrome.dart';
import 'teacher_student_screen.dart';
import 'technician_screen.dart';
import 'admin_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final ApiService _apiService = ApiService();
  bool _isLoading = false;
  bool _obscurePassword = true;

  void _handleLogin() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập đầy đủ thông tin!')),
      );
      return;
    }

    setState(() { _isLoading = true; });

    try {
      final result = await _apiService.login(username, password);

      if (!mounted) return;
      setState(() { _isLoading = false; });

      if (result['status'] == 'success') {
        final user = result['user'];
        final role = user['vai_tro'] ?? 'Sinh viên';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Xin chào: ${user['ho_va_ten']} ($role)'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );

        Widget targetScreen;
        if (role == 'Admin' || role == 'Quản trị viên') {
          targetScreen = AdminScreen(user: user);
        } else if (role == 'Kỹ thuật viên' || role == 'Nhân viên') {
          targetScreen = TechnicianScreen(user: user);
        } else {
          targetScreen = TeacherStudentScreen(user: user);
        }

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => targetScreen),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Đăng nhập thất bại'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() { _isLoading = false; });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showServerConfigDialog() {
    final hostCtrl = TextEditingController(
      text: ApiService.baseUrl.replaceAll('http://', '').replaceAll('/api', ''),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cấu hình máy chủ API'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Chọn nhanh hoặc nhập địa chỉ máy tính:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ActionChip(
                  label: const Text('192.168.2.29:8000 (Khuyên dùng cho LDPlayer)'),
                  onPressed: () => hostCtrl.text = '192.168.2.29:8000',
                ),
                ActionChip(
                  label: const Text('10.0.2.2:8000 (Android Studio)'),
                  onPressed: () => hostCtrl.text = '10.0.2.2:8000',
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: hostCtrl,
              decoration: const InputDecoration(
                labelText: 'Địa chỉ IP:Port máy chủ',
                hintText: '192.168.2.29:8000',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await _apiService.setCustomServerHost('');
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Đã đặt lại mặc định: ${ApiService.baseUrl}')),
                );
              }
            },
            child: const Text('Mặc định'),
          ),
          ElevatedButton(
            onPressed: () async {
              await _apiService.setCustomServerHost(hostCtrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Đã lưu máy chủ: ${ApiService.baseUrl}')),
                );
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TvuColors.surfaceBg,
      body: Column(
        children: [
          // Header thương hiệu Trường Đại học Trà Vinh
          const TvuHeader(
            portalSubtitle: 'Cổng Đăng Nhập Hệ Thống Quản Lý Cơ Sở Vật Chất',
          ),

          // Thân trang có thể cuộn kèm Footer ở cuối trang
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: Card(
                                elevation: 6,
                                shadowColor: TvuColors.navy.withValues(alpha: 0.14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                  side: BorderSide(color: TvuColors.navy.withValues(alpha: 0.12)),
                                ),
                                color: Colors.white,
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const TvuTriColorBar(height: 4),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(26, 26, 26, 24),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          Center(
                                            child: Image.asset(
                                              'assets/images/tvu_logo_banner.png',
                                              height: 54,
                                              fit: BoxFit.contain,
                                              errorBuilder: (_, _, _) => const Icon(
                                                Icons.school,
                                                size: 64,
                                                color: TvuColors.navy,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 18),
                                          const TvuSectionHeader(
                                            title: 'Đăng nhập hệ thống',
                                            padding: EdgeInsets.zero,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Sử dụng tài khoản Quản trị viên, Kỹ thuật viên, Giảng viên hoặc Sinh viên TVU.',
                                            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                                          ),
                                          const SizedBox(height: 22),
                                          TextField(
                                            controller: _usernameController,
                                            textInputAction: TextInputAction.next,
                                            decoration: InputDecoration(
                                              labelText: 'Mã SV / Email / Tên đăng nhập',
                                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                              prefixIcon: const Icon(Icons.person_outline, color: TvuColors.navy),
                                              filled: true,
                                              fillColor: const Color(0xFFF8FAFC),
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          TextField(
                                            controller: _passwordController,
                                            obscureText: _obscurePassword,
                                            textInputAction: TextInputAction.done,
                                            onSubmitted: (_) => _handleLogin(),
                                            decoration: InputDecoration(
                                              labelText: 'Mật khẩu',
                                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                              prefixIcon: const Icon(Icons.lock_outline, color: TvuColors.navy),
                                              suffixIcon: IconButton(
                                                icon: Icon(
                                                  _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                                  color: Colors.grey.shade600,
                                                ),
                                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                              ),
                                              filled: true,
                                              fillColor: const Color(0xFFF8FAFC),
                                            ),
                                          ),
                                          const SizedBox(height: 24),
                                          SizedBox(
                                            height: 48,
                                            child: ElevatedButton.icon(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: TvuColors.navy,
                                                foregroundColor: Colors.white,
                                                elevation: 2,
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                              ),
                                              onPressed: _isLoading ? null : _handleLogin,
                                              icon: _isLoading
                                                  ? const SizedBox(
                                                      width: 18,
                                                      height: 18,
                                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                                    )
                                                  : const Icon(Icons.login_rounded, size: 20),
                                              label: Text(
                                                _isLoading ? 'ĐANG ĐĂNG NHẬP...' : 'ĐĂNG NHẬP',
                                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 0.6),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Footer chuẩn Trường Đại học Trà Vinh
                        const TvuFooter(),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}