import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/core/app_colors.dart';
import 'package:absensi_app/models/salary_slip.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class SalarySlipListScreen extends StatefulWidget {
  const SalarySlipListScreen({super.key});

  @override
  State<SalarySlipListScreen> createState() => _SalarySlipListScreenState();
}

class _SalarySlipListScreenState extends State<SalarySlipListScreen> {
  bool _isLoading = true;
  List<SalarySlip> _slips = const [];
  _SalarySlipError? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadSlips();
    });
  }

  Future<void> _loadSlips() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final result = await context.read<ApiService>().getSalarySlips();
      if (!mounted) return;

      if (result['success'] != true) {
        setState(() {
          _error = _SalarySlipError.fromResult(result);
          _isLoading = false;
        });
        return;
      }

      final data = result['data'];
      if (data is! List || data.any((item) => item is! SalarySlip)) {
        setState(() {
          _error = const _SalarySlipError(
            message: 'Data slip gaji dari server tidak valid.',
          );
          _isLoading = false;
        });
        return;
      }

      setState(() {
        _slips = data.cast<SalarySlip>();
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _SalarySlipError(message: error.toString());
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.kBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Slip Gaji',
          style: TextStyle(
            color: AppColors.kTextPrimary,
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: AppColors.kBackgroundColor,
        foregroundColor: AppColors.kTextPrimary,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _loadSlips,
        color: AppColors.kPrimaryColor,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const _ScrollableStatePanel(
        title: 'Memuat slip gaji',
        message: 'Mengambil data slip gaji akun kamu...',
        child: CircularProgressIndicator(color: AppColors.kPrimaryColor),
      );
    }

    if (_error != null) {
      return _ScrollableStatePanel(
        title: _error!.title,
        message: _error!.message,
        action: _RetryButton(onPressed: _loadSlips),
        child: Icon(
          _error!.statusCode == 403
              ? Icons.lock_outline_rounded
              : Icons.cloud_off_rounded,
          color: AppColors.kPrimaryColor,
          size: 38,
        ),
      );
    }

    if (_slips.isEmpty) {
      return _ScrollableStatePanel(
        title: 'Belum ada slip gaji',
        message: 'Slip gaji yang sudah diterbitkan akan muncul di sini.',
        action: _RetryButton(
          onPressed: _loadSlips,
          label: 'Muat ulang',
          outlined: true,
        ),
        child: const Icon(
          Icons.receipt_long_rounded,
          color: AppColors.kPrimaryColor,
          size: 42,
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.kPrimaryColor, AppColors.kPrimaryDarker],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppColors.kPrimaryDarker.withValues(alpha: 0.18),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Arsip penghasilan',
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_slips.length} slip tersedia',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontFamily: 'Poppins',
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFFFFD166),
                size: 22,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Riwayat slip',
          style: TextStyle(
            color: AppColors.kTextPrimary,
            fontFamily: 'Poppins',
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        ..._slips.map(_buildSlipCard),
      ],
    );
  }

  Widget _buildSlipCard(SalarySlip slip) {
    final dateFormat = DateFormat('dd MMM yyyy', 'id_ID');
    final period =
        '${dateFormat.format(slip.periodStart)} - ${dateFormat.format(slip.periodEnd)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SalarySlipDetailScreen(slipId: slip.id),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE9EAF2)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF20234A).withValues(alpha: 0.035),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.kPrimaryColor.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: AppColors.kPrimaryColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        period,
                        style: const TextStyle(
                          color: AppColors.kTextPrimary,
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.kTextSecondary,
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1, color: Color(0xFFF0F1F5)),
                ),
                Row(
                  children: [
                    _CategoryBadge(employmentType: slip.employmentType),
                    const Spacer(),
                    const Text(
                      'GAJI BERSIH',
                      style: TextStyle(
                        color: AppColors.kTextSecondary,
                        fontFamily: 'Poppins',
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        _formatRupiah(slip.netSalary),
                        style: const TextStyle(
                          color: AppColors.kPrimaryDarker,
                          fontFamily: 'Poppins',
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${slip.attendanceDays} hari kerja',
                      style: const TextStyle(
                        color: AppColors.kTextSecondary,
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SalarySlipDetailScreen extends StatefulWidget {
  const SalarySlipDetailScreen({super.key, required this.slipId});

  final int slipId;

  @override
  State<SalarySlipDetailScreen> createState() => _SalarySlipDetailScreenState();
}

class _SalarySlipDetailScreenState extends State<SalarySlipDetailScreen> {
  bool _isLoading = true;
  SalarySlip? _slip;
  _SalarySlipError? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadSlip();
    });
  }

  Future<void> _loadSlip() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final result = await context.read<ApiService>().getSalarySlip(
        widget.slipId,
      );
      if (!mounted) return;

      if (result['success'] != true) {
        setState(() {
          _error = _SalarySlipError.fromResult(result);
          _isLoading = false;
        });
        return;
      }

      final data = result['data'];
      if (data is! SalarySlip) {
        setState(() {
          _error = const _SalarySlipError(
            message: 'Data detail slip gaji dari server tidak valid.',
          );
          _isLoading = false;
        });
        return;
      }

      setState(() {
        _slip = data;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _SalarySlipError(message: error.toString());
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final slip = _slip;
    return Scaffold(
      backgroundColor: AppColors.kBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Detail Slip Gaji',
          style: TextStyle(
            color: AppColors.kTextPrimary,
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: AppColors.kBackgroundColor,
        foregroundColor: AppColors.kTextPrimary,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _loadSlip,
        color: AppColors.kPrimaryColor,
        child: _isLoading
            ? const _ScrollableStatePanel(
                title: 'Memuat detail slip',
                message: 'Mengambil rincian penghasilan...',
                child: CircularProgressIndicator(
                  color: AppColors.kPrimaryColor,
                ),
              )
            : _error != null
            ? _ScrollableStatePanel(
                title: _error!.title,
                message: _error!.message,
                action: _RetryButton(onPressed: _loadSlip),
                child: Icon(
                  _error!.statusCode == 403
                      ? Icons.lock_outline_rounded
                      : Icons.cloud_off_rounded,
                  color: AppColors.kPrimaryColor,
                  size: 38,
                ),
              )
            : slip == null
            ? const _ScrollableStatePanel(
                title: 'Slip tidak tersedia',
                message: 'Detail slip gaji tidak dapat ditampilkan.',
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: AppColors.kPrimaryColor,
                  size: 42,
                ),
              )
            : _buildDetail(slip),
      ),
    );
  }

  Widget _buildDetail(SalarySlip slip) {
    final dateFormat = DateFormat('dd MMM yyyy', 'id_ID');
    final period =
        '${dateFormat.format(slip.periodStart)} - ${dateFormat.format(slip.periodEnd)}';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.kPrimaryColor, AppColors.kPrimaryDarker],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: AppColors.kPrimaryDarker.withValues(alpha: 0.18),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      period,
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _CategoryBadge(
                    employmentType: slip.employmentType,
                    light: true,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                _formatRupiah(slip.netSalary),
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'Poppins',
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'GAJI BERSIH',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _SummaryMetric(
                    icon: Icons.event_available_rounded,
                    label: 'Hari kerja',
                    value: '${slip.attendanceDays} hari',
                  ),
                  const SizedBox(width: 18),
                  _SummaryMetric(
                    icon: Icons.more_time_rounded,
                    label: 'Durasi lembur',
                    value: _formatOvertime(slip.overtimeMinutes),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const _SectionHeading(
          title: 'Rincian penghasilan',
          subtitle: 'Nominal sesuai data payroll',
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: _cardDecoration(),
          child: Column(
            children: [
              _SalaryAmountRow(
                label: 'Upah pokok',
                value: slip.baseSalary,
                icon: Icons.account_balance_wallet_outlined,
                color: AppColors.kPrimaryColor,
              ),
              _SalaryAmountRow(
                label: 'Upah lembur',
                value: slip.overtimePay,
                icon: Icons.more_time_rounded,
                color: AppColors.kOrangeColor,
              ),
              _SalaryAmountRow(
                label: 'Potongan telat',
                value: slip.latePenalty,
                icon: Icons.remove_circle_outline_rounded,
                color: AppColors.kErrorColor,
              ),
              _SalaryAmountRow(
                label: 'Penyesuaian',
                value: slip.adjustmentSalary,
                icon: Icons.tune_rounded,
                color: AppColors.kPurpleColor,
              ),
              const Divider(height: 20, color: Color(0xFFF0F1F5)),
              _SalaryAmountRow(
                label: 'Gaji bersih',
                value: slip.netSalary,
                icon: Icons.payments_rounded,
                color: AppColors.kSuccessColor,
                prominent: true,
                showDivider: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Expanded(
              child: _SectionHeading(
                title: 'Rincian harian',
                subtitle: 'Rekap nominal per tanggal',
              ),
            ),
            Text(
              '${slip.dailyBreakdown.length} hari',
              style: const TextStyle(
                color: AppColors.kTextSecondary,
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (slip.dailyBreakdown.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: _cardDecoration(),
            child: const Center(
              child: Text(
                'Belum ada rincian harian pada slip ini.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.kTextSecondary,
                  fontFamily: 'Poppins',
                  fontSize: 12,
                ),
              ),
            ),
          )
        else
          ...slip.dailyBreakdown.map(_buildDailyBreakdown),
      ],
    );
  }

  Widget _buildDailyBreakdown(SalarySlipDailyBreakdown day) {
    final parsedDate = DateTime.tryParse(day.date ?? '');
    final date = parsedDate == null
        ? day.date ?? 'Tanggal tidak tersedia'
        : DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(parsedDate);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  date,
                  style: const TextStyle(
                    color: AppColors.kTextPrimary,
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (day.status?.trim().isNotEmpty == true)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.kPrimaryColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    _capitalize(day.status!),
                    style: const TextStyle(
                      color: AppColors.kPrimaryColor,
                      fontFamily: 'Poppins',
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _DailyAmountLine(label: 'Upah pokok', value: day.baseSalary),
          _DailyAmountLine(label: 'Lembur', value: day.overtimePay),
          _DailyAmountLine(label: 'Potongan telat', value: day.latePenalty),
          _DailyAmountLine(label: 'Penyesuaian', value: day.adjustmentSalary),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: Color(0xFFF0F1F5)),
          ),
          _DailyAmountLine(
            label: 'Gaji bersih harian',
            value: day.finalSalary,
            prominent: true,
          ),
        ],
      ),
    );
  }
}

class _SalarySlipError {
  const _SalarySlipError({this.statusCode, required this.message});

  final int? statusCode;
  final String message;

  String get title => switch (statusCode) {
    401 => 'Sesi login perlu diperbarui',
    403 => 'Akses slip gaji ditolak (403)',
    404 => 'Slip gaji tidak ditemukan (404)',
    _ => 'Slip gaji belum dapat dimuat',
  };

  factory _SalarySlipError.fromResult(Map<String, dynamic> result) {
    final statusCode = result['statusCode'];
    final isNetworkError = result['isNetworkError'] == true;
    final message = statusCode == 401
        ? 'Silakan masuk kembali untuk melihat slip gaji.'
        : statusCode == 403
        ? 'Akun ini belum memiliki akses ke slip gaji.'
        : statusCode == 404
        ? 'Slip gaji yang diminta tidak tersedia.'
        : isNetworkError
        ? 'Periksa koneksi internet lalu coba lagi.'
        : result['message']?.toString().trim().isNotEmpty == true
        ? result['message'].toString()
        : 'Terjadi kesalahan saat mengambil data slip gaji.';

    return _SalarySlipError(
      statusCode: statusCode is int ? statusCode : null,
      message: message,
    );
  }
}

class _ScrollableStatePanel extends StatelessWidget {
  const _ScrollableStatePanel({
    required this.child,
    required this.title,
    required this.message,
    this.action,
  });

  final Widget child;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 30),
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.16),
        Center(
          child: Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: AppColors.kPrimaryColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Center(child: child),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.kTextPrimary,
            fontFamily: 'Poppins',
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.kTextSecondary,
            fontFamily: 'Poppins',
            fontSize: 12,
            height: 1.5,
          ),
        ),
        if (action != null) ...[
          const SizedBox(height: 20),
          Center(child: action!),
        ],
      ],
    );
  }
}

class _RetryButton extends StatelessWidget {
  const _RetryButton({
    required this.onPressed,
    this.label = 'Coba lagi',
    this.outlined = false,
  });

  final VoidCallback onPressed;
  final String label;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    if (outlined) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.refresh_rounded, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.kPrimaryColor,
          side: const BorderSide(color: AppColors.kPrimaryColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      );
    }

    return FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.refresh_rounded, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.kPrimaryColor,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.employmentType, this.light = false});

  final String employmentType;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final normalized = employmentType.trim().toLowerCase();
    final label = normalized == 'freelance'
        ? 'Freelance'
        : normalized == 'borongan'
        ? 'Borongan'
        : _capitalize(employmentType);
    final foreground = light ? Colors.white : AppColors.kPrimaryColor;
    final background = light
        ? Colors.white.withValues(alpha: 0.16)
        : AppColors.kPrimaryColor.withValues(alpha: 0.08);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontFamily: 'Poppins',
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.68),
                    fontFamily: 'Poppins',
                    fontSize: 9,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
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

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.kTextPrimary,
            fontFamily: 'Poppins',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.kTextSecondary,
            fontFamily: 'Poppins',
            fontSize: 10,
          ),
        ),
      ],
    );
  }
}

class _SalaryAmountRow extends StatelessWidget {
  const _SalaryAmountRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.prominent = false,
    this.showDivider = true,
  });

  final String label;
  final double? value;
  final IconData icon;
  final Color color;
  final bool prominent;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: prominent
                        ? AppColors.kTextPrimary
                        : AppColors.kTextMuted,
                    fontFamily: 'Poppins',
                    fontSize: prominent ? 13 : 11,
                    fontWeight: prominent ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                _formatRupiah(value),
                style: TextStyle(
                  color: prominent
                      ? AppColors.kPrimaryDarker
                      : AppColors.kTextPrimary,
                  fontFamily: 'Poppins',
                  fontSize: prominent ? 15 : 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, color: Color(0xFFF3F4F7)),
      ],
    );
  }
}

class _DailyAmountLine extends StatelessWidget {
  const _DailyAmountLine({
    required this.label,
    required this.value,
    this.prominent = false,
  });

  final String label;
  final double? value;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: prominent
                    ? AppColors.kTextPrimary
                    : AppColors.kTextSecondary,
                fontFamily: 'Poppins',
                fontSize: prominent ? 11 : 10,
                fontWeight: prominent ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            _formatRupiah(value),
            style: TextStyle(
              color: prominent ? AppColors.kPrimaryDarker : AppColors.kTextDark,
              fontFamily: 'Poppins',
              fontSize: prominent ? 12 : 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: const Color(0xFFE9EAF2)),
  boxShadow: [
    BoxShadow(
      color: const Color(0xFF20234A).withValues(alpha: 0.03),
      blurRadius: 14,
      offset: const Offset(0, 5),
    ),
  ],
);

String _formatRupiah(double? amount) {
  if (amount == null) return '—';
  return NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(amount);
}

String _formatOvertime(int minutes) {
  final hours = minutes ~/ 60;
  final remainingMinutes = minutes % 60;
  if (hours == 0) return '$remainingMinutes menit';
  if (remainingMinutes == 0) return '$hours jam';
  return '$hours jam $remainingMinutes menit';
}

String _capitalize(String value) {
  final normalized = value.trim();
  if (normalized.isEmpty) return 'Lainnya';
  return '${normalized[0].toUpperCase()}${normalized.substring(1)}';
}
