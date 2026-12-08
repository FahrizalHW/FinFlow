import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import '../models/category_model.dart';
import '../models/chart_result.dart';
import '../models/history_result.dart';
import '../models/summary_model.dart';
import '../models/transaction_model.dart';
import '../models/user_model.dart';
import '../models/ai_message.dart';
import '../services/ai_service.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/category_service.dart';
import '../services/profile_photo_service.dart';
import '../services/transaction_service.dart';

// SEMENTARA: jawaban contoh selama endpoint AI di backend belum ada.
// Hapus ini dan bagian "catch" di sendAiMessage saat backend siap.
const _sampleAiAnswer =
    'Total pengeluaranmu untuk kategori Makanan pada November 2026 adalah '
    '**Rp 50.000** (**33,3%** dari total pengeluaran).';

class AppState extends ChangeNotifier {
  AppState({ApiClient? apiClient}) : _api = apiClient ?? ApiClient() {
    _auth = AuthService(_api);
    _categoryService = CategoryService(_api);
    _transactionService = TransactionService(_api);
    _aiService = AiService(_api);
    // Server menjawab 401 saat token kedaluwarsa/dicabut -> logout otomatis.
    _api.onUnauthorized = _handleUnauthorized;
  }

  final ApiClient _api;
  late final AuthService _auth;
  late final CategoryService _categoryService;
  late final TransactionService _transactionService;
  late final AiService _aiService;
  final ProfilePhotoService _photoService = ProfilePhotoService();

  // ---------------- Sesi ----------------
  UserModel? _currentUser;
  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;

  /// null = sukses, selain itu isinya pesan error dari server.
  Future<String?> login(String username, String password) async {
    try {
      _currentUser = await _auth.login(username, password);
    } on ApiException catch (e) {
      return e.message;
    }
    await _loadLocalPhoto();
    _activeNavIndex = 0;
    _historyTab = 'Semua';
    _resetFilterValues();
    await refreshAll();
    notifyListeners();
    return null;
  }

  Future<String?> signup(
    String username,
    String password,
    String passwordConfirmation,
  ) async {
    try {
      await _auth.register(
        username: username,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
    } on ApiException catch (e) {
      return e.message;
    }
    return null;
  }

  Future<void> logout() async {
    _loggingOut = true;
    try {
      await _auth.logout();
    } finally {
      _loggingOut = false;
    }
    _clearSessionData();
    notifyListeners();
  }

  void _clearSessionData() {
    _currentUser = null;
    _summary = null;
    _historyTransactions = [];
    _historyTotal = 0;
    _categories = [];
    _aiMessages = [];
    _aiSending = false;
    _chartResult = null;
    _chartError = null;
    _chartTab = 'Semua';
    _chartMonth = null;
    _activeNavIndex = 0;
    _historyTab = 'Semua';
    _resetFilterValues();
    _loadError = null;
  }

  // ---------------- Pulihkan sesi ----------------
  bool _loggingOut = false;

  /// true jika pemulihan sesi gagal karena token ditolak server (401).
  bool sessionExpiredOnRestore = false;

  /// Diisi oleh main.dart: dipanggil saat sesi berakhir di tengah pemakaian
  /// (token ditolak server), untuk mengembalikan user ke layar Login.
  VoidCallback? onSessionExpired;

  void _handleUnauthorized() {
    // Abaikan jika memang belum/sedang tidak login (mis. salah password,
    // atau 401 dari proses logout itu sendiri).
    if (_currentUser == null || _loggingOut) return;
    _api.clearToken();
    _clearSessionData();
    notifyListeners();
    onSessionExpired?.call();
  }

  /// Dipanggil splash. true = token tersimpan masih berlaku dan user sudah
  /// dimuat, jadi app bisa langsung ke Beranda.
  Future<bool> restoreSession() async {
    try {
      await _api.loadToken();
      if (!_api.hasToken) return false;
      _currentUser = await _auth.me();
    } on ApiException catch (e) {
      // 401 = token tidak berlaku lagi -> hapus. Error lain (offline, server
      // mati): token dibiarkan, user diarahkan ke Login.
      if (e.statusCode == 401) {
        await _api.clearToken();
        sessionExpiredOnRestore = true;
      }
      return false;
    } catch (_) {
      return false;
    }
    await _loadLocalPhoto();
    _activeNavIndex = 0;
    _historyTab = 'Semua';
    _resetFilterValues();
    await refreshAll();
    notifyListeners();
    return true;
  }

  Future<String?> updateProfile({String? username, String? password}) async {
    if (_currentUser == null) return null;
    final newName =
        (username != null && username.trim().isNotEmpty) ? username.trim() : _currentUser!.username;
    try {
      final user = await _auth.updateProfile(username: newName, password: password);
      _currentUser = user.copyWith(profilePhoto: _currentUser!.profilePhoto);
      notifyListeners();
    } on ApiException catch (e) {
      return e.message;
    }
    return null;
  }

  // ---------------- Foto profil (lokal) ----------------
  /// Dipanggil setelah user diketahui (login / pulihkan sesi) untuk
  /// memasang foto profil lokal ke currentUser.
  Future<void> _loadLocalPhoto() async {
    final user = _currentUser;
    if (user == null) return;
    final path = await _photoService.load(user.id);
    if (path != null) {
      _currentUser = user.copyWith(profilePhoto: path);
    }
  }

/// null = sukses atau dibatalkan, selain itu pesan error.
 Future<String?> pickProfilePhoto(ImageSource source) async {
  final user = _currentUser;
  if (user == null) return null;

  try {
    // 1. Memilih foto dari galeri atau kamera.
    final path = await _photoService.pickAndSave(user.id, source);

    if (path == null) return null;

    // 2. Mengirim foto ke Laravel.
    await _auth.uploadProfilePhoto(path);

    // 3. Memperbarui foto yang ditampilkan di aplikasi.
    _currentUser = user.copyWith(profilePhoto: path);

    notifyListeners();
  } on ApiException catch (e) {
    return e.message;
  } catch (_) {
    return 'Gagal mengunggah foto profil';
  }

  return null;
}

  Future<void> removeProfilePhoto() async {
    final user = _currentUser;
    if (user == null) return;
    await _photoService.remove(user.id);
    // copyWith tidak bisa mengosongkan foto, jadi bangun ulang modelnya.
    _currentUser = UserModel(id: user.id, username: user.username);
    notifyListeners();
  }

    // Tab aktif (0: Beranda, 1: Riwayat, 2: Tanya AI, 3: Akun)
  int _activeNavIndex = 0;
  int get activeNavIndex => _activeNavIndex;

  void setNavIndex(int index) {
    if (index >= 0 && index <= 3) {
      _activeNavIndex = index;
      notifyListeners();
    }
  }

  // Pilihan filter di Riwayat (dikirim ke backend sebagai parameter).
  String _historyTab = 'Semua'; // 'Semua', 'Pemasukan', 'Pengeluaran'
  DateTime? _filterStartDate;
  DateTime? _filterEndDate;
  String? _filterCategory;

  String get historyTab => _historyTab;
  DateTime? get filterStartDate => _filterStartDate;
  DateTime? get filterEndDate => _filterEndDate;
  String? get filterCategory => _filterCategory;

  bool get isFilterActive =>
      _filterStartDate != null ||
      _filterEndDate != null ||
      _filterCategory != null;

  Future<void> setHistoryTab(String tab) async {
    _historyTab = tab;
    notifyListeners();
    await loadHistory();
  }

  Future<void> applyFilter({
    DateTime? startDate,
    DateTime? endDate,
    String? category,
  }) async {
    _filterStartDate = startDate;
    _filterEndDate = endDate;
    _filterCategory =
        (category == null || category.isEmpty || category == 'Semua Kategori')
        ? null
        : category;
    notifyListeners();
    await loadHistory();
  }

  Future<void> resetFilter() async {
    _resetFilterValues();
    notifyListeners();
    await loadHistory();
  }

  void _resetFilterValues() {
    _filterStartDate = null;
    _filterEndDate = null;
    _filterCategory = null;
  }

  // ---------------- Data dari backend ----------------
  SummaryModel? _summary;
  List<TransactionModel> _historyTransactions = [];
  double _historyTotal = 0;
  List<CategoryModel> _categories = [];
  String? _loadError;
  int _loadingCount = 0; // jumlah pemuatan yang sedang berjalan

  String? get loadError => _loadError;

  /// true selama data sedang dimuat dari server.
  bool get isLoading => _loadingCount > 0;

  double get totalBalance => _summary?.balance ?? 0;
  double get totalIncome => _summary?.totalIncome ?? 0;
  double get totalExpense => _summary?.totalExpense ?? 0;
  List<TransactionModel> get recentTransactions =>
      _summary?.recentTransactions ?? const [];

  /// Riwayat yang sudah difilter dan diurutkan oleh backend.
  List<TransactionModel> get filteredTransactions => _historyTransactions;

  /// Angka di atas daftar riwayat, dihitung backend sesuai tab dan filter.
  double get displayedSum => _historyTotal;

  List<CategoryModel> get categories => List.unmodifiable(_categories);

  Future<void> refreshAll() async {
    _loadingCount++;
    notifyListeners();
    try {
      final results = await Future.wait([
        _categoryService.fetchAll(),
        _transactionService.fetchSummary(),
        _transactionService.fetchHistory(
          type: _historyTypeParam(),
          categoryName: _filterCategory,
          startDate: _filterStartDate,
          endDate: _filterEndDate,
        ),
      ]);

      _categories = results[0] as List<CategoryModel>;
      _summary = results[1] as SummaryModel;
      final history = results[2] as HistoryResult;
      _historyTransactions = history.transactions;
      _historyTotal = history.displayedTotal;
      _loadError = null;
    } on ApiException catch (e) {
      if (isAuthenticated) _loadError = e.message;
    } catch (_) {
      if (isAuthenticated) _loadError = 'Data dari server tidak dapat dibaca.';
    } finally {
      _loadingCount--;
    }
    notifyListeners();
  }

  Future<void> loadHistory() async {
    _loadingCount++;
    notifyListeners();
    try {
      final history = await _transactionService.fetchHistory(
        type: _historyTypeParam(),
        categoryName: _filterCategory,
        startDate: _filterStartDate,
        endDate: _filterEndDate,
      );
      _historyTransactions = history.transactions;
      _historyTotal = history.displayedTotal;
      _loadError = null;
    } on ApiException catch (e) {
      if (isAuthenticated) _loadError = e.message;
    } catch (_) {
      if (isAuthenticated) _loadError = 'Data dari server tidak dapat dibaca.';
    } finally {
      _loadingCount--;
    }
    notifyListeners();
  }

  String? _historyTypeParam() {
    switch (_historyTab) {
      case 'Pemasukan':
        return 'pemasukan';
      case 'Pengeluaran':
        return 'pengeluaran';
      default:
        return null;
    }
  }

  // ---------------- Chart ----------------
  // Pilihan tampilan; datanya dikirim ke backend sebagai parameter.
  String _chartTab = 'Semua'; // 'Semua', 'Pemasukan', 'Pengeluaran'
  String? _chartMonth; // "YYYY-MM", null = bulan berjalan (ditentukan server)
  ChartResult? _chartResult;
  bool _chartLoading = false;
  String? _chartError;
  int _chartRequestId = 0; // mengabaikan respons lama jika pilihan berganti

  String get chartTab => _chartTab;
  String? get chartMonth => _chartMonth;
  ChartResult? get chartResult => _chartResult;
  bool get isChartLoading => _chartLoading;
  String? get chartError => _chartError;

  /// Dipanggil saat halaman Chart dibuka: kembali ke Semua + bulan berjalan.
  Future<void> openChart() {
    _chartTab = 'Semua';
    _chartMonth = null;
    return loadChart();
  }

  Future<void> setChartTab(String tab) {
    _chartTab = tab;
    return loadChart();
  }

  Future<void> setChartMonth(String month) {
    _chartMonth = month;
    return loadChart();
  }

  Future<void> loadChart() async {
    final requestId = ++_chartRequestId;
    _chartLoading = true;
    _chartError = null;
    notifyListeners();
    try {
      final result = await _transactionService.fetchChart(
        month: _chartMonth,
        type: _chartTypeParam(),
      );
      if (requestId != _chartRequestId) return;
      _chartResult = result;
    } on ApiException catch (e) {
      if (requestId != _chartRequestId) return;
      _chartError = e.message;
    } catch (_) {
      if (requestId != _chartRequestId) return;
      _chartError = 'Data chart dari server tidak dapat dibaca.';
    }
    _chartLoading = false;
    notifyListeners();
  }

  String? _chartTypeParam() {
    switch (_chartTab) {
      case 'Pemasukan':
        return 'pemasukan';
      case 'Pengeluaran':
        return 'pengeluaran';
      default:
        return null;
    }
  }

  // ---------------- Tanya AI ----------------
  List<AiMessage> _aiMessages = [];
  bool _aiSending = false;

  List<AiMessage> get aiMessages => List.unmodifiable(_aiMessages);

  /// true selama menunggu jawaban dari server.
  bool get isAiSending => _aiSending;

  /// Menampilkan pertanyaan user, meminta jawaban ke backend, lalu
  /// menampilkan jawabannya. Isi jawaban dibuat backend.
  Future<void> sendAiMessage(String question) async {
    final text = question.trim();
    if (text.isEmpty || _aiSending) return;

    _aiMessages = [..._aiMessages, AiMessage(text: text, fromUser: true)];
    _aiSending = true;
    notifyListeners();

    String answer;
    try {
      answer = await _aiService.ask(text);
    } catch (_) {
      // SEMENTARA: pakai jawaban contoh saat backend belum siap.
      // Nanti ganti dengan pesan error, mis.:
      // answer = 'Maaf, pertanyaanmu belum bisa dijawab. Coba lagi.';
      answer = _sampleAiAnswer;
    }

    _aiMessages = [..._aiMessages, AiMessage(text: answer, fromUser: false)];
    _aiSending = false;
    notifyListeners();
  }
  
  // ---------------- Transaksi ----------------
  /// null = sukses, selain itu isinya pesan error dari server.
  Future<String?> addTransaction({
    required String title,
    required double amount,
    required String type,
    required int categoryId,
    required DateTime date,
    String? notes,
  }) async {
    try {
      await _transactionService.create(
        title: title,
        amount: amount,
        type: type,
        categoryId: categoryId,
        date: date,
        notes: notes,
      );
    } on ApiException catch (e) {
      return e.message;
    }
    await refreshAll(); // saldo, riwayat, dan beranda dihitung ulang server
    return null;
  }

  // ---------------- Kategori ----------------
  /// Hanya menyaring daftar untuk tampilan dropdown (sesuai tab jenis).
  List<CategoryModel> getCategoriesByType(String type) {
    final lower = type.toLowerCase();
    return _categories.where((c) => c.type.toLowerCase() == lower).toList();
  }

  Future<String?> addCategory(String name, String type) async {
    try {
      await _categoryService.create(name: name, type: type.toLowerCase());
      _categories = await _categoryService.fetchAll();
    } on ApiException catch (e) {
      return e.message;
    }
    notifyListeners();
    return null;
  }

  /// Backend menolak (409) jika kategori masih dipakai transaksi.
  Future<String?> deleteCategory(int categoryId) async {
    try {
      await _categoryService.delete(categoryId);
    } on ApiException catch (e) {
      return e.message;
    }
    await refreshAll();
    return null;
  }

  // ---------------- Detail, edit, hapus transaksi ----------------
  /// Mencari transaksi di data yang sudah dimuat (riwayat atau ringkasan).
  TransactionModel? findTransaction(int id) {
    for (final t in _historyTransactions) {
      if (t.id == id) return t;
    }
    for (final t in recentTransactions) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// null = sukses, selain itu isinya pesan error dari server.
  Future<String?> updateTransaction({
    required int id,
    required String title,
    required double amount,
    required String type,
    required int categoryId,
    required DateTime date,
    String? notes,
  }) async {
    try {
      await _transactionService.update(
        id: id,
        title: title,
        amount: amount,
        type: type,
        categoryId: categoryId,
        date: date,
        notes: notes,
      );
    } on ApiException catch (e) {
      return e.message;
    }
    await refreshAll(); // saldo dan daftar dihitung ulang server
    return null;
  }

  Future<String?> deleteTransaction(int id) async {
    try {
      await _transactionService.delete(id);
    } on ApiException catch (e) {
      return e.message;
    }
    await refreshAll();
    return null;
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState appState,
    required super.child,
  }) : super(notifier: appState);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in context');
    return scope!.notifier!;
  }
}