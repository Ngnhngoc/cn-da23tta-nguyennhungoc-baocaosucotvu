<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Database\Schema\Blueprint;
use App\Models\PhongHoc;
use Carbon\Carbon;

class EquipmentController extends Controller
{
    private static bool $schemaChecked = false;

    /**
     * Tự động đảm bảo các cột mã QR thiết bị, vị trí lắp đặt và liên kết SU_CO.ma_thiet_bi tồn tại
     */
    public static function ensureEquipmentSchema(): void
    {
        if (self::$schemaChecked) {
            return;
        }
        self::$schemaChecked = true;

        try {
            if (Schema::hasTable('THIET_BI')) {
                if (!Schema::hasColumn('THIET_BI', 'ma_qr_thiet_bi')) {
                    Schema::table('THIET_BI', function (Blueprint $table) {
                        $table->string('ma_qr_thiet_bi', 100)->nullable()->after('ma_tai_san');
                    });
                }
                if (!Schema::hasColumn('THIET_BI', 'vi_tri_lap_dat')) {
                    Schema::table('THIET_BI', function (Blueprint $table) {
                        $table->string('vi_tri_lap_dat', 150)->nullable()->after('loai_thiet_bi');
                    });
                }
            }
            if (Schema::hasTable('SU_CO')) {
                if (!Schema::hasColumn('SU_CO', 'ma_thiet_bi')) {
                    Schema::table('SU_CO', function (Blueprint $table) {
                        $table->integer('ma_thiet_bi')->nullable()->after('ma_phong_hoc');
                    });
                }
                if (!Schema::hasColumn('SU_CO', 'danh_sach_ma_thiet_bi')) {
                    Schema::table('SU_CO', function (Blueprint $table) {
                        $table->text('danh_sach_ma_thiet_bi')->nullable()->after('ma_thiet_bi');
                    });
                }
            }
        } catch (\Throwable $e) {
            // Bỏ qua nếu cột đã tồn tại hoặc lỗi đồng thời
        }
    }

    /**
     * Đảm bảo mỗi thiết bị trong phòng đều có mã tài sản & mã QR riêng biệt.
     * Tất cả thiết bị mới sinh ra mặc định lấy ngày lắp đặt = đúng ngày tạo phòng (hôm nay).
     */
    public static function ensureIndividualEquipmentsForRoom($room, ?string $installDate = null, ?string $actorName = null): void
    {
        if (!$room) {
            return;
        }
        self::ensureEquipmentSchema();

        $roomId = (int) $room->ma_phong_hoc;
        $dayNha = DB::table('DAY_NHA')->where('ma_day_nha', $room->ma_day_nha ?? 0)->first();
        $maToa = strtoupper(trim($dayNha->ma_toa ?? 'B21'));
        $soPhong = strtoupper(trim((string) ($room->so_phong ?? $roomId)));
        $prefix = "TVU-{$maToa}-{$soPhong}";

        // Kiểm tra xem phòng đã có thiết bị dạng cá thể chưa
        $existing = DB::table('THIET_BI')->where('ma_phong_hoc', $roomId)->get();
        $hasIndividual = $existing->contains(function ($eq) use ($prefix) {
            return str_starts_with(strtoupper((string) ($eq->ma_tai_san ?? '')), $prefix . '-');
        });

        if (!$hasIndividual) {
            // Xóa các bản ghi gộp cũ nếu có để thay bằng từng thiết bị có mã riêng
            $groupedIds = $existing->filter(function ($eq) {
                $name = (string) ($eq->ten_thiet_bi ?? '');
                return str_starts_with($name, 'Hệ thống ')
                    || str_starts_with($name, 'Dàn Máy tính')
                    || str_starts_with($name, 'Tivi / Máy chiếu (');
            })->pluck('ma_thiet_bi');

            if ($groupedIds->isNotEmpty()) {
                DB::table('LICH_SU_BAO_TRI')->whereIn('ma_thiet_bi', $groupedIds)->delete();
                DB::table('THIET_BI')->whereIn('ma_thiet_bi', $groupedIds)->delete();
            }

            $baseDate = $installDate ? Carbon::parse($installDate) : Carbon::now();
            $installDateStr = $baseDate->format('Y-m-d');
            $warrantyDateStr = $baseDate->copy()->addYears(2)->format('Y-m-d');
            $installedAtStr = $installDateStr . ' ' . Carbon::now()->format('H:i:s');
            $installer = $actorName ?: 'Ban Quản lý CSVC';

            $itemsToCreate = [];

            $acCount = max(0, (int) ($room->so_may_lanh ?? 0));
            for ($i = 1; $i <= $acCount; $i++) {
                $num = str_pad((string) $i, 2, '0', STR_PAD_LEFT);
                $itemsToCreate[] = [
                    'ma_tai_san'             => "{$prefix}-ML{$num}",
                    'ten_thiet_bi'           => "Máy lạnh số {$num}",
                    'loai_thiet_bi'          => 'Máy lạnh',
                    'vi_tri_lap_dat'         => $i == 1 ? 'Tường bên trái (phía trước)' : 'Tường bên phải (phía sau)',
                    'ngay_lap_dat'           => $installDateStr,
                    'han_bao_hanh'           => $warrantyDateStr,
                    'chu_ky_bao_tri_thang'   => 6,
                    'ngay_bao_tri_gan_nhat'  => $installDateStr,
                    'ngay_bao_tri_tiep_theo' => $baseDate->copy()->addMonths(6)->format('Y-m-d'),
                    'trang_thai'             => 'Hoạt động tốt',
                ];
            }

            $tvCount = max(0, (int) ($room->so_tivi ?? 0));
            for ($i = 1; $i <= $tvCount; $i++) {
                $num = str_pad((string) $i, 2, '0', STR_PAD_LEFT);
                $itemsToCreate[] = [
                    'ma_tai_san'             => "{$prefix}-TV{$num}",
                    'ten_thiet_bi'           => "Tivi / Máy chiếu số {$num}",
                    'loai_thiet_bi'          => 'TV/Máy chiếu',
                    'vi_tri_lap_dat'         => 'Khu vực bục giảng chính',
                    'ngay_lap_dat'           => $installDateStr,
                    'han_bao_hanh'           => $warrantyDateStr,
                    'chu_ky_bao_tri_thang'   => 6,
                    'ngay_bao_tri_gan_nhat'  => $installDateStr,
                    'ngay_bao_tri_tiep_theo' => $baseDate->copy()->addMonths(6)->format('Y-m-d'),
                    'trang_thai'             => 'Hoạt động tốt',
                ];
            }

            $fanCount = min(6, max(0, (int) ($room->so_quat ?? 0)));
            for ($i = 1; $i <= $fanCount; $i++) {
                $num = str_pad((string) $i, 2, '0', STR_PAD_LEFT);
                $itemsToCreate[] = [
                    'ma_tai_san'             => "{$prefix}-Q{$num}",
                    'ten_thiet_bi'           => "Quạt trần / treo tường số {$num}",
                    'loai_thiet_bi'          => 'Quạt',
                    'vi_tri_lap_dat'         => "Dãy quạt vị trí số {$num}",
                    'ngay_lap_dat'           => $installDateStr,
                    'han_bao_hanh'           => $warrantyDateStr,
                    'chu_ky_bao_tri_thang'   => 12,
                    'ngay_bao_tri_gan_nhat'  => $installDateStr,
                    'ngay_bao_tri_tiep_theo' => $baseDate->copy()->addMonths(12)->format('Y-m-d'),
                    'trang_thai'             => 'Hoạt động tốt',
                ];
            }

            $pcCount = min(5, max(0, (int) ($room->so_may_tinh ?? 0)));
            for ($i = 1; $i <= $pcCount; $i++) {
                $num = str_pad((string) $i, 2, '0', STR_PAD_LEFT);
                $itemsToCreate[] = [
                    'ma_tai_san'             => "{$prefix}-PC{$num}",
                    'ten_thiet_bi'           => "Máy tính thực hành số {$num}",
                    'loai_thiet_bi'          => 'Máy tính',
                    'vi_tri_lap_dat'         => "Bàn máy tính số {$num}",
                    'ngay_lap_dat'           => $installDateStr,
                    'han_bao_hanh'           => $warrantyDateStr,
                    'chu_ky_bao_tri_thang'   => 6,
                    'ngay_bao_tri_gan_nhat'  => $installDateStr,
                    'ngay_bao_tri_tiep_theo' => $baseDate->copy()->addMonths(6)->format('Y-m-d'),
                    'trang_thai'             => 'Hoạt động tốt',
                ];
            }

            foreach ($itemsToCreate as $item) {
                $newId = DB::table('THIET_BI')->insertGetId([
                    'ma_phong_hoc'           => $roomId,
                    'ma_tai_san'             => $item['ma_tai_san'],
                    'ma_qr_thiet_bi'         => $item['ma_tai_san'],
                    'ten_thiet_bi'           => $item['ten_thiet_bi'],
                    'loai_thiet_bi'          => $item['loai_thiet_bi'],
                    'vi_tri_lap_dat'         => $item['vi_tri_lap_dat'],
                    'ngay_lap_dat'           => $item['ngay_lap_dat'],
                    'han_bao_hanh'           => $item['han_bao_hanh'],
                    'chu_ky_bao_tri_thang'   => $item['chu_ky_bao_tri_thang'],
                    'ngay_bao_tri_gan_nhat'  => $item['ngay_bao_tri_gan_nhat'],
                    'ngay_bao_tri_tiep_theo' => $item['ngay_bao_tri_tiep_theo'],
                    'trang_thai'             => $item['trang_thai'],
                    'created_at'             => now(),
                    'updated_at'             => now(),
                ]);

                DB::table('LICH_SU_BAO_TRI')->insert([
                    'ma_thiet_bi'     => $newId,
                    'loai_hoat_dong'  => 'Lắp đặt mới',
                    'ngay_thuc_hien'  => $installedAtStr,
                    'nguoi_thuc_hien' => $installer,
                    'noi_dung'        => 'Lắp đặt, dán mã QR định danh ' . $item['ma_tai_san'] . ' cùng ngày khởi tạo phòng.',
                    'chi_phi'         => 0,
                    'ket_qua'         => 'Hoạt động tốt',
                    'created_at'      => now(),
                    'updated_at'      => now(),
                ]);
            }
        }

        // Đảm bảo mọi thiết bị của phòng đều có ma_qr_thiet_bi = ma_tai_san
        DB::table('THIET_BI')
            ->where('ma_phong_hoc', $roomId)
            ->where(function ($q) {
                $q->whereNull('ma_qr_thiet_bi')->orWhere('ma_qr_thiet_bi', '');
            })
            ->update(['ma_qr_thiet_bi' => DB::raw('ma_tai_san')]);
    }

    /**
     * Format 1 thiết bị kèm đầy đủ vòng đời, lịch sử bảo trì và sự cố riêng của thiết bị đó
     */
    public static function formatEquipmentDetail($eq): array
    {
        $now = Carbon::now();
        $history = DB::table('LICH_SU_BAO_TRI')
            ->where('ma_thiet_bi', $eq->ma_thiet_bi)
            ->orderBy('ngay_thuc_hien', 'desc')
            ->get();

        $eqIncidents = collect();
        if (Schema::hasColumn('SU_CO', 'ma_thiet_bi')) {
            $hasListCol = Schema::hasColumn('SU_CO', 'danh_sach_ma_thiet_bi');
            $eqIdInt = (int) $eq->ma_thiet_bi;
            $query = DB::table('SU_CO')->where('ma_phong_hoc', $eq->ma_phong_hoc);
            $eqIncidents = $query
                ->orderBy('ngay_gui_bao_cao', 'desc')
                ->get($hasListCol
                    ? ['ma_su_co_id', 'ma_phieu_su_co', 'ma_thiet_bi', 'danh_sach_ma_thiet_bi', 'mo_ta_hu_hong', 'trang_thai', 'ngay_gui_bao_cao', 'ngay_hoan_thanh']
                    : ['ma_su_co_id', 'ma_phieu_su_co', 'ma_thiet_bi', 'mo_ta_hu_hong', 'trang_thai', 'ngay_gui_bao_cao', 'ngay_hoan_thanh'])
                ->filter(function ($sc) use ($eqIdInt, $hasListCol) {
                    if ((int) ($sc->ma_thiet_bi ?? 0) === $eqIdInt) {
                        return true;
                    }
                    if ($hasListCol && !empty($sc->danh_sach_ma_thiet_bi)) {
                        $decoded = json_decode((string) $sc->danh_sach_ma_thiet_bi, true);
                        if (is_array($decoded)) {
                            return in_array($eqIdInt, array_map('intval', $decoded), true);
                        }
                    }
                    return false;
                })
                ->values();
        }

        $repairCount = $history->whereIn('loai_hoat_dong', ['Sửa chữa sự cố', 'Thay thế linh kiện'])->count();
        $maintenanceCount = $history->where('loai_hoat_dong', 'Bảo trì định kỳ')->count();

        $dueStatus = 'Bình thường';
        $daysUntilDue = null;
        if ($eq->ngay_bao_tri_tiep_theo) {
            $nextDate = Carbon::parse($eq->ngay_bao_tri_tiep_theo);
            $daysUntilDue = $now->diffInDays($nextDate, false);
            if ($daysUntilDue < 0) {
                $dueStatus = 'Quá hạn';
            } elseif ($daysUntilDue <= 30) {
                $dueStatus = 'Sắp đến hạn';
            }
        }

        $ageMonths = $eq->ngay_lap_dat ? Carbon::parse($eq->ngay_lap_dat)->diffInMonths($now) : 0;
        $qrCode = !empty($eq->ma_qr_thiet_bi) ? $eq->ma_qr_thiet_bi : ($eq->ma_tai_san ?? ('TVU-TB-' . $eq->ma_thiet_bi));

        return [
            'ma_thiet_bi'            => $eq->ma_thiet_bi,
            'ma_phong_hoc'           => $eq->ma_phong_hoc,
            'ma_tai_san'             => $eq->ma_tai_san ?? $qrCode,
            'ma_qr_thiet_bi'         => $qrCode,
            'ten_thiet_bi'           => $eq->ten_thiet_bi,
            'loai_thiet_bi'          => $eq->loai_thiet_bi,
            'vi_tri_lap_dat'         => $eq->vi_tri_lap_dat ?? '',
            'ngay_lap_dat'           => $eq->ngay_lap_dat,
            'han_bao_hanh'           => $eq->han_bao_hanh,
            'chu_ky_bao_tri_thang'   => $eq->chu_ky_bao_tri_thang,
            'ngay_bao_tri_gan_nhat'  => $eq->ngay_bao_tri_gan_nhat,
            'ngay_bao_tri_tiep_theo' => $eq->ngay_bao_tri_tiep_theo,
            'trang_thai'             => $eq->trang_thai,
            'ghi_chu'                => $eq->ghi_chu,
            'tuoi_tho_thang'         => $ageMonths,
            'tinh_trang_bao_tri'     => $dueStatus,
            'so_ngay_con_lai'        => $daysUntilDue,
            'so_lan_sua_chua'        => $repairCount,
            'so_lan_bao_tri'         => $maintenanceCount,
            'so_lan_su_co'           => $eqIncidents->count(),
            'lich_su'                => $history,
            'su_co_list'             => $eqIncidents,
        ];
    }

    /**
     * Lấy danh sách thiết bị theo phòng kèm vòng đời & lịch sử bảo trì/sửa chữa của từng mã thiết bị
     */
    public function getRoomEquipments($roomId)
    {
        self::ensureEquipmentSchema();
        $room = DB::table('PHONG_HOC')->where('ma_phong_hoc', $roomId)->first();
        if (!$room) {
            return response()->json(['status' => 'error', 'message' => 'Không tìm thấy phòng học'], 404);
        }

        self::ensureIndividualEquipmentsForRoom($room);

        $equipments = DB::table('THIET_BI')
            ->where('ma_phong_hoc', $roomId)
            ->orderBy('ma_tai_san', 'asc')
            ->get();

        $result = [];
        foreach ($equipments as $eq) {
            $result[] = self::formatEquipmentDetail($eq);
        }

        $roomIncidents = DB::table('SU_CO')
            ->where('ma_phong_hoc', $roomId)
            ->orderBy('ngay_gui_bao_cao', 'desc')
            ->get(['ma_su_co_id', 'ma_phieu_su_co', 'ma_thiet_bi', 'mo_ta_hu_hong', 'trang_thai', 'ngay_gui_bao_cao', 'ngay_hoan_thanh']);

        return response()->json([
            'status' => 'success',
            'data'   => [
                'equipments' => $result,
                'incidents'  => $roomIncidents,
            ]
        ], 200);
    }

    /**
     * Quét mã QR hoặc tra cứu trực tiếp theo mã thiết bị (ma_tai_san / ma_qr_thiet_bi)
     */
    public function getByQr($code)
    {
        self::ensureEquipmentSchema();
        $cleanCode = trim($code);
        if ($cleanCode === '') {
            return response()->json(['status' => 'error', 'message' => 'Mã thiết bị không hợp lệ'], 400);
        }

        $eq = DB::table('THIET_BI')
            ->whereRaw('LOWER(ma_qr_thiet_bi) = ?', [strtolower($cleanCode)])
            ->orWhereRaw('LOWER(ma_tai_san) = ?', [strtolower($cleanCode)])
            ->first();

        if (!$eq) {
            return response()->json([
                'status'  => 'error',
                'message' => "Không tìm thấy thiết bị nào với mã: {$cleanCode}",
            ], 404);
        }

        $room = PhongHoc::with('dayNha.khuonVien')->find($eq->ma_phong_hoc);

        return response()->json([
            'status'    => 'success',
            'equipment' => self::formatEquipmentDetail($eq),
            'room'      => $room,
        ], 200);
    }

    /**
     * Thêm thiết bị mới vào phòng (tự sinh mã tài sản & mã QR riêng theo chuẩn TVU-{TOA}-{PHONG}-{LOAI}{STT})
     */
    public function store(Request $request)
    {
        self::ensureEquipmentSchema();
        $request->validate([
            'ma_phong_hoc'         => 'required|integer',
            'ten_thiet_bi'         => 'required|string|max:150',
            'loai_thiet_bi'        => 'required|string|max:80',
            'chu_ky_bao_tri_thang' => 'nullable|integer|min:1|max:60',
        ]);

        $roomId = (int) $request->input('ma_phong_hoc');
        $room = DB::table('PHONG_HOC')->where('ma_phong_hoc', $roomId)->first();
        $dayNha = $room ? DB::table('DAY_NHA')->where('ma_day_nha', $room->ma_day_nha ?? 0)->first() : null;
        $maToa = strtoupper(trim($dayNha->ma_toa ?? 'B21'));
        $soPhong = strtoupper(trim((string) ($room->so_phong ?? $roomId)));

        $maTaiSan = trim((string) $request->input('ma_tai_san', ''));
        if ($maTaiSan === '') {
            $typeMap = [
                'Máy lạnh'     => 'ML',
                'Quạt'         => 'Q',
                'TV/Máy chiếu' => 'TV',
                'Máy tính'     => 'PC',
                'Bảng'         => 'BG',
            ];
            $typeCode = $typeMap[$request->input('loai_thiet_bi')] ?? 'TB';
            $count = DB::table('THIET_BI')
                ->where('ma_phong_hoc', $roomId)
                ->where('loai_thiet_bi', $request->input('loai_thiet_bi'))
                ->count();
            $stt = str_pad((string) ($count + 1), 2, '0', STR_PAD_LEFT);
            $maTaiSan = "TVU-{$maToa}-{$soPhong}-{$typeCode}{$stt}";
            // Tránh trùng nếu đã tồn tại
            while (DB::table('THIET_BI')->where('ma_tai_san', $maTaiSan)->exists()) {
                $count++;
                $stt = str_pad((string) ($count + 1), 2, '0', STR_PAD_LEFT);
                $maTaiSan = "TVU-{$maToa}-{$soPhong}-{$typeCode}{$stt}";
            }
        } else {
            if (DB::table('THIET_BI')->where('ma_tai_san', $maTaiSan)->exists()) {
                return response()->json([
                    'status'  => 'error',
                    'message' => "Mã thiết bị '{$maTaiSan}' đã tồn tại trong hệ thống. Vui lòng nhập mã khác!",
                ], 422);
            }
        }

        $installDate = $request->input('ngay_lap_dat') ?: Carbon::now()->format('Y-m-d');
        $cycle = (int) $request->input('chu_ky_bao_tri_thang', 6);
        if ($cycle <= 0) {
            $cycle = 6;
        }
        $nextMaint = Carbon::parse($installDate)->addMonths($cycle)->format('Y-m-d');

        $id = DB::table('THIET_BI')->insertGetId([
            'ma_phong_hoc'           => $roomId,
            'ma_tai_san'             => $maTaiSan,
            'ma_qr_thiet_bi'         => $maTaiSan,
            'ten_thiet_bi'           => $request->input('ten_thiet_bi'),
            'loai_thiet_bi'          => $request->input('loai_thiet_bi'),
            'vi_tri_lap_dat'         => $request->input('vi_tri_lap_dat'),
            'ngay_lap_dat'           => $installDate,
            'han_bao_hanh'           => $request->input('han_bao_hanh'),
            'chu_ky_bao_tri_thang'   => $cycle,
            'ngay_bao_tri_gan_nhat'  => $installDate,
            'ngay_bao_tri_tiep_theo' => $nextMaint,
            'trang_thai'             => $request->input('trang_thai', 'Hoạt động tốt'),
            'ghi_chu'                => $request->input('ghi_chu'),
            'created_at'             => now(),
            'updated_at'             => now(),
        ]);

        DB::table('LICH_SU_BAO_TRI')->insert([
            'ma_thiet_bi'     => $id,
            'loai_hoat_dong'  => 'Lắp đặt mới',
            'ngay_thuc_hien'  => $installDate . ' ' . Carbon::now()->format('H:i:s'),
            'nguoi_thuc_hien' => $request->user() ? $request->user()->ho_va_ten : 'Quản trị viên',
            'noi_dung'        => "Lắp đặt thiết bị mới (Mã: {$maTaiSan}) và đưa vào vận hành.",
            'chi_phi'         => 0,
            'ket_qua'         => 'Hoạt động tốt',
            'created_at'      => now(),
            'updated_at'      => now(),
        ]);

        return response()->json([
            'status'  => 'success',
            'message' => "Đã thêm thiết bị mới với mã định danh {$maTaiSan}!",
            'data'    => [
                'ma_thiet_bi'    => $id,
                'ma_tai_san'     => $maTaiSan,
                'ma_qr_thiet_bi' => $maTaiSan,
            ],
        ], 201);
    }

    /**
     * Ghi nhận bảo trì định kỳ hoặc sửa chữa thiết bị
     */
    public function addMaintenance(Request $request, $id)
    {
        self::ensureEquipmentSchema();
        $eq = DB::table('THIET_BI')->where('ma_thiet_bi', $id)->first();
        if (!$eq) {
            return response()->json(['status' => 'error', 'message' => 'Không tìm thấy thiết bị'], 404);
        }

        $request->validate([
            'loai_hoat_dong' => 'required|string',
            'noi_dung'       => 'required|string',
        ]);

        $now = Carbon::now();
        $ngayThucHien = $request->input('ngay_thuc_hien') ?: $now->format('Y-m-d H:i:s');
        $nguoiThucHien = $request->input('nguoi_thuc_hien') ?: ($request->user() ? $request->user()->ho_va_ten : 'Kỹ thuật viên');

        DB::table('LICH_SU_BAO_TRI')->insert([
            'ma_thiet_bi'     => (int) $id,
            'loai_hoat_dong'  => $request->input('loai_hoat_dong'),
            'ngay_thuc_hien'  => $ngayThucHien,
            'nguoi_thuc_hien' => $nguoiThucHien,
            'noi_dung'        => $request->input('noi_dung'),
            'chi_phi'         => (int) round((float) $request->input('chi_phi', 0)),
            'ket_qua'         => $request->input('ket_qua') ?: 'Hoàn thành',
            'created_at'      => now(),
            'updated_at'      => now(),
        ]);

        $newStatus = $request->input('trang_thai_moi') ?: 'Hoạt động tốt';
        $cycle = (int) ($eq->chu_ky_bao_tri_thang ?? 6);
        if ($cycle <= 0) {
            $cycle = 6;
        }
        $dateOnly = Carbon::parse($ngayThucHien)->format('Y-m-d');
        $nextMaint = Carbon::parse($dateOnly)->addMonths($cycle)->format('Y-m-d');

        DB::table('THIET_BI')->where('ma_thiet_bi', (int) $id)->update([
            'ngay_bao_tri_gan_nhat'  => $dateOnly,
            'ngay_bao_tri_tiep_theo' => $nextMaint,
            'trang_thai'             => $newStatus,
            'updated_at'             => now(),
        ]);

        return response()->json([
            'status'  => 'success',
            'message' => 'Đã ghi nhận lịch sử bảo trì / sửa chữa thành công!',
        ], 200);
    }

    /**
     * Lấy danh sách thiết bị cần bảo trì định kỳ (quá hạn hoặc sắp đến hạn trong 30 ngày)
     */
    public function getMaintenanceDue()
    {
        self::ensureEquipmentSchema();

        // Đảm bảo các phòng đang hoạt động đều đã được tách thiết bị cá thể
        $activeRooms = DB::table('PHONG_HOC')->where('dang_su_dung', 1)->get();
        foreach ($activeRooms as $r) {
            self::ensureIndividualEquipmentsForRoom($r);
        }

        $now = Carbon::now();
        $limitDate = $now->copy()->addDays(30)->format('Y-m-d');
        $list = DB::table('THIET_BI')
            ->join('PHONG_HOC', 'THIET_BI.ma_phong_hoc', '=', 'PHONG_HOC.ma_phong_hoc')
            ->leftJoin('DAY_NHA', 'PHONG_HOC.ma_day_nha', '=', 'DAY_NHA.ma_day_nha')
            ->whereDate('THIET_BI.ngay_bao_tri_tiep_theo', '<=', $limitDate)
            ->orderBy('THIET_BI.ngay_bao_tri_tiep_theo', 'asc')
            ->select(
                'THIET_BI.*',
                'PHONG_HOC.so_phong',
                'PHONG_HOC.ma_qr_dinh_danh',
                'DAY_NHA.ma_toa',
                'DAY_NHA.ten_day_nha'
            )
            ->get()
            ->map(function ($item) use ($now) {
                $nextDate = $item->ngay_bao_tri_tiep_theo ? Carbon::parse($item->ngay_bao_tri_tiep_theo) : null;
                $daysUntilDue = $nextDate ? $now->diffInDays($nextDate, false) : null;
                $dueStatus = 'Sắp đến hạn';
                if ($daysUntilDue !== null && $daysUntilDue < 0) {
                    $dueStatus = 'Quá hạn';
                }
                $soPhong = $item->so_phong ?? '';
                $maToa = $item->ma_toa ?? '';
                $soPhongDayDu = ($maToa && !str_contains(strtoupper($soPhong), strtoupper($maToa)))
                    ? ($maToa . '.' . $soPhong)
                    : $soPhong;

                $arr = (array) $item;
                $arr['so_phong_day_du'] = $soPhongDayDu;
                $arr['so_ngay_con_lai'] = $daysUntilDue;
                $arr['tinh_trang_bao_tri'] = $dueStatus;
                return $arr;
            });

        return response()->json([
            'status' => 'success',
            'data'   => $list,
        ], 200);
    }
}
