import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LaporanPenjualanScreen extends StatefulWidget {
  const LaporanPenjualanScreen({super.key});

  @override
  State<LaporanPenjualanScreen> createState() => _LaporanPenjualanScreenState();
}

class _LaporanPenjualanScreenState extends State<LaporanPenjualanScreen> {
  final SupabaseClient supabase = Supabase.instance.client;

  Future<List<Map<String, dynamic>>>? _futurePenjualan;

  final Color warnaUtama = const Color(0xFF006B42);
  final Color warnaLatar = const Color(0xFFF5F7F6);

  String _periode = 'Harian';
  DateTime _tanggalDipilih = DateTime.now();

  static const List<String> _pilihanPeriode = [
    'Harian',
    'Mingguan',
    'Bulanan',
    'Tahunan',
  ];

  static const List<String> _namaBulan = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  @override
  void initState() {
    super.initState();
    _futurePenjualan = _ambilPenjualan();
  }

  // =====================================================
  // RENTANG PERIODE
  // =====================================================

  DateTime _awalPeriode(DateTime tanggal) {
    switch (_periode) {
      case 'Harian':
        return DateTime(tanggal.year, tanggal.month, tanggal.day);

      case 'Mingguan':
        final hari = DateTime(tanggal.year, tanggal.month, tanggal.day);

        // Minggu dimulai hari Senin.
        return hari.subtract(Duration(days: tanggal.weekday - 1));

      case 'Bulanan':
        return DateTime(tanggal.year, tanggal.month, 1);

      case 'Tahunan':
        return DateTime(tanggal.year, 1, 1);

      default:
        return DateTime(tanggal.year, tanggal.month, tanggal.day);
    }
  }

  DateTime _akhirPeriode(DateTime tanggal) {
    final awal = _awalPeriode(tanggal);

    switch (_periode) {
      case 'Harian':
        return awal.add(const Duration(days: 1));

      case 'Mingguan':
        return awal.add(const Duration(days: 7));

      case 'Bulanan':
        return DateTime(tanggal.year, tanggal.month + 1, 1);

      case 'Tahunan':
        return DateTime(tanggal.year + 1, 1, 1);

      default:
        return awal.add(const Duration(days: 1));
    }
  }

  String _judulPeriode() {
    final awal = _awalPeriode(_tanggalDipilih);
    final akhir = _akhirPeriode(_tanggalDipilih);
    final akhirHari = akhir.subtract(const Duration(days: 1));

    switch (_periode) {
      case 'Harian':
        return '${awal.day} ${_namaBulan[awal.month - 1]} '
            '${awal.year}';

      case 'Mingguan':
        return '${awal.day} ${_namaBulan[awal.month - 1]} '
            '${awal.year} – ${akhirHari.day} '
            '${_namaBulan[akhirHari.month - 1]} '
            '${akhirHari.year}';

      case 'Bulanan':
        return '${_namaBulan[awal.month - 1]} ${awal.year}';

      case 'Tahunan':
        return awal.year.toString();

      default:
        return '';
    }
  }

  // =====================================================
  // MENGAMBIL DATA DARI SUPABASE
  // =====================================================

  Future<List<Map<String, dynamic>>> _ambilPenjualan() async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Silakan login sebagai penjual terlebih dahulu.');
    }

    final awal = _awalPeriode(_tanggalDipilih);
    final akhir = _akhirPeriode(_tanggalDipilih);

    final response = await supabase
        .from('orders')
        .select('id, buyer_name, total_amount, status, created_at')
        .eq('seller_id', user.id)
        .eq('status', 'completed')
        .gte('created_at', awal.toUtc().toIso8601String())
        .lt('created_at', akhir.toUtc().toIso8601String())
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // =====================================================
  // MUAT ULANG DATA
  // =====================================================

  Future<void> _muatUlang() async {
    final futureBaru = _ambilPenjualan();

    setState(() {
      _futurePenjualan = futureBaru;
    });

    try {
      await futureBaru;
    } catch (_) {
      // Error ditampilkan melalui FutureBuilder.
    }
  }

  void _ubahPeriode(String periode) {
    setState(() {
      _periode = periode;
      _futurePenjualan = _ambilPenjualan();
    });
  }

  Future<void> _pilihTanggal() async {
    final hasil = await showDatePicker(
      context: context,
      initialDate: _tanggalDipilih,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Pilih tanggal acuan laporan',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );

    if (hasil == null || !mounted) return;

    setState(() {
      _tanggalDipilih = hasil;
      _futurePenjualan = _ambilPenjualan();
    });
  }

  // =====================================================
  // FORMAT ANGKA, RUPIAH, DAN TANGGAL
  // =====================================================

  int _angka(dynamic nilai) {
    if (nilai is num) return nilai.toInt();

    return int.tryParse(nilai?.toString() ?? '') ?? 0;
  }

  String _rupiah(dynamic nilai) {
    final teks = _angka(nilai).toString();
    final buffer = StringBuffer();

    for (int i = 0; i < teks.length; i++) {
      buffer.write(teks[i]);

      final sisa = teks.length - i - 1;

      if (sisa > 0 && sisa % 3 == 0) {
        buffer.write('.');
      }
    }

    return 'Rp${buffer.toString()}';
  }

  String _tanggal(dynamic nilai) {
    if (nilai == null) return '-';

    final parsed = DateTime.tryParse(nilai.toString());
    if (parsed == null) return '-';

    final date = parsed.toLocal();

    final hari = date.day.toString().padLeft(2, '0');
    final bulan = date.month.toString().padLeft(2, '0');
    final jam = date.hour.toString().padLeft(2, '0');
    final menit = date.minute.toString().padLeft(2, '0');

    return '$hari/$bulan/${date.year} • $jam:$menit';
  }

  // =====================================================
  // KARTU RINGKASAN
  // =====================================================

  Widget _kartuRingkasan({
    required String judul,
    required String nilai,
    required String keterangan,
    required IconData ikon,
    required Color warna,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: warna.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(ikon, color: warna, size: 25),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  judul,
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 5),
                Text(
                  nilai,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: warna,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  keterangan,
                  style: const TextStyle(fontSize: 11, color: Colors.black45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // GRAFIK PENJUALAN
  // =====================================================

  List<MapEntry<String, int>> _dataGrafik(
    List<Map<String, dynamic>> transaksi,
  ) {
    final Map<String, int> data = {};

    for (final pesanan in transaksi) {
      final parsed = DateTime.tryParse(pesanan['created_at']?.toString() ?? '');

      if (parsed == null) continue;

      final date = parsed.toLocal();
      late String kunci;

      if (_periode == 'Harian') {
        // Grafik harian menampilkan jumlah per jam.
        kunci = date.hour.toString().padLeft(2, '0');
      } else if (_periode == 'Mingguan') {
        kunci = '${date.day}/${date.month}';
      } else if (_periode == 'Bulanan') {
        kunci = date.day.toString();
      } else {
        kunci = _namaBulan[date.month - 1].substring(0, 3);
      }

      data[kunci] = (data[kunci] ?? 0) + _angka(pesanan['total_amount']);
    }

    final hasil = data.entries.toList();

    if (_periode == 'Harian') {
      hasil.sort((a, b) => int.parse(a.key).compareTo(int.parse(b.key)));
    } else if (_periode == 'Mingguan') {
      hasil.sort((a, b) {
        final bagianA = a.key.split('/').map(int.parse).toList();
        final bagianB = b.key.split('/').map(int.parse).toList();

        final tanggalA = DateTime(_tanggalDipilih.year, bagianA[1], bagianA[0]);

        final tanggalB = DateTime(_tanggalDipilih.year, bagianB[1], bagianB[0]);

        return tanggalA.compareTo(tanggalB);
      });
    } else if (_periode == 'Bulanan') {
      hasil.sort((a, b) => int.parse(a.key).compareTo(int.parse(b.key)));
    } else {
      hasil.sort(
        (a, b) => _namaBulan
            .indexWhere((nama) => nama.startsWith(a.key))
            .compareTo(_namaBulan.indexWhere((nama) => nama.startsWith(b.key))),
      );
    }

    return hasil;
  }

  Widget _grafikPenjualan(List<Map<String, dynamic>> transaksi) {
    final data = _dataGrafik(transaksi);

    if (data.isEmpty) {
      return const SizedBox(
        height: 110,
        child: Center(
          child: Text(
            'Belum ada data grafik pada periode ini.',
            style: TextStyle(color: Colors.black54),
          ),
        ),
      );
    }

    final nilaiMaksimum = data.fold<int>(
      0,
      (maks, item) => item.value > maks ? item.value : maks,
    );

    return SizedBox(
      height: 175,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: data.map((item) {
          final tinggi = nilaiMaksimum == 0
              ? 0.0
              : (item.value / nilaiMaksimum) * 105;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    _rupiah(item.value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9, color: Colors.black54),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    height: tinggi < 4 ? 4 : tinggi,
                    decoration: BoxDecoration(
                      color: warnaUtama,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    item.key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.black54),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // =====================================================
  // KARTU RIWAYAT TRANSAKSI
  // =====================================================

  Widget _kartuTransaksi(Map<String, dynamic> pesanan) {
    final id = pesanan['id']?.toString() ?? '-';
    final nama = pesanan['buyer_name']?.toString() ?? 'Pembeli';
    final total = pesanan['total_amount'];

    final idPendek = id.length > 8 ? id.substring(0, 8) : id;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: warnaUtama.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.receipt_long_outlined, color: warnaUtama),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'ID pesanan: $idPendek',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
                const SizedBox(height: 5),
                Text(
                  _tanggal(pesanan['created_at']),
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _rupiah(total),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: warnaUtama,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: warnaUtama.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Selesai',
                  style: TextStyle(fontSize: 10, color: Color(0xFF006B42)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================
  // TAMPILAN KOSONG
  // =====================================================

  Widget _tampilanKosong() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 58,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 12),
          const Text(
            'Belum Ada Penjualan',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          const Text(
            'Transaksi selesai pada periode ini akan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // TAMPILAN ERROR
  // =====================================================

  Widget _tampilanError(String pesan) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 55,
              color: Colors.grey.shade500,
            ),
            const SizedBox(height: 12),
            const Text(
              'Data Belum Bisa Ditampilkan',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _muatUlang,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: warnaUtama,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // BUILD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: warnaLatar,
      appBar: AppBar(
        backgroundColor: warnaUtama,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Laporan Penjualan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 2),
            Text('Pantau penjualan toko Anda', style: TextStyle(fontSize: 11)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _muatUlang,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _futurePenjualan,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: warnaUtama));
          }

          if (snapshot.hasError) {
            return _tampilanError(snapshot.error.toString());
          }

          final transaksi = snapshot.data ?? [];

          final totalPenjualan = transaksi.fold<int>(
            0,
            (total, pesanan) => total + _angka(pesanan['total_amount']),
          );

          return RefreshIndicator(
            color: warnaUtama,
            onRefresh: _muatUlang,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                // JUDUL DAN PERIODE
                const Text(
                  'Ringkasan Penjualan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF26332D),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Periode: ${_judulPeriode()}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),

                const SizedBox(height: 16),

                // FILTER PERIODE
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: _pilihanPeriode.map((periode) {
                      final aktif = _periode == periode;

                      return Expanded(
                        child: GestureDetector(
                          onTap: () => _ubahPeriode(periode),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              vertical: 11,
                              horizontal: 2,
                            ),
                            decoration: BoxDecoration(
                              color: aktif ? warnaUtama : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              periode,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: aktif ? Colors.white : Colors.black54,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 10),

                // PILIH TANGGAL
                OutlinedButton(
                  onPressed: _pilihTanggal,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: warnaUtama,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    side: BorderSide(color: warnaUtama.withValues(alpha: 0.25)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month_outlined),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tanggal acuan',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _judulPeriode(),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // TOTAL PENJUALAN
                _kartuRingkasan(
                  judul: 'Total Penjualan',
                  nilai: _rupiah(totalPenjualan),
                  keterangan: 'Dari transaksi yang sudah selesai',
                  ikon: Icons.account_balance_wallet_outlined,
                  warna: warnaUtama,
                ),

                const SizedBox(height: 12),

                // JUMLAH TRANSAKSI
                _kartuRingkasan(
                  judul: 'Jumlah Transaksi',
                  nilai: '${transaksi.length} transaksi',
                  keterangan: 'Pada ${_judulPeriode()}',
                  ikon: Icons.shopping_bag_outlined,
                  warna: Colors.blue,
                ),

                const SizedBox(height: 24),

                // GRAFIK
                const Text(
                  'Grafik Penjualan',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Perbandingan omzet pada periode terpilih',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 14),

                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _grafikPenjualan(transaksi),
                ),

                const SizedBox(height: 24),

                // RIWAYAT TRANSAKSI
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Riwayat Penjualan',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${transaksi.length} transaksi',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                if (transaksi.isEmpty)
                  _tampilanKosong()
                else
                  ...transaksi.map(_kartuTransaksi),

                const SizedBox(height: 12),

                // INFORMASI
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: warnaUtama.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: warnaUtama, size: 20),
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Text(
                          'Laporan hanya menghitung pesanan berstatus '
                          'Selesai. Gunakan tombol muat ulang untuk '
                          'mengambil data terbaru.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF40564A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
