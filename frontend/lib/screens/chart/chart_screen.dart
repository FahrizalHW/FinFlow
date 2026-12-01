import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_styles.dart';
import '../../models/chart_result.dart';
import '../../state/app_state.dart';
import '../../widgets/load_error_banner.dart';

/// Halaman Chart: HANYA tampilan.
/// Semua angka (total, jumlah transaksi, persentase, pengelompokan per
/// kategori) dihitung backend lewat GET /api/statistik dan hanya ditampilkan
/// di sini.
class ChartScreen extends StatefulWidget {
  const ChartScreen({super.key});

  @override
  State<ChartScreen> createState() => _ChartScreenState();
}

class _ChartScreenState extends State<ChartScreen> {
  static const _tabs = ['Semua', 'Pemasukan', 'Pengeluaran'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppStateScope.of(context).openChart();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    // SEMENTARA: pakai data contoh selama server belum menjawab.
    // Hapus "?? _preview(state.chartTab)" saat backend sudah siap.
    final result =
    state.chartResult ?? _preview(state.chartTab, state.chartMonth);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Chart',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        foregroundColor: AppColors.textPrimary,
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: false,
      ),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 2,
              child: state.isChartLoading
                  ? const LinearProgressIndicator(minHeight: 2)
                  : null,
            ),
            Expanded(child: _buildBody(state, result)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(AppState state, ChartResult? result) {
    final tab = state.chartTab;
    final showIncome = tab != 'Pengeluaran';
    final showExpense = tab != 'Pemasukan';
    final categories = result?.categories ?? const <ChartCategory>[];

    return RefreshIndicator(
      onRefresh: state.loadChart,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          if (state.chartError != null) ...[
            LoadErrorBanner(
              message: state.chartError!,
              onRetry: state.loadChart,
            ),
            const SizedBox(height: 12),
          ],
          Center(
            child: _MonthPill(
              label: result == null ? 'Pilih bulan' : _monthLabel(result.month),
              onTap: result == null ? null : () => _pickMonth(state, result),
            ),
          ),
          const SizedBox(height: 14),
          _TabSwitcher(
            tabs: _tabs,
            selected: tab,
            onSelected: state.setChartTab,
          ),
          const SizedBox(height: 24),
          Center(
            child: _DonutChart(
              categories: categories,
              caption: 'TOTAL ${tab == 'Semua' ? 'TRANSAKSI' : tab.toUpperCase()}',
              totalText: _rp(result?.total ?? 0),
              countText: '${result?.transactionCount ?? 0} transaksi',
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (showIncome)
                _SummaryPill(
                  label: 'Pemasukan',
                  amountText: AppStyles.formatRupiah(
                    result?.totalIncome ?? 0,
                    showSign: true,
                    isIncome: true,
                  ),
                  icon: Icons.arrow_downward_rounded,
                  color: AppColors.income,
                  background: AppColors.incomeBg,
                ),
              if (showIncome && showExpense) const SizedBox(width: 12),
              if (showExpense)
                _SummaryPill(
                  label: 'Pengeluaran',
                  amountText: AppStyles.formatRupiah(
                    result?.totalExpense ?? 0,
                    showSign: true,
                  ),
                  icon: Icons.arrow_upward_rounded,
                  color: const Color(0xFFEA580C),
                  background: const Color(0xFFFFF1EA),
                ),
            ],
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Rincian kategori',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text('${categories.length} kategori', style: AppStyles.caption),
            ],
          ),
          const SizedBox(height: 10),
          if (categories.isEmpty)
            const _EmptyNote('Belum ada transaksi pada bulan ini.')
          else
            for (final c in categories) ...[
              _CategoryCard(category: c),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  // ---------------- Pilih bulan ----------------

  void _pickMonth(AppState state, ChartResult result) {
    final months = result.availableMonths;
    if (months.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.6,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            children: [
              for (final m in months)
                ListTile(
                  title: Text(
                    _monthLabel(m),
                    style: TextStyle(
                      fontWeight:
                          m == result.month ? FontWeight.w700 : FontWeight.w500,
                      color: m == result.month
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                  trailing: m == result.month
                      ? const Icon(Icons.check, color: AppColors.primary)
                      : null,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    state.setChartMonth(m);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- Format tampilan ----------------

  static const _monthNames = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  /// "2026-11" -> "November 2026".
  static String _monthLabel(String yyyyMm) {
    final parts = yyyyMm.split('-');
    return '${_monthNames[int.parse(parts[1]) - 1]} ${parts[0]}';
  }
}

/// Teks rupiah gaya desain: "Rp 2.150.000".
String _rp(num value) => AppStyles.formatRupiah(value).replaceFirst('Rp. ', 'Rp ');

// ---------------- Komponen tampilan ----------------

class _MonthPill extends StatelessWidget {
  const _MonthPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primaryLight,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 24),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabSwitcher extends StatelessWidget {
  const _TabSwitcher({
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  final List<String> tabs;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE8EEF6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final t in tabs)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(t),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t == selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: t == selected ? AppStyles.cardShadow : null,
                  ),
                  child: Text(
                    t,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          t == selected ? FontWeight.w700 : FontWeight.w500,
                      color: t == selected
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DonutChart extends StatelessWidget {
  const _DonutChart({
    required this.categories,
    required this.caption,
    required this.totalText,
    required this.countText,
  });

  final List<ChartCategory> categories;
  final String caption;
  final String totalText;
  final String countText;

  @override
  Widget build(BuildContext context) {
    const size = 230.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(size, size),
            painter: _DonutPainter(
              fractions: [for (final c in categories) c.percent / 100],
              colors: [for (final c in categories) categoryColor(c.id)],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 44),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  caption,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 9,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    totalText,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(countText, style: AppStyles.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Warna tiap kategori tetap sama di semua tab (berdasarkan id kategori).
const _categoryPalette = [
  Color(0xFF10B981), // hijau
  Color(0xFF2563EB), // biru
  Color(0xFFF59E0B), // oranye
  Color(0xFFEF4444), // merah
  Color(0xFF8B5CF6), // ungu
  Color(0xFF14B8A6), // tosca
  Color(0xFFEC4899), // pink
];

Color categoryColor(int categoryId) =>
    _categoryPalette[(categoryId - 1).abs() % _categoryPalette.length];

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.fractions, required this.colors});

  /// Porsi tiap irisan (0..1) yang dikirim backend. Hanya untuk menggambar.
  final List<double> fractions;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = size.width * 0.095;
    final outer = size.width / 2;
    final inner = outer - stroke;
    final mid = (outer + inner) / 2;

    // Cincin dasar abu-abu muda (juga tampil saat belum ada data).
    canvas.drawCircle(
      center,
      mid,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = const Color(0xFFE8EEF6),
    );

    if (fractions.isEmpty) return;

    // Satu kategori: cincin penuh.
    if (fractions.length == 1) {
      canvas.drawCircle(
        center,
        mid,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = colors.first,
      );
      return;
    }

    // Beberapa kategori: tiap irisan berupa potongan cincin bersudut
    // membulat, dengan celah kecil di antaranya.
    const corner = 6.0; // kebulatan sudut
    const gap = 0.06; // celah antar irisan (radian)
    final inset = corner / mid;
    var start = -math.pi / 2;

    for (var i = 0; i < fractions.length; i++) {
      final sweep = fractions[i] * 2 * math.pi;
      final s = start + gap / 2 + inset;
      final e = math.max(start + sweep - gap / 2 - inset, s + 0.001);

      final path = Path()
        ..arcTo(
          Rect.fromCircle(center: center, radius: outer - corner),
          s,
          e - s,
          true,
        )
        ..arcTo(
          Rect.fromCircle(center: center, radius: inner + corner),
          e,
          -(e - s),
          false,
        )
        ..close();

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = colors[i],
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = corner * 2
          ..strokeJoin = StrokeJoin.round
          ..color = colors[i],
      );

      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.fractions != fractions || old.colors != colors;
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.label,
    required this.amountText,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String label;
  final String amountText;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppStyles.radiusMedium),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            amountText,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});

  final ChartCategory category;

  /// 93.0 -> "93%", 4.7 -> "4.7%".
  String get _percentText {
    final p = category.percent;
    return p == p.roundToDouble()
        ? '${p.toInt()}%'
        : '${p.toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(category.id);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppStyles.radiusMedium),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _rp(category.total),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    SizedBox(
                      width: 40,
                      child: Text(
                        _percentText,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: category.percent / 100,
                          minHeight: 5,
                          color: color,
                          backgroundColor: const Color(0xFFE8EEF6),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
      ),
    );
  }
}

// ---------------- DATA CONTOH SEMENTARA (hapus saat backend siap) ----------------

ChartResult _preview(String tab, String? month) {
  final oct = month == '2026-10';
  if (tab == 'Pemasukan') return oct ? _octIncome : _novIncome;
  if (tab == 'Pengeluaran') return oct ? _octExpense : _novExpense;
  return oct ? _octAll : _novAll;
}

const _previewMonths = ['2026-11', '2026-10'];

// ===== November 2026 =====

const _novAll = ChartResult(
  month: '2026-11',
  availableMonths: _previewMonths,
  total: 2150000,
  transactionCount: 3,
  totalIncome: 2000000,
  totalExpense: 150000,
  categories: [
    ChartCategory(
      id: 1, name: 'Gaji', type: 'pemasukan', total: 2000000, percent: 93,
    ),
    ChartCategory(
      id: 3, name: 'Transportasi', type: 'pengeluaran', total: 100000, percent: 4.7,
    ),
    ChartCategory(
      id: 2, name: 'Makanan', type: 'pengeluaran', total: 50000, percent: 2.3,
    ),
  ],
);

const _novIncome = ChartResult(
  month: '2026-11',
  availableMonths: _previewMonths,
  total: 2000000,
  transactionCount: 1,
  totalIncome: 2000000,
  totalExpense: 150000,
  categories: [
    ChartCategory(
      id: 1, name: 'Gaji', type: 'pemasukan', total: 2000000, percent: 100,
    ),
  ],
);

const _novExpense = ChartResult(
  month: '2026-11',
  availableMonths: _previewMonths,
  total: 150000,
  transactionCount: 2,
  totalIncome: 2000000,
  totalExpense: 150000,
  categories: [
    ChartCategory(
      id: 3, name: 'Transportasi', type: 'pengeluaran', total: 100000, percent: 66.7,
    ),
    ChartCategory(
      id: 2, name: 'Makanan', type: 'pengeluaran', total: 50000, percent: 33.3,
    ),
  ],
);

// ===== Oktober 2026 =====

const _octAll = ChartResult(
  month: '2026-10',
  availableMonths: _previewMonths,
  total: 3900000,
  transactionCount: 7,
  totalIncome: 3000000,
  totalExpense: 900000,
  categories: [
    ChartCategory(
      id: 1, name: 'Gaji', type: 'pemasukan', total: 3000000, percent: 76.9,
    ),
    ChartCategory(
      id: 4, name: 'Belanja', type: 'pengeluaran', total: 450000, percent: 11.5,
    ),
    ChartCategory(
      id: 2, name: 'Makanan', type: 'pengeluaran', total: 300000, percent: 7.7,
    ),
    ChartCategory(
      id: 3, name: 'Transportasi', type: 'pengeluaran', total: 150000, percent: 3.8,
    ),
  ],
);

const _octIncome = ChartResult(
  month: '2026-10',
  availableMonths: _previewMonths,
  total: 3000000,
  transactionCount: 1,
  totalIncome: 3000000,
  totalExpense: 900000,
  categories: [
    ChartCategory(
      id: 1, name: 'Gaji', type: 'pemasukan', total: 3000000, percent: 100,
    ),
  ],
);

const _octExpense = ChartResult(
  month: '2026-10',
  availableMonths: _previewMonths,
  total: 900000,
  transactionCount: 6,
  totalIncome: 3000000,
  totalExpense: 900000,
  categories: [
    ChartCategory(
      id: 4, name: 'Belanja', type: 'pengeluaran', total: 450000, percent: 50,
    ),
    ChartCategory(
      id: 2, name: 'Makanan', type: 'pengeluaran', total: 300000, percent: 33.3,
    ),
    ChartCategory(
      id: 3, name: 'Transportasi', type: 'pengeluaran', total: 150000, percent: 16.7,
    ),
  ],
);