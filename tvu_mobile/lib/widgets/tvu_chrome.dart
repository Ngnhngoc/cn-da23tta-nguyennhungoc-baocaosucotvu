import 'package:flutter/material.dart';

/// Bảng màu thương hiệu chuẩn Đại học Trà Vinh (TVU)
class TvuColors {
  static const Color navy = Color(0xFF0B3D91);
  static const Color navyDark = Color(0xFF072863);
  static const Color navyDeep = Color(0xFF051C47);
  static const Color yellow = Color(0xFFFFD600);
  static const Color green = Color(0xFF1B8A3D);
  static const Color techGreen = Color(0xFF1B5E20);
  static const Color surfaceBg = Color(0xFFF3F6FB);
}

/// Dải kẻ mảnh 3 màu đặc trưng TVU (Vàng - Xanh lá - Xanh dương)
class TvuTriColorBar extends StatelessWidget {
  final double height;
  const TvuTriColorBar({super.key, this.height = 3});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Row(
        children: [
          Expanded(flex: 2, child: Container(color: TvuColors.yellow)),
          Expanded(flex: 3, child: Container(color: TvuColors.green)),
          Expanded(flex: 5, child: Container(color: TvuColors.navy)),
        ],
      ),
    );
  }
}

/// Tiêu đề mục theo mẫu thiết kế TVU: thanh pill dọc 3 màu (Vàng-Xanh lá-Xanh dương)
/// + chữ đậm xanh navy + đường kẻ ngang mờ dần sang phải.
class TvuSectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const TvuSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.symmetric(vertical: 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          // Thanh dọc bo tròn 3 màu nhận diện TVU
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              width: 5,
              height: 22,
              child: Column(
                children: [
                  Expanded(child: Container(color: TvuColors.yellow)),
                  Expanded(child: Container(color: TvuColors.green)),
                  Expanded(child: Container(color: TvuColors.navy)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 9),
          Text(
            title,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: TvuColors.navy,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    TvuColors.navy,
                    TvuColors.navy.withValues(alpha: 0.35),
                    TvuColors.navy.withValues(alpha: 0.04),
                  ],
                ),
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Một mục điều hướng trên thanh Navigation ngang (Desktop / Web)
class TvuNavItem {
  final String label;
  final IconData icon;
  final int badgeCount;
  final VoidCallback? customAction;

  const TvuNavItem({
    required this.label,
    required this.icon,
    this.badgeCount = 0,
    this.customAction,
  });
}

/// Header 3 tầng chuẩn cổng thông tin Đại học Trà Vinh:
/// 1) Top Utility Bar (xanh navy đậm)
/// 2) Main White Brand Bar (Logo 20 năm TVU + Tên hệ thống + User/Avatar/Làm mới/Đăng xuất)
/// 3) Navigation Strip xanh navy (hiển thị trên màn hình rộng >= 760px)
class TvuHeader extends StatelessWidget {
  final String portalSubtitle;
  final Map<String, dynamic>? user;
  final List<TvuNavItem> navItems;
  final int currentNavIndex;
  final ValueChanged<int>? onNavSelected;
  final VoidCallback? onProfileTap;
  final VoidCallback? onRefresh;
  final VoidCallback? onLogout;
  final Widget? extraAction;
  final Color primaryColor;

  const TvuHeader({
    super.key,
    required this.portalSubtitle,
    this.user,
    this.navItems = const [],
    this.currentNavIndex = 0,
    this.onNavSelected,
    this.onProfileTap,
    this.onRefresh,
    this.onLogout,
    this.extraAction,
    this.primaryColor = TvuColors.navy,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final bool isDesktop = width >= 760;
    final bool isMedium = width >= 540;

    final userName = (user?['ho_va_ten'] ?? '').toString().trim();
    final userRole = (user?['vai_tro'] ?? '').toString().trim();
    final avatarUrl = (user?['avatar'] ?? '').toString().trim();

    return Material(
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      color: Colors.white,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. TOP UTILITY BAR (giống thanh trên cùng màu xanh navy của Cổng TVU)
            Container(
              width: double.infinity,
              color: primaryColor,
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24 : 12,
                vertical: 6,
              ),
              child: Row(
                children: [
                  const Icon(Icons.phone_in_talk, color: TvuColors.yellow, size: 13),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isMedium
                          ? '0294 3855 246 • Hệ thống Báo cáo Sự cố Cơ sở Vật chất — Trường Đại học Trà Vinh'
                          : '0294 3855 246 • Báo cáo Sự cố CSVC TVU',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isDesktop) ...[
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: TvuColors.yellow.withValues(alpha: 0.6), width: 0.8),
                      ),
                      child: const Text(
                        '20 NĂM TVU (2006 - 2026)',
                        style: TextStyle(
                          color: TvuColors.yellow,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Text(
                      'Khu I & Khu II  •  Hỗ trợ 24/7',
                      style: TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ],
              ),
            ),

            // 2. MAIN WHITE BRAND HEADER (Logo TVU + Tên cổng + Thông tin tài khoản & Đăng xuất)
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24 : 12,
                vertical: isDesktop ? 10 : 8,
              ),
              child: Row(
                children: [
                  // Logo chính thức Đại học Trà Vinh
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/images/tvu_logo_banner.png',
                          height: isDesktop ? 44 : 32,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: primaryColor,
                                child: const Text(
                                  'TVU',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'ĐẠI HỌC TRÀ VINH',
                                style: TextStyle(color: primaryColor, fontWeight: FontWeight.w900, fontSize: 15),
                              ),
                            ],
                          ),
                        ),
                        if (isDesktop) ...[
                          Container(
                            height: 32,
                            width: 1.2,
                            margin: const EdgeInsets.symmetric(horizontal: 14),
                            color: Colors.grey.shade300,
                          ),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'BÁO CÁO SỰ CỐ CƠ SỞ VẬT CHẤT',
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    letterSpacing: 0.3,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  portalSubtitle,
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  // Cụm thao tác bên phải (Avatar + Tên vai trò + Làm mới + Đăng xuất)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (extraAction != null) ...[
                        extraAction!,
                        const SizedBox(width: 6),
                      ],
                      if (user != null) ...[
                        InkWell(
                          onTap: onProfileTap,
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMedium ? 10 : 4,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: primaryColor.withValues(alpha: 0.14),
                                  backgroundImage: avatarUrl.isNotEmpty ? NetworkImage(avatarUrl) : null,
                                  child: avatarUrl.isEmpty
                                      ? Icon(Icons.person, size: 17, color: primaryColor)
                                      : null,
                                ),
                                if (isMedium) ...[
                                  const SizedBox(width: 8),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 185),
                                    child: RichText(
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      text: TextSpan(
                                        children: [
                                          TextSpan(
                                            text: userName.isNotEmpty ? userName : 'Tài khoản',
                                            style: const TextStyle(
                                              color: Color(0xFF0F172A),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                          if (userRole.isNotEmpty)
                                            TextSpan(
                                              text: ' • $userRole',
                                              style: TextStyle(
                                                color: Colors.grey.shade600,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (onRefresh != null) ...[
                        IconButton(
                          icon: Icon(Icons.refresh_rounded, color: primaryColor, size: 21),
                          tooltip: 'Làm mới dữ liệu',
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                            backgroundColor: primaryColor.withValues(alpha: 0.08),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: onRefresh,
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (onLogout != null)
                        isMedium
                            ? ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.logout_rounded, size: 16),
                                label: const Text(
                                  'Đăng xuất',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                ),
                                onPressed: onLogout,
                              )
                            : IconButton(
                                icon: const Icon(Icons.logout_rounded, color: Colors.white, size: 19),
                                tooltip: 'Đăng xuất',
                                visualDensity: VisualDensity.compact,
                                style: IconButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: onLogout,
                              ),
                    ],
                  ),
                ],
              ),
            ),

            // 3. NAVIGATION BAR NGANG MÀU XANH NAVY (Desktop / Web >= 760px)
            if (isDesktop && navItems.isNotEmpty)
              Container(
                width: double.infinity,
                color: primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(navItems.length, (idx) {
                      final item = navItems[idx];
                      final bool isAction = item.customAction != null;
                      final bool isSelected = !isAction && idx == currentNavIndex;

                      return InkWell(
                        onTap: () {
                          if (item.customAction != null) {
                            item.customAction!();
                          } else {
                            onNavSelected?.call(idx);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.14)
                                : (isAction ? TvuColors.yellow.withValues(alpha: 0.14) : Colors.transparent),
                            border: Border(
                              bottom: BorderSide(
                                color: isSelected
                                    ? TvuColors.yellow
                                    : (isAction ? TvuColors.yellow.withValues(alpha: 0.5) : Colors.transparent),
                                width: 3,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                item.icon,
                                size: 16,
                                color: isSelected || isAction ? TvuColors.yellow : Colors.white.withValues(alpha: 0.88),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                item.label.toUpperCase(),
                                style: TextStyle(
                                  color: isSelected || isAction ? Colors.white : Colors.white.withValues(alpha: 0.9),
                                  fontWeight: isSelected || isAction ? FontWeight.w800 : FontWeight.w600,
                                  fontSize: 12.5,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              if (item.badgeCount > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade600,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${item.badgeCount}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),

            // Dải viền 3 màu TVU trang trí dưới cùng header
            const TvuTriColorBar(height: 3),
          ],
        ),
      ),
    );
  }
}

/// Footer chuẩn nhận diện Trường Đại học Trà Vinh (TVU)
class TvuFooter extends StatelessWidget {
  final Color primaryColor;

  const TvuFooter({
    super.key,
    this.primaryColor = TvuColors.navyDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const TvuTriColorBar(height: 3),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [primaryColor, TvuColors.navyDeep],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 780;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1220),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isWide ? 28 : 16,
                      vertical: isWide ? 24 : 18,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 4, child: _buildBrandColumn()),
                              const SizedBox(width: 28),
                              Expanded(flex: 4, child: _buildContactColumn()),
                              const SizedBox(width: 28),
                              Expanded(flex: 3, child: _buildSupportColumn()),
                            ],
                          )
                        else
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildBrandColumn(),
                              const SizedBox(height: 16),
                              _buildContactColumn(),
                              const SizedBox(height: 16),
                              _buildSupportColumn(),
                            ],
                          ),
                        const SizedBox(height: 18),
                        Divider(color: Colors.white.withValues(alpha: 0.16), height: 1),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '© 2026 Trường Đại học Trà Vinh (TVU) — Hệ thống Báo cáo Sự cố Cơ sở Vật chất',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.82),
                                fontSize: 11.5,
                              ),
                            ),
                            Text(
                              'Đồ án Chuyên ngành CNTT • SVTH: Nguyễn Như Ngọc (DA23TTA)',
                              style: TextStyle(
                                color: TvuColors.yellow.withValues(alpha: 0.9),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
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

  Widget _buildBrandColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Image.asset(
            'assets/images/tvu_logo_banner.png',
            height: 40,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Text(
              'ĐẠI HỌC TRÀ VINH (TVU)',
              style: TextStyle(color: TvuColors.navy, fontWeight: FontWeight.w900, fontSize: 15),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Hệ thống tiếp nhận, điều phối xử lý sự cố và theo dõi vòng đời bảo trì thiết bị cơ sở vật chất Trường Đại học Trà Vinh.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.82),
            fontSize: 12,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Devotion • Transparency • Friendliness • Innovation',
          style: TextStyle(
            color: TvuColors.yellow,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }

  Widget _buildContactColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFooterHeading('THÔNG TIN LIÊN HỆ'),
        const SizedBox(height: 10),
        _buildFooterLine(Icons.location_on_outlined, 'Số 126 Nguyễn Thiện Thành, Khóm 4, P.5, TP. Trà Vinh, Tỉnh Trà Vinh'),
        const SizedBox(height: 6),
        _buildFooterLine(Icons.phone_outlined, 'Điện thoại: (0294) 3855 246 — Bộ phận Quản trị CSVC'),
        const SizedBox(height: 6),
        _buildFooterLine(Icons.email_outlined, 'Email: csvc@tvu.edu.vn  •  Website: www.tvu.edu.vn'),
      ],
    );
  }

  Widget _buildSupportColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFooterHeading('TIẾP NHẬN & PHẠM VI'),
        const SizedBox(height: 10),
        _buildFooterLine(Icons.access_time, 'Hành chính: Thứ 2 – Thứ 6 (07:00 – 17:00)'),
        const SizedBox(height: 6),
        _buildFooterLine(Icons.qr_code_scanner, 'Quét mã QR báo sự cố trực tuyến 24/7'),
        const SizedBox(height: 6),
        _buildFooterLine(Icons.apartment_outlined, 'Phạm vi: Khu I, Khu II & Giảng đường TVU'),
      ],
    );
  }

  Widget _buildFooterHeading(String text) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            width: 4,
            height: 15,
            child: Column(
              children: [
                Expanded(child: Container(color: TvuColors.yellow)),
                Expanded(child: Container(color: TvuColors.green)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }

  Widget _buildFooterLine(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: TvuColors.yellow),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.86),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
