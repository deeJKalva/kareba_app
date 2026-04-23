import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class DashboardGuru extends StatefulWidget {
  const DashboardGuru({super.key});

  @override
  State<DashboardGuru> createState() => _DashboardGuruState();
}

class _DashboardGuruState extends State<DashboardGuru> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  String _namaLengkap = "Memuat...";
  String? _fotoProfilUrl;

  List<Map<String, dynamic>> _listAktivitas = [];
  List<Map<String, dynamic>> _listSarpras = [];
  Map<String, Map<String, int>> _studentStats = {}; // {nisn: {L: 0, P: 0}}
  bool _isLoadingData = false;

  bool _isMenuOpen = false;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _fetchUserData();
    _fetchDashboardData(_focusedDay);
  }

  // 1. FUNGSI AMBIL DATA PROFIL
  Future<void> _fetchUserData() async {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;
      final response = await Supabase.instance.client
          .from('profiles')
          .select('nama_lengkap, foto_url')
          .eq('id', user.id)
          .single();
      setState(() {
        _namaLengkap = response['nama_lengkap'] ?? "Administrator";
        if (response['foto_url'] != null &&
            response['foto_url'].toString().isNotEmpty) {
          _fotoProfilUrl = Supabase.instance.client.storage
              .from('profil_images')
              .getPublicUrl(response['foto_url']);
        }
      });
    } catch (e) {
      debugPrint("Error User Data: $e");
    }
  }

  // 2. FUNGSI FETCH DATA LENGKAP (Aktivitas & Sarpras)
  Future<void> _fetchDashboardData(DateTime date) async {
    if (!mounted) return;
    setState(() => _isLoadingData = true);

    final dateStr =
        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    try {
      // 1. Fetch Pelanggaran & Prestasi harian
      final resPel = await Supabase.instance.client
          .from('pelanggaran_siswa')
          .select('*, siswa:nisn(nama_lengkap, kelas)')
          .eq('tanggal', dateStr);

      final resPres = await Supabase.instance.client
          .from('prestasi_siswa')
          .select('*, siswa:nisn(nama_lengkap, kelas)')
          .eq('tanggal', dateStr);

      // 2. Hitung L dan P kumulatif per siswa (Berdasarkan NISN)
      final allPel = await Supabase.instance.client.from('pelanggaran_siswa').select('nisn');
      final allPres = await Supabase.instance.client.from('prestasi_siswa').select('nisn');

      Map<String, Map<String, int>> stats = {};
      for (var p in (allPel as List)) {
        final nisn = p['nisn']?.toString() ?? 'unknown';
        stats[nisn] ??= {'L': 0, 'P': 0};
        stats[nisn]!['L'] = (stats[nisn]!['L'] ?? 0) + 1;
      }
      for (var p in (allPres as List)) {
        final nisn = p['nisn']?.toString() ?? 'unknown';
        stats[nisn] ??= {'L': 0, 'P': 0};
        stats[nisn]!['P'] = (stats[nisn]!['P'] ?? 0) + 1;
      }

      List<Map<String, dynamic>> combined = [];
      for (var item in (resPel as List)) {
        combined.add({...item as Map<String, dynamic>, 'type': 'Pelanggaran'});
      }
      for (var item in (resPres as List)) {
        combined.add({...item as Map<String, dynamic>, 'type': 'Prestasi'});
      }

      // 3. Fetch Sarpras harian
      final resSarpras = await Supabase.instance.client
          .from('sarpras')
          .select('*')
          .eq('tanggal_lapor', dateStr)
          .order('jam_lapor', ascending: false);

      if (mounted) {
        setState(() {
          _listAktivitas = combined;
          _listSarpras = (resSarpras as List).cast<Map<String, dynamic>>();
          _studentStats = stats;
          _isLoadingData = false;
        });
      }
    } catch (e) {
      debugPrint("Error Fetch Data: $e");
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. BACKGROUND GRID & GRADIENT
          Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF163C5F), Color(0xFF6FD8EF)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: CustomPaint(
              painter: GridPainter(),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildCalendarCard(),
                        const SizedBox(height: 25),
                        
                        const Text(
                          "Rekam Aktivitas Siswa",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _isLoadingData 
                          ? const Center(child: CircularProgressIndicator())
                          : _listAktivitas.isEmpty 
                            ? _buildEmptyState("Tidak ada aktivitas hari ini")
                            : Column(
                                children: _listAktivitas.map((item) => _buildLuxuryActivityCard(item)).toList(),
                              ),

                        const SizedBox(height: 25),
                        const Text(
                          "Pelaporan Sarpras",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _isLoadingData 
                          ? const Center(child: CircularProgressIndicator())
                          : _listSarpras.isEmpty 
                            ? _buildEmptyState("Tidak ada laporan sarpras hari ini")
                            : Column(
                                children: _listSarpras.map((item) => _buildLuxurySarprasCard(item)).toList(),
                              ),
                        
                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // MENU POPUP OVERLAY
          if (_isMenuOpen)
            GestureDetector(
              onTap: () => setState(() => _isMenuOpen = false),
              child: Container(
                color: Colors.black38,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
          if (_isMenuOpen)
            Positioned(
              bottom: 85,
              left: 20,
              child: _buildMenuPopup(),
            ),

          // BOTTOM BAR (Fixed)
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildBottomBtn(
                  "Menu", 
                  Icons.menu, 
                  () => setState(() => _isMenuOpen = !_isMenuOpen),
                  width: 130
                ),
                _buildBottomBtn(
                  "Tambah", 
                  Icons.add_circle_outline, 
                  () {
                    // Logic tambah data
                  },
                  width: 140
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- HELPER WIDGETS ---

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        border: const Border(bottom: BorderSide(color: Colors.black12, width: 1)),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/images/logo.png',
            height: 50,
            errorBuilder: (c, e, s) => const Icon(Icons.school, size: 45, color: Colors.blue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _namaLengkap,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const Text("Guru", style: TextStyle(color: Colors.black54, fontSize: 13)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.black87),
            onPressed: () => _fetchDashboardData(_selectedDay ?? DateTime.now()),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_none, color: Colors.black87),
            onPressed: () {},
          ),
          CircleAvatar(
            backgroundColor: Colors.blue.shade100,
            backgroundImage: _fotoProfilUrl != null ? NetworkImage(_fotoProfilUrl!) : null,
            child: _fotoProfilUrl == null ? const Icon(Icons.person, color: Colors.blue) : null,
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 15,
            spreadRadius: 2,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          // CUSTOM HEADER WITH DROPDOWNS
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () {
                    setState(() {
                      _focusedDay = DateTime(_focusedDay.year, _focusedDay.month - 1);
                    });
                  },
                ),
                _buildCalendarDropdown(
                  DateFormat.MMMM().format(_focusedDay),
                  100,
                ),
                const SizedBox(width: 10),
                _buildCalendarDropdown(
                  _focusedDay.year.toString(),
                  80,
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () {
                    setState(() {
                      _focusedDay = DateTime(_focusedDay.year, _focusedDay.month + 1);
                    });
                  },
                ),
              ],
            ),
          ),
          TableCalendar(
            firstDay: DateTime.utc(2020, 1, 1),
            lastDay: DateTime.utc(2030, 12, 31),
            focusedDay: _focusedDay,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            calendarFormat: CalendarFormat.month,
            headerVisible: false,
            onDaySelected: (selectedDay, focusedDay) {
              setState(() {
                _selectedDay = selectedDay;
                _focusedDay = focusedDay;
              });
              _fetchDashboardData(selectedDay);
            },
            calendarStyle: CalendarStyle(
              todayDecoration: const BoxDecoration(color: Colors.grey, shape: BoxShape.circle),
              selectedDecoration: const BoxDecoration(color: Color(0xFF333333), shape: BoxShape.circle),
              cellMargin: const EdgeInsets.all(4),
              defaultTextStyle: const TextStyle(fontSize: 14),
              weekendTextStyle: const TextStyle(fontSize: 14, color: Colors.black),
              outsideTextStyle: TextStyle(fontSize: 14, color: Colors.grey.withValues(alpha: 0.5)),
            ),
            daysOfWeekStyle: const DaysOfWeekStyle(
              weekdayStyle: TextStyle(fontSize: 12, color: Colors.grey),
              weekendStyle: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildCalendarDropdown(String label, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Icon(Icons.keyboard_arrow_down, size: 16),
        ],
      ),
    );
  }

  Widget _buildLuxuryActivityCard(Map<String, dynamic> item) {
    final type = item['type'] ?? 'Pelanggaran';
    final isViolation = type == 'Pelanggaran';
    final nisn = item['nisn']?.toString() ?? '';
    final student = item['siswa'] as Map<String, dynamic>?;
    final name = student?['nama_lengkap'] ?? "Siswa Tidak Dikenal";
    final kelas = student?['kelas'] ?? "-";
    final stats = _studentStats[nisn] ?? {'L': 0, 'P': 0};

    final color = isViolation ? const Color(0xFFFF5252) : const Color(0xFFFFB74D);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(4, 4),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 6,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(15),
                  bottomLeft: Radius.circular(15),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "$name ($kelas)",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isViolation ? (item['jenis_pelanggaran'] ?? "-") : (item['nama_prestasi'] ?? "-"),
                          style: const TextStyle(fontSize: 13, color: Colors.black87),
                        ),
                        Text(
                          "L: ${stats['L']}   P: ${stats['P']}",
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black54),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(10),
              child: Container(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_forward, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLuxurySarprasCard(Map<String, dynamic> item) {
    final status = item['status']?.toString() ?? '';
    final isFixed = status == 'Selesai' || status == 'Telah diperbaiki';
    final color = isFixed ? const Color(0xFF81C784) : const Color(0xFFFF5252);
    final time = item['jam_lapor'] ?? "-";

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(4, 4),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(
              width: 6,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(15),
                  bottomLeft: Radius.circular(15),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['nama_barang'] ?? "Barang Sarpras",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(status, style: const TextStyle(fontSize: 13, color: Colors.black87)),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text("Tiket diterima:", style: TextStyle(fontSize: 10, color: Colors.black54)),
                            Text(time, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(10),
              child: Container(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_forward, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Center(
        child: Text(
          message,
          style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.black54),
        ),
      ),
    );
  }

  Widget _buildBottomBtn(String label, IconData icon, VoidCallback onTap, {double width = 120}) {
    return SizedBox(
      width: width,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, color: Colors.white, size: 18),
        label: Text(
          label,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF0D1B2A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          elevation: 10,
          shadowColor: Colors.black,
        ),
      ),
    );
  }

  Widget _buildMenuPopup() {
    return Container(
      width: 200,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1B2A).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 10)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildPopupItem(Icons.person_search, "Cek Siswa", () {}),
          _buildPopupItem(Icons.report_gmailerrorred, "Lapor Sarpras", () {}),
          _buildPopupItem(Icons.history, "History", () {}),
          const Divider(color: Colors.white24),
          _buildPopupItem(Icons.logout, "Keluar", () {}),
        ],
      ),
    );
  }

  Widget _buildPopupItem(IconData icon, String label, VoidCallback onTap) {
    return ListTile(
      dense: true,
      leading: Icon(icon, color: Colors.white, size: 20),
      title: Text(label, style: const TextStyle(color: Colors.white, fontSize: 14)),
      onTap: onTap,
    );
  }
}

// --- LOGIKA BACKGROUND GRID ---
class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..strokeWidth = 1.0;

    const double step = 25;
    for (double i = 0; i < size.width; i += step) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    }
    for (double i = 0; i < size.height; i += step) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), paint);
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
}
