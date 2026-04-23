import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'tambah_siswa_page.dart'; // Import halaman tambah siswa
import 'detail_siswa_page.dart'; // Import halaman detail siswa

class SiswaPage extends StatefulWidget {
  const SiswaPage({super.key});

  @override
  State<SiswaPage> createState() => _SiswaPageState();
}

class _SiswaPageState extends State<SiswaPage> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  List<dynamic> _filteredSiswa = [];
  Map<String, int> _pelanggaranCount = {}; 
  Map<String, int> _prestasiCount = {};

  String _searchQuery = "";
  final Set<String> _expandedLetters = {};

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDay);
    try {
      // Fetch data secara paralel untuk efisiensi
      final results = await Future.wait([
        Supabase.instance.client
            .from('siswa')
            .select()
            .order('nama_lengkap', ascending: true),
        Supabase.instance.client
            .from('pelanggaran_siswa')
            .select('*')
            .gte('tanggal', '$dateStr 00:00:00')
            .lte('tanggal', '$dateStr 23:59:59'),
        Supabase.instance.client
            .from('prestasi_siswa')
            .select('*')
            .gte('tanggal', '$dateStr 00:00:00')
            .lte('tanggal', '$dateStr 23:59:59'),
      ]);

      final resSiswa = results[0] as List<dynamic>;
      final resPelanggaran = results[1] as List<dynamic>;
      final resPrestasi = results[2] as List<dynamic>;

      // Map Pelanggaran (L)
      Map<String, int> pCount = {};
      for (var p in resPelanggaran) {
        // Prioritaskan NISN sebagai basis relasi baru, lalu fallback ke siswa_id
        String? sKey = p['nisn']?.toString() ?? p['siswa_id']?.toString() ?? p['id_siswa']?.toString();
        if (sKey != null) {
          sKey = sKey.trim();
          if (sKey.isNotEmpty) pCount[sKey] = (pCount[sKey] ?? 0) + 1;
        }
      }

      // Map Prestasi (P)
      Map<String, int> prCount = {};
      for (var p in resPrestasi) {
        // Prioritaskan NISN sebagai basis relasi baru, lalu fallback ke siswa_id
        String? sKey = p['nisn']?.toString() ?? p['siswa_id']?.toString() ?? p['id_siswa']?.toString();
        if (sKey != null) {
          sKey = sKey.trim();
          if (sKey.isNotEmpty) prCount[sKey] = (prCount[sKey] ?? 0) + 1;
        }
      }

      if (mounted) {
        setState(() {
          _pelanggaranCount = pCount;
          _prestasiCount = prCount;
          
          // Tampilkan semua siswa, tapi tetap dukung fitur pencarian
          _filteredSiswa = resSiswa.where((s) {
            if (_searchQuery.isEmpty) return true;
            
            final nama = (s['nama_lengkap'] ?? '').toLowerCase();
            final nisn = (s['nisn'] ?? '').toLowerCase();
            final kelas = (s['kelas'] ?? '').toLowerCase();
            return nama.contains(_searchQuery) || nisn.contains(_searchQuery) || kelas.contains(_searchQuery);
          }).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching data: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterSiswa(String query) {
    _searchQuery = query.toLowerCase();
    _fetchData();
  }

  Map<String, List<dynamic>> _groupSiswaByLetter() {
    Map<String, List<dynamic>> grouped = {};
    for (var siswa in _filteredSiswa) {
      String nama = siswa['nama_lengkap'] ?? '?';
      String initial = nama.isNotEmpty ? nama[0].toUpperCase() : '?';
      if (!grouped.containsKey(initial)) {
        grouped[initial] = [];
      }
      grouped[initial]!.add(siswa);
    }
    return grouped;
  }

  final List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
  ];
  final List<int> _years = [2024, 2025, 2026, 2027, 2028];

  @override
  Widget build(BuildContext context) {
    final groupedData = _groupSiswaByLetter();
    final letters = groupedData.keys.toList()..sort();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Center(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(
                  color: Color(0xFF001942), // Biru gelap
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 25),
              ),
            ),
          ),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "List Siswa",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            Text(
              "Tahun Pelajaran 2026",
              style: TextStyle(fontSize: 14, color: Colors.black54),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 15),
            child: GestureDetector(
              onTap: () async {
                final refresh = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const TambahSiswaPage(),
                  ),
                );
                if (refresh == true) _fetchData();
              },
              child: Container(
                width: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.black87, width: 2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.add, color: Colors.black87, size: 28),
              ),
            ),
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF6FD8EF), Color(0xFF163C5F)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            // --- DROPDOWNS ---
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildRealDropdown(
                  value: _months[_focusedDay.month - 1],
                  items: _months,
                  onChanged: (val) {
                    if (val != null) {
                      int monthIdx = _months.indexOf(val) + 1;
                      setState(() {
                        _focusedDay = DateTime(_focusedDay.year, monthIdx, _focusedDay.day);
                      });
                    }
                  },
                ),
                const SizedBox(width: 10),
                _buildRealDropdown(
                  value: _focusedDay.year.toString(),
                  items: _years.map((e) => e.toString()).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _focusedDay = DateTime(int.parse(val), _focusedDay.month, _focusedDay.day);
                      });
                    }
                  },
                ),
              ],
            ),
            
            // --- CALENDAR ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: TableCalendar(
                firstDay: DateTime.utc(2020, 1, 1),
                lastDay: DateTime.utc(2030, 12, 31),
                focusedDay: _focusedDay,
                calendarFormat: CalendarFormat.week,
                availableCalendarFormats: const {CalendarFormat.week: 'Week'},
                startingDayOfWeek: StartingDayOfWeek.sunday,
                headerStyle: HeaderStyle(
                  leftChevronIcon: const Icon(Icons.arrow_back_ios, color: Colors.black, size: 25),
                  rightChevronIcon: const Icon(Icons.arrow_forward_ios, color: Colors.black, size: 25),
                  formatButtonVisible: false,
                  titleCentered: false, // Kita sembunyikan title karena sudah ada dropdown di atas
                  headerPadding: EdgeInsets.zero,
                  leftChevronMargin: EdgeInsets.zero,
                  rightChevronMargin: EdgeInsets.zero,
                  titleTextStyle: const TextStyle(fontSize: 0), // Hide default title
                ),
                daysOfWeekHeight: 25,
                selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                onDaySelected: (selectedDay, focusedDay) {
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = focusedDay;
                  });
                  _fetchData();
                },
                onPageChanged: (focusedDay) {
                  setState(() {
                    _focusedDay = focusedDay;
                  });
                  // Opsi: Bisa juga fetch data jika ingin hari pertama di minggu tersebut terpilih
                },
                calendarStyle: const CalendarStyle(
                  defaultDecoration: BoxDecoration(shape: BoxShape.circle),
                  weekendDecoration: BoxDecoration(shape: BoxShape.circle),
                  defaultTextStyle: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  weekendTextStyle: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 14),
                  selectedDecoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  selectedTextStyle: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                  todayDecoration: BoxDecoration(
                    color: Colors.white30,
                    shape: BoxShape.circle,
                  ),
                ),
                daysOfWeekStyle: DaysOfWeekStyle(
                  dowTextFormatter: (date, locale) {
                    final days = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
                    return days[date.weekday % 7];
                  },
                  weekdayStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  weekendStyle: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                ),
              ),
            ),

            // --- PENCARIAN ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              child: TextField(
                onChanged: _filterSiswa,
                decoration: InputDecoration(
                  hintText: "Cari nama, NISN, kelas siswa",
                  hintStyle: const TextStyle(color: Colors.grey),
                  filled: true,
                  fillColor: Colors.white,
                  suffixIcon: const Icon(Icons.search, color: Colors.grey),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            // --- DAFTAR ABJAD ---
            Expanded(
              child: _isLoading 
                ? const Center(child: CircularProgressIndicator(color: Colors.white))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: letters.length,
                    itemBuilder: (context, index) {
                      String letter = letters[index];
                      bool isExpanded = _expandedLetters.contains(letter);
                      List<dynamic> siswaList = groupedData[letter]!;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLetterHeader(letter, isExpanded),
                          if (isExpanded)
                            ...siswaList.map((siswa) => _buildSiswaCard(siswa)),
                        ],
                      );
                    },
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRealDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          icon: const Icon(Icons.keyboard_arrow_down, color: Colors.black),
          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
          onChanged: onChanged,
          items: items.map<DropdownMenuItem<String>>((String val) {
            return DropdownMenuItem<String>(
              value: val,
              child: Text(val),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildLetterHeader(String letter, bool isExpanded) {
    return GestureDetector(
      onTap: () {
        setState(() {
          if (isExpanded) {
            _expandedLetters.remove(letter);
          } else {
            _expandedLetters.add(letter);
          }
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Text(
              letter,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CustomPaint(
                painter: DottedLinePainter(),
                child: const SizedBox(height: 1),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up,
                color: Colors.black87,
                size: 22,
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildSiswaCard(dynamic siswa) {
    String nisn = (siswa['nisn'] ?? "").toString().trim();
    String sid = (siswa['id'] ?? "").toString().trim(); // UUID or ID
    
    // Ambil count dengan mencoba beberapa kunci yang mungkin digunakan di tabel relasi
    int totalL = _pelanggaranCount[nisn] ?? _pelanggaranCount[sid] ?? 0;
    int totalP = _prestasiCount[nisn] ?? _prestasiCount[sid] ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.black87, width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${siswa['nama_lengkap']} (${siswa['kelas'] ?? '-'})",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      nisn.isNotEmpty ? nisn : "NISN Siswa",
                      style: const TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                    Text(
                      "L: $totalL  P: $totalP",
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () async {
              final refresh = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => DetailSiswaPage(siswa: siswa),
                ),
              );
              if (refresh == true) _fetchData();
            },
            child: const CircleAvatar(
              backgroundColor: Colors.black,
              radius: 18,
              child: Icon(Icons.arrow_forward, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

}

class DottedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white54
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    
    const dashWidth = 3;
    const dashSpace = 3;
    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
