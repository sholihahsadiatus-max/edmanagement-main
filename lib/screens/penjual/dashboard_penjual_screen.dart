import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'laporan_penjualan_screen.dart';
import 'pengaturan_akun_screen.dart';
import 'stok_produk_screen.dart';
import 'toko_saya_screen.dart';
import 'chat_masuk_screen.dart';

class DashboardPenjualScreen extends StatefulWidget {
  final VoidCallback onKelolaProduk;
  final VoidCallback onPesananMasuk;

  const DashboardPenjualScreen({
    super.key,
    required this.onKelolaProduk,
    required this.onPesananMasuk,
  });

  @override
  State<DashboardPenjualScreen> createState() => _DashboardPenjualScreenState();
}

class _DashboardPenjualScreenState extends State<DashboardPenjualScreen> {
  static const Color hijau = Color(0xFF006B42);
  static const Color latar = Color(0xFFF5F7F6);

  late Future<Map<String, int>> _ringkasanFuture;

  @override
  void initState() {
    super.initState();
    _ringkasanFuture = _ambilRingkasanProduk();
  }

  // =========================================================
  // MENGAMBIL DATA PRODUK, STOK, PESANAN, DAN PENJUALAN
  // =========================================================

  Future<Map<String, int>> _ambilRingkasanProduk() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Sesi login tidak ditemukan. Silakan login kembali.');
    }

    // 1. Ambil produk milik penjual yang sedang login.
    final responseProduk = await supabase
        .from('products')
        .select('id, stok')
        .eq('seller_id', user.id);

    final List<Map<String, dynamic>> produk = List<Map<String, dynamic>>.from(
      responseProduk,
    );

    int totalStok = 0;

    for (final item in produk) {
      totalStok += (item['stok'] as num?)?.toInt() ?? 0;
    }

    // 2. Ambil pesanan milik penjual yang sedang login.
    final responsePesanan = await supabase
        .from('orders')
        .select('status, total_amount')
        .eq('seller_id', user.id);

    final List<Map<String, dynamic>> daftarPesanan =
        List<Map<String, dynamic>>.from(responsePesanan);

    int pesananBaru = 0;
    int totalPenjualan = 0;

    // 3. Hitung pesanan baru dan penjualan selesai.
    for (final pesanan in daftarPesanan) {
      final status = (pesanan['status'] ?? '').toString().toLowerCase();

      if (status == 'pending') {
        pesananBaru++;
      }

      // Pertahankan kriteria penjualan selesai.
      if (status == 'completed') {
        final nilai = pesanan['total_amount'];

        if (nilai is num) {
          totalPenjualan += nilai.toInt();
        } else {
          totalPenjualan += num.tryParse(nilai?.toString() ?? '')?.toInt() ?? 0;
        }
      }
    }

    return {
      'totalProduk': produk.length,
      'totalStok': totalStok,
      'pesananBaru': pesananBaru,
      'totalPenjualan': totalPenjualan,
    };
  }

  // =========================================================
  // MEMUAT ULANG DATA DASHBOARD
  // =========================================================

  Future<void> _muatUlang() async {
    setState(() {
      _ringkasanFuture = _ambilRingkasanProduk();
    });

    try {
      await _ringkasanFuture;
    } catch (_) {
      // Error ditampilkan melalui FutureBuilder.
    }
  }

  // =========================================================
  // NAVIGASI KE HALAMAN STOK
  // =========================================================

  void _bukaHalamanStok() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const StokProdukScreen()),
    );
  }

  // =========================================================
  // NAVIGASI KE LAPORAN PENJUALAN
  // =========================================================

  void _bukaLaporanPenjualan() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => LaporanPenjualanScreen()),
    );
  }

  // =========================================================
  // NAVIGASI KE PENGATURAN AKUN
  // =========================================================

  void _bukaPengaturanAkun() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PengaturanAkunScreen()),
    );
  }

  // =========================================================
  // NAVIGASI KE TOKO SAYA
  // =========================================================

  Future<void> _bukaTokoSaya() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const TokoSayaScreen()),
    );

    if (!mounted) return;

    // Muat ulang ringkasan ketika kembali dari Toko Saya.
    setState(() {
      _ringkasanFuture = _ambilRingkasanProduk();
    });
  }

  void _bukaChatMasuk() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChatMasukScreen()),
    );
  }

  // =========================================================
  // FORMAT RUPIAH
  // =========================================================

  String _formatRupiah(int nilai) {
    final angka = nilai.toString();

    final hasil = angka.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'Rp $hasil';
  }

  // =========================================================
  // TAMPILAN DASHBOARD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Container(
      color: latar,
      child: RefreshIndicator(
        color: hijau,
        onRefresh: _muatUlang,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            // HEADER DASHBOARD.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: hijau,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dashboard Penjual',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Pantau produk, pesanan, dan penjualan toko Anda.',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            _judulBagian('Ringkasan Toko'),

            // =================================================
            // KARTU RINGKASAN
            // =================================================
            FutureBuilder<Map<String, int>>(
              future: _ringkasanFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(
                      child: CircularProgressIndicator(color: hijau),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 30,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Data dashboard gagal dimuat.',
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: _muatUlang,
                          child: const Text(
                            'Coba Lagi',
                            style: TextStyle(color: hijau),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final data =
                    snapshot.data ??
                    {
                      'totalProduk': 0,
                      'totalStok': 0,
                      'pesananBaru': 0,
                      'totalPenjualan': 0,
                    };

                return Column(
                  children: [
                    // BARIS PERTAMA.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _kartuRingkasan(
                            ikon: Icons.inventory_2_outlined,
                            judul: 'Total Produk',
                            nilai: '${data['totalProduk'] ?? 0}',
                            aksi: widget.onKelolaProduk,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _kartuRingkasan(
                            ikon: Icons.inventory_outlined,
                            judul: 'Total Stok',
                            nilai: '${data['totalStok'] ?? 0} unit',
                            aksi: _bukaHalamanStok,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // BARIS KEDUA.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _kartuRingkasan(
                            ikon: Icons.shopping_bag_outlined,
                            judul: 'Pesanan Baru',
                            nilai: '${data['pesananBaru'] ?? 0}',
                            aksi: widget.onPesananMasuk,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _kartuRingkasan(
                            ikon: Icons.trending_up,
                            judul: 'Total Penjualan',
                            nilai: _formatRupiah(data['totalPenjualan'] ?? 0),
                            aksi: _bukaLaporanPenjualan,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 20),

            _judulBagian('Menu Penjual'),
            // MENU CHAT PEMBELI.
            _kartuMenu(
              ikon: Icons.chat_bubble_outline,
              judul: 'Chat Pembeli',
              deskripsi: 'Lihat dan balas pesan dari pembeli.',
              aksi: _bukaChatMasuk,
            ),

            // MENU KELOLA PRODUK.
            _kartuMenu(
              ikon: Icons.inventory_2_outlined,
              judul: 'Kelola Produk',
              deskripsi: 'Tambah, ubah, dan kelola produk toko.',
              aksi: widget.onKelolaProduk,
            ),

            // MENU PESANAN MASUK.
            _kartuMenu(
              ikon: Icons.shopping_bag_outlined,
              judul: 'Pesanan Masuk',
              deskripsi: 'Lihat dan kelola pesanan pembeli.',
              aksi: widget.onPesananMasuk,
            ),

            // MENU LAPORAN PENJUALAN.
            _kartuMenu(
              ikon: Icons.bar_chart_outlined,
              judul: 'Laporan Penjualan',
              deskripsi: 'Lihat laporan penjualan toko.',
              aksi: _bukaLaporanPenjualan,
            ),

            // MENU PROFIL TOKO: TERHUBUNG KE TOKO SAYA.
            _kartuMenu(
              ikon: Icons.storefront_outlined,
              judul: 'Profil Toko',
              deskripsi: 'Kelola nama dan informasi toko.',
              aksi: _bukaTokoSaya,
            ),

            // MENU PENGATURAN AKUN.
            _kartuMenu(
              ikon: Icons.settings_outlined,
              judul: 'Pengaturan Akun',
              deskripsi: 'Kelola pengaturan akun penjual.',
              aksi: _bukaPengaturanAkun,
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // JUDUL BAGIAN
  // =========================================================

  Widget _judulBagian(String judul) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          judul,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: hijau,
          ),
        ),
      ),
    );
  }

  // =========================================================
  // KARTU RINGKASAN
  // =========================================================

  Widget _kartuRingkasan({
    required IconData ikon,
    required String judul,
    required String nilai,
    required VoidCallback aksi,
  }) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE7ECE8)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aksi,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ikon, color: hijau, size: 26),
              const SizedBox(height: 12),
              Text(
                judul,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 6),
              Text(
                nilai,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: hijau,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // KARTU MENU
  // =========================================================

  Widget _kartuMenu({
    required IconData ikon,
    required String judul,
    required String deskripsi,
    required VoidCallback aksi,
  }) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE7ECE8)),
      ),
      child: ListTile(
        onTap: aksi,
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE0F2E9),
          child: Icon(ikon, color: hijau),
        ),
        title: Text(
          judul,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        subtitle: Text(deskripsi, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
      ),
    );
  }
}
