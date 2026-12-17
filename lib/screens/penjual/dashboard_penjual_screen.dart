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
  static const Color coral = Color(0xFFE2725B);

  late Future<Map<String, int>> _ringkasanFuture;
  late Future<Map<String, dynamic>?> _infoTokoFuture;

  @override
  void initState() {
    super.initState();
    _ringkasanFuture = _ambilRingkasanProduk();
    _infoTokoFuture = _ambilInfoToko();
  }

  Future<Map<String, int>> _ambilRingkasanProduk() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    final produk = await Supabase.instance.client
        .from('products')
        .select('id, stok')
        .eq('seller_id', user.id);

    int totalStok = 0;

    for (final item in produk) {
      totalStok += (item['stok'] as num?)?.toInt() ?? 0;
    }

    final pesanan = await Supabase.instance.client
        .from('orders')
        .select('status, total_amount')
        .eq('seller_id', user.id);

    int pesananBaru = 0;
    int totalPenjualan = 0;

    for (final item in pesanan) {
      final status = item['status']?.toString().toLowerCase();

      if (status == 'pending') {
        pesananBaru++;
      }

      if (status == 'completed') {
        totalPenjualan += (item['total_amount'] as num?)?.toInt() ?? 0;
      }
    }

    return {
      'totalProduk': produk.length,
      'totalStok': totalStok,
      'pesananBaru': pesananBaru,
      'totalPenjualan': totalPenjualan,
    };
  }

  Future<Map<String, dynamic>?> _ambilInfoToko() async {
    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) return null;

    final data = await Supabase.instance.client
        .from('store_settings')
        .select('nama_toko, foto_url')
        .eq('seller_id', user.id)
        .maybeSingle();

    return data;
  }

  Future<void> _muatUlang() async {
    if (!mounted) return;

    setState(() {
      _ringkasanFuture = _ambilRingkasanProduk();
      _infoTokoFuture = _ambilInfoToko();
    });

    await Future.wait([_ringkasanFuture, _infoTokoFuture]);
  }

  void _bukaHalamanStok() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StokProdukScreen()),
    );
  }

  void _bukaLaporanPenjualan() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LaporanPenjualanScreen()),
    );
  }

  void _bukaPengaturanAkun() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PengaturanAkunScreen()),
    );
  }

  Future<void> _bukaTokoSaya() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TokoSayaScreen()),
    );

    if (mounted) {
      await _muatUlang();
    }
  }

  void _bukaChatMasuk() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChatMasukScreen()),
    );
  }

  String _formatRupiah(int nilai) {
    final angka = nilai.toString();
    final buffer = StringBuffer();

    for (int i = 0; i < angka.length; i++) {
      buffer.write(angka[i]);

      final sisa = angka.length - i - 1;

      if (sisa > 0 && sisa % 3 == 0) {
        buffer.write('.');
      }
    }

    return 'Rp ${buffer.toString()}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: latar,
      body: RefreshIndicator(
        color: hijau,
        onRefresh: _muatUlang,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _headerDashboard(),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _judulBagian('Ringkasan Toko', 'Pantau perkembangan tokomu'),
                  const SizedBox(height: 14),
                  _bagianRingkasan(),
                  const SizedBox(height: 26),
                  _judulBagian('Menu Penjual', 'Kelola aktivitas tokomu'),
                  const SizedBox(height: 14),
                  _menuGrid(),
                  const SizedBox(height: 22),
                  _kartuInformasi(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerDashboard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      decoration: const BoxDecoration(
        color: hijau,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.storefront_rounded, color: Colors.white, size: 28),
              SizedBox(width: 9),
              Text(
                'NAYORA',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              Spacer(),
              Text(
                'Seller Center',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'Selamat datang kembali!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Kelola tokomu dan pantau penjualanmu.',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 18),
          FutureBuilder<Map<String, dynamic>?>(
            future: _infoTokoFuture,
            builder: (context, snapshot) {
              final namaToko =
                  snapshot.data?['nama_toko']?.toString() ?? 'Toko Saya';

              final fotoUrl = snapshot.data?['foto_url']?.toString() ?? '';

              return InkWell(
                onTap: _bukaTokoSaya,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 25,
                        backgroundColor: hijau.withValues(alpha: 0.12),
                        backgroundImage: fotoUrl.isNotEmpty
                            ? NetworkImage(fotoUrl)
                            : null,
                        child: fotoUrl.isEmpty
                            ? const Icon(Icons.store_rounded, color: hijau)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              namaToko,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: hijau,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Kelola tokomu di NAYORA',
                              style: TextStyle(
                                color: Colors.black54,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                        color: hijau,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _judulBagian(String judul, String subjudul) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          judul,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: hijau,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subjudul,
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
      ],
    );
  }

  Widget _bagianRingkasan() {
    return FutureBuilder<Map<String, int>>(
      future: _ringkasanFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 190,
            child: Center(child: CircularProgressIndicator(color: hijau)),
          );
        }

        if (snapshot.hasError) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Text(
                  'Gagal memuat ringkasan toko.',
                  style: TextStyle(color: Colors.red),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _muatUlang,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          );
        }

        final data = snapshot.data ?? {};

        return LayoutBuilder(
          builder: (context, constraints) {
            final lebar = constraints.maxWidth;

            // Mengatur tinggi kartu sesuai lebar layar.
            final tinggiKartu = lebar < 350 ? 155.0 : 145.0;

            return GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,

              // Menggunakan tinggi kartu yang lebih besar.
              childAspectRatio: lebar / (2 * tinggiKartu + 12),

              children: [
                _kartuRingkasan(
                  judul: 'Total Produk',
                  nilai: '${data['totalProduk'] ?? 0}',
                  ikon: Icons.inventory_2_rounded,
                  warna: hijau,
                  onTap: widget.onKelolaProduk,
                ),
                _kartuRingkasan(
                  judul: 'Total Stok',
                  nilai: '${data['totalStok'] ?? 0}',
                  ikon: Icons.warehouse_rounded,
                  warna: Colors.orange,
                  onTap: _bukaHalamanStok,
                ),
                _kartuRingkasan(
                  judul: 'Pesanan Baru',
                  nilai: '${data['pesananBaru'] ?? 0}',
                  ikon: Icons.shopping_bag_rounded,
                  warna: coral,
                  onTap: widget.onPesananMasuk,
                ),
                _kartuRingkasan(
                  judul: 'Total Penjualan',
                  nilai: _formatRupiah(data['totalPenjualan'] ?? 0),
                  ikon: Icons.trending_up_rounded,
                  warna: Colors.blue,
                  onTap: _bukaLaporanPenjualan,
                  ukuranNilai: 15,
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _kartuRingkasan({
    required String judul,
    required String nilai,
    required IconData ikon,
    required Color warna,
    required VoidCallback onTap,
    double ukuranNilai = 23,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: warna.withValues(alpha: 0.16)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.035),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: warna.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(ikon, color: warna, size: 23),
              ),
              const SizedBox(height: 5),
              Text(
                judul,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black54,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  nilai,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: ukuranNilai,
                    color: hijau,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 11,
          mainAxisSpacing: 11,
          childAspectRatio: constraints.maxWidth < 350 ? 0.88 : 0.95,
          children: [
            _kartuMenu(
              'Chat Pembeli',
              Icons.chat_bubble_rounded,
              Colors.blue,
              _bukaChatMasuk,
            ),
            _kartuMenu(
              'Kelola Produk',
              Icons.inventory_2_rounded,
              hijau,
              widget.onKelolaProduk,
            ),
            _kartuMenu(
              'Pesanan Masuk',
              Icons.shopping_bag_rounded,
              coral,
              widget.onPesananMasuk,
            ),
            _kartuMenu(
              'Laporan',
              Icons.bar_chart_rounded,
              Colors.orange,
              _bukaLaporanPenjualan,
            ),
            _kartuMenu(
              'Profil Toko',
              Icons.store_rounded,
              hijau,
              _bukaTokoSaya,
            ),
            _kartuMenu(
              'Pengaturan',
              Icons.settings_rounded,
              Colors.blueGrey,
              _bukaPengaturanAkun,
            ),
          ],
        );
      },
    );
  }

  Widget _kartuMenu(
    String judul,
    IconData ikon,
    Color warna,
    VoidCallback onTap,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.12)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 49,
                height: 49,
                decoration: BoxDecoration(
                  color: warna.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(ikon, size: 27, color: warna),
              ),
              const SizedBox(height: 8),
              Text(
                judul,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kartuInformasi() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_rounded, color: Colors.orange, size: 27),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tips untuk Penjual',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: hijau,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Perbarui informasi produk dan stok secara rutin '
                  'agar pembeli mendapatkan informasi yang akurat.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                    height: 1.5,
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
