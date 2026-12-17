import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StokProdukScreen extends StatefulWidget {
  const StokProdukScreen({super.key});

  @override
  State<StokProdukScreen> createState() => _StokProdukScreenState();
}

class _StokProdukScreenState extends State<StokProdukScreen> {
  static const Color hijau = Color(0xFF006B42);
  static const Color latar = Color(0xFFF5F7F6);

  late Future<List<Map<String, dynamic>>> _produkFuture;

  final TextEditingController _cariController = TextEditingController();

  String _kataKunci = '';
  String _filterStok = 'Semua';

  @override
  void initState() {
    super.initState();
    _produkFuture = _ambilProduk();
  }

  @override
  void dispose() {
    _cariController.dispose();
    super.dispose();
  }

  // ==========================================
  // MENGAMBIL PRODUK PENJUAL
  // ==========================================

  Future<List<Map<String, dynamic>>> _ambilProduk() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Sesi login tidak ditemukan. Silakan login kembali.');
    }

    final response = await supabase
        .from('products')
        .select('*')
        .eq('seller_id', user.id)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ==========================================
  // MUAT ULANG DATA
  // ==========================================

  Future<void> _muatUlang() async {
    final futureBaru = _ambilProduk();

    setState(() {
      _produkFuture = futureBaru;
    });

    try {
      await futureBaru;
    } catch (_) {
      // Error ditampilkan oleh FutureBuilder.
    }
  }

  // ==========================================
  // NAMA PRODUK
  // ==========================================

  String _namaProduk(Map<String, dynamic> produk) {
    return (produk['nama_produk'] ??
            produk['nama'] ??
            produk['name'] ??
            produk['judul'] ??
            'Produk tanpa nama')
        .toString();
  }

  // ==========================================
  // KATEGORI
  // ==========================================

  String _kategoriProduk(Map<String, dynamic> produk) {
    return (produk['kategori'] ?? 'Lainnya').toString();
  }

  // ==========================================
  // JUMLAH STOK
  // ==========================================

  int _jumlahStok(Map<String, dynamic> produk) {
    final dynamic nilai = produk['stok'];

    if (nilai is num) {
      return nilai.toInt();
    }

    return int.tryParse(nilai?.toString() ?? '') ?? 0;
  }

  // ==========================================
  // FOTO PRODUK
  // ==========================================

  String _gambarProduk(Map<String, dynamic> produk) {
    final fotoUtama = produk['foto_url']?.toString().trim() ?? '';

    if (fotoUtama.isNotEmpty) {
      return fotoUtama;
    }

    // Mendukung produk yang menggunakan foto_urls.
    final fotoList = produk['foto_urls'];

    if (fotoList is List && fotoList.isNotEmpty) {
      return fotoList.first.toString().trim();
    }

    return (produk['foto_produk'] ??
            produk['gambar_produk'] ??
            produk['gambar'] ??
            produk['image'] ??
            '')
        .toString()
        .trim();
  }

  // ==========================================
  // FORMAT RUPIAH
  // ==========================================

  String _formatRupiah(dynamic nilai) {
    final double harga = nilai is num
        ? nilai.toDouble()
        : double.tryParse(nilai?.toString().replaceAll(',', '.') ?? '') ?? 0;

    final angka = harga.toInt().toString();

    final hasil = angka.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'Rp $hasil';
  }

  // ==========================================
  // STATUS STOK
  // ==========================================

  String _statusStok(int stok) {
    if (stok <= 0) {
      return 'Stok Habis';
    } else if (stok <= 5) {
      return 'Stok Menipis';
    }

    return 'Stok Tersedia';
  }

  Color _warnaStatus(int stok) {
    if (stok <= 0) {
      return Colors.red.shade700;
    } else if (stok <= 5) {
      return Colors.orange.shade800;
    }

    return hijau;
  }

  IconData _ikonStatus(int stok) {
    if (stok <= 0) {
      return Icons.error_outline_rounded;
    } else if (stok <= 5) {
      return Icons.warning_amber_rounded;
    }

    return Icons.check_circle_outline_rounded;
  }

  // ==========================================
  // FILTER PRODUK
  // ==========================================

  List<Map<String, dynamic>> _filterProduk(List<Map<String, dynamic>> produk) {
    return produk.where((item) {
      final nama = _namaProduk(item).toLowerCase();
      final stok = _jumlahStok(item);

      final cocokNama = nama.contains(_kataKunci.toLowerCase());

      bool cocokStok = true;

      if (_filterStok == 'Habis') {
        cocokStok = stok <= 0;
      } else if (_filterStok == 'Menipis') {
        cocokStok = stok > 0 && stok <= 5;
      } else if (_filterStok == 'Tersedia') {
        cocokStok = stok > 5;
      }

      return cocokNama && cocokStok;
    }).toList();
  }

  // ==========================================
  // KARTU RINGKASAN
  // ==========================================

  Widget _kartuRingkasan({
    required String judul,
    required String nilai,
    required String keterangan,
    required IconData ikon,
    required Color warna,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.13)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: warna.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(ikon, color: warna, size: 18),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            nilai,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: warna,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            judul,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            keterangan,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: Colors.black45),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // RINGKASAN STOK
  // ==========================================

  Widget _bagianRingkasan({
    required int totalStok,
    required int jumlahProduk,
    required int stokMenipis,
    required int stokHabis,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [hijau, Color(0xFF078654)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    color: Colors.white,
                    size: 25,
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Total Seluruh Stok',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '$totalStok unit',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Tersedia pada $jumlahProduk jenis produk',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),

        const SizedBox(height: 13),
        GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            // Pertahankan keempat kartu ringkasan yang sudah ada.
            _kartuRingkasan(
              judul: 'Total Produk',
              nilai: '$jumlahProduk',
              keterangan: 'Jenis produk',
              ikon: Icons.inventory_2_outlined,
              warna: hijau,
            ),
            _kartuRingkasan(
              judul: 'Stok Menipis',
              nilai: '$stokMenipis',
              keterangan: 'Perlu diperhatikan',
              ikon: Icons.warning_amber_rounded,
              warna: Colors.orange.shade800,
            ),
            _kartuRingkasan(
              judul: 'Stok Habis',
              nilai: '$stokHabis',
              keterangan: 'Perlu ditambahkan',
              ikon: Icons.remove_shopping_cart_outlined,
              warna: Colors.red.shade700,
            ),
            _kartuRingkasan(
              judul: 'Stok Tersedia',
              nilai: '${jumlahProduk - stokMenipis - stokHabis}',
              keterangan: 'Stok lebih dari 5',
              ikon: Icons.check_circle_outline,
              warna: hijau,
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // PENCARIAN
  // ==========================================

  Widget _bagianPencarian() {
    return TextField(
      controller: _cariController,
      onChanged: (value) {
        setState(() {
          _kataKunci = value;
        });
      },
      decoration: InputDecoration(
        hintText: 'Cari nama produk...',
        hintStyle: const TextStyle(fontSize: 12, color: Colors.black38),
        prefixIcon: const Icon(Icons.search_rounded, color: hijau),
        suffixIcon: _kataKunci.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _cariController.clear();
                  setState(() {
                    _kataKunci = '';
                  });
                },
                icon: const Icon(Icons.close),
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.15)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: hijau, width: 1.3),
        ),
      ),
    );
  }

  // ==========================================
  // FILTER STATUS
  // ==========================================

  Widget _bagianFilter() {
    final pilihan = ['Semua', 'Tersedia', 'Menipis', 'Habis'];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: pilihan.map((filter) {
          final aktif = _filterStok == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(filter),
              selected: aktif,
              onSelected: (selected) {
                if (!selected) return;

                setState(() {
                  _filterStok = filter;
                });
              },
              selectedColor: hijau,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: aktif ? Colors.white : Colors.black54,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(color: aktif ? hijau : Colors.grey.shade300),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ==========================================
  // TAMPILAN KOSONG
  // ==========================================

  Widget _tampilanKosong({
    required String judul,
    required String keterangan,
    IconData ikon = Icons.inventory_outlined,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 35, horizontal: 20),
      child: Column(
        children: [
          Icon(ikon, size: 55, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            judul,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            keterangan,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.black45,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // HALAMAN UTAMA
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: latar,
      appBar: AppBar(
        backgroundColor: hijau,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Persediaan Stok',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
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
        future: _produkFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: hijau));
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Data stok gagal dimuat.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _muatUlang,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hijau,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final produk = snapshot.data ?? [];

          int totalStok = 0;
          int stokMenipis = 0;
          int stokHabis = 0;

          for (final item in produk) {
            final stok = _jumlahStok(item);

            totalStok += stok;

            if (stok <= 0) {
              stokHabis++;
            } else if (stok <= 5) {
              stokMenipis++;
            }
          }

          final produkTersaring = _filterProduk(produk);

          return RefreshIndicator(
            color: hijau,
            onRefresh: _muatUlang,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                // RINGKASAN
                _bagianRingkasan(
                  totalStok: totalStok,
                  jumlahProduk: produk.length,
                  stokMenipis: stokMenipis,
                  stokHabis: stokHabis,
                ),

                const SizedBox(height: 24),

                // JUDUL
                const Text(
                  'Stok Setiap Produk',
                  style: TextStyle(
                    color: hijau,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                // PENCARIAN
                _bagianPencarian(),

                const SizedBox(height: 12),

                // FILTER
                _bagianFilter(),

                const SizedBox(height: 12),

                if (produk.isEmpty)
                  _tampilanKosong(
                    judul: 'Belum Ada Produk',
                    keterangan:
                        'Produk yang kamu tambahkan akan muncul di sini.',
                  )
                else if (produkTersaring.isEmpty)
                  _tampilanKosong(
                    judul: 'Produk Tidak Ditemukan',
                    keterangan:
                        'Tidak ada produk yang sesuai dengan pencarian '
                        'atau filter stok.',
                    ikon: Icons.search_off_rounded,
                  )
                else ...[
                  Text(
                    '${produkTersaring.length} produk ditemukan',
                    style: const TextStyle(fontSize: 11, color: Colors.black45),
                  ),
                  const SizedBox(height: 10),

                  ...produkTersaring.map(_kartuProduk),
                ],

                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // KARTU PRODUK
  // ==========================================

  Widget _kartuProduk(Map<String, dynamic> produk) {
    final nama = _namaProduk(produk);
    final stok = _jumlahStok(produk);
    final gambar = _gambarProduk(produk);
    final harga = produk['harga'];
    final warna = _warnaStatus(stok);

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.13)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 7,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // FOTO PRODUK
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: SizedBox(
              width: 78,
              height: 85,
              child:
                  gambar.startsWith('https://') || gambar.startsWith('http://')
                  ? Image.network(
                      gambar,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return _placeholderGambar();
                      },
                    )
                  : _placeholderGambar(),
            ),
          ),

          const SizedBox(width: 12),

          // INFORMASI PRODUK
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nama,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  _kategoriProduk(produk),
                  style: const TextStyle(color: Colors.black45, fontSize: 10),
                ),

                if (harga != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    _formatRupiah(harga),
                    style: const TextStyle(
                      color: hijau,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],

                const SizedBox(height: 8),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: warna.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_ikonStatus(stok), color: warna, size: 12),
                      const SizedBox(width: 4),
                      Text(
                        _statusStok(stok),
                        style: TextStyle(
                          color: warna,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // JUMLAH STOK
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$stok',
                style: TextStyle(
                  color: warna,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Text(
                'unit',
                style: TextStyle(color: Colors.black45, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PLACEHOLDER FOTO
  // ==========================================

  Widget _placeholderGambar() {
    return Container(
      color: const Color(0xFFE0F2E9),
      alignment: Alignment.center,
      child: const Icon(Icons.inventory_2_outlined, color: hijau, size: 30),
    );
  }
}
