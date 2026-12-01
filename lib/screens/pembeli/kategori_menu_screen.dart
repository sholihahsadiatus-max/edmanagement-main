import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'detail_produk_screen.dart';
import 'cart_screen.dart';
import 'akun_screen.dart';

class KategoriMenuScreen extends StatefulWidget {
  const KategoriMenuScreen({super.key});

  @override
  State<KategoriMenuScreen> createState() => _KategoriMenuScreenState();
}

class _KategoriMenuScreenState extends State<KategoriMenuScreen> {
  final Color primaryColor = const Color(0xFF006B42);
  final Color backgroundColor = const Color(0xFFF5F7F6);

  final TextEditingController _searchController = TextEditingController();

  String _kategoriAktif = 'Semua';
  String _searchQuery = '';

  String _namaUser = 'Pengguna';
  String _emailUser = '';

  late Future<List<Map<String, String>>> _produkFuture;

  final List<Map<String, dynamic>> _kategori = [
    {'nama': 'Semua', 'ikon': Icons.grid_view_rounded},
    {'nama': 'Makanan', 'ikon': Icons.restaurant},
    {'nama': 'Minuman', 'ikon': Icons.local_drink},
    {'nama': 'Kerajinan', 'ikon': Icons.brush},
    {'nama': 'Fashion', 'ikon': Icons.shopping_bag},
    {'nama': 'Lainnya', 'ikon': Icons.more_horiz},
  ];

  @override
  void initState() {
    super.initState();

    _produkFuture = _ambilProduk();
    _ambilProfilUser();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================
  // AMBIL PROFIL USER
  // ==========================================
  Future<void> _ambilProfilUser() async {
    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;

      if (user == null) return;

      final data = await supabase
          .from('profiles')
          .select('nama, email')
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) return;

      setState(() {
        _namaUser = data?['nama']?.toString() ?? 'Pengguna';
        _emailUser = data?['email']?.toString() ?? user.email ?? '';
      });
    } catch (e) {
      debugPrint('Gagal mengambil profil pengguna: $e');
    }
  }

  // ==========================================
  // FORMAT HARGA
  // ==========================================
  String _formatHarga(dynamic harga) {
    final int nilai = harga is num
        ? harga.toInt()
        : int.tryParse(
                harga?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '',
              ) ??
              0;

    final angka = nilai.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'Rp$angka';
  }

  // ==========================================
  // AMBIL PRODUK, NAMA TOKO DAN FOTO TOKO
  // ==========================================
  Future<List<Map<String, String>>> _ambilProduk() async {
    final supabase = Supabase.instance.client;

    // Ambil produk
    final response = await supabase
        .from('products')
        .select('''
          id,
          seller_id,
          nama_produk,
          kategori,
          harga,
          stok,
          deskripsi,
          foto_url,
          varian,
          created_at
        ''')
        .gt('stok', 0)
        .order('created_at', ascending: false);

    final data = List<Map<String, dynamic>>.from(response);

    if (data.isEmpty) return [];

    // Ambil ID penjual
    final sellerIds = data
        .map((p) => p['seller_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    // Penyimpanan data toko
    final Map<String, String> namaTokoMap = {};
    final Map<String, String> fotoTokoMap = {};

    if (sellerIds.isNotEmpty) {
      try {
        // Periksa status penjual
        final profiles = await supabase
            .from('profiles')
            .select('id, role, seller_status')
            .inFilter('id', sellerIds);

        final sellerApproved = profiles
            .where(
              (p) =>
                  p['role']?.toString() == 'seller' &&
                  p['seller_status']?.toString() == 'approved',
            )
            .map((p) => p['id'].toString())
            .toList();

        if (sellerApproved.isNotEmpty) {
          // Ambil nama dan foto toko
          final toko = await supabase
              .from('store_settings')
              .select('seller_id, nama_toko, foto_url')
              .inFilter('seller_id', sellerApproved);

          for (final t in toko) {
            final id = t['seller_id']?.toString() ?? '';

            final nama = t['nama_toko']?.toString().trim() ?? '';

            final foto = t['foto_url']?.toString().trim() ?? '';

            if (id.isNotEmpty) {
              namaTokoMap[id] = nama.isNotEmpty ? nama : 'Penjual UMKM';

              fotoTokoMap[id] = foto;
            }
          }
        }
      } catch (e) {
        debugPrint('Gagal mengambil informasi toko: $e');
      }
    }

    // Gabungkan produk dan informasi toko
    return data.map((p) {
      final idPenjual = p['seller_id']?.toString() ?? '';

      final nama = p['nama_produk']?.toString() ?? '';

      final harga = p['harga'];

      final foto = p['foto_url']?.toString() ?? '';

      final varian = p['varian'];

      return <String, String>{
        'id': p['id']?.toString() ?? '',
        'seller_id': idPenjual,
        'nama_produk': nama,
        'name': nama,
        'kategori': p['kategori']?.toString() ?? '',
        'harga': harga?.toString() ?? '0',
        'price': _formatHarga(harga),
        'stok': p['stok']?.toString() ?? '0',
        'deskripsi': p['deskripsi']?.toString() ?? '',
        'foto_url': foto,
        'image': foto,
        'varian': varian == null
            ? ''
            : varian is String
            ? varian
            : varian.toString(),
        'created_at': p['created_at']?.toString() ?? '',

        // Data toko dari store_settings
        'nama_penjual': namaTokoMap[idPenjual] ?? 'Penjual UMKM',
        'foto_toko': fotoTokoMap[idPenjual] ?? '',
      };
    }).toList();
  }

  // ==========================================
  // REFRESH PRODUK
  // ==========================================
  Future<void> _refreshProduk() async {
    final future = _ambilProduk();

    if (!mounted) return;

    setState(() {
      _produkFuture = future;
    });

    await future;
  }

  // ==========================================
  // FILTER KATEGORI
  // ==========================================
  bool _sesuaiKategori(Map<String, String> produk) {
    if (_kategoriAktif == 'Semua') return true;

    final kategoriProduk = (produk['kategori'] ?? '').trim().toLowerCase();

    if (_kategoriAktif == 'Lainnya') {
      const kategoriUtama = ['makanan', 'minuman', 'kerajinan', 'fashion'];

      return !kategoriUtama.contains(kategoriProduk);
    }

    return kategoriProduk == _kategoriAktif.toLowerCase();
  }

  // ==========================================
  // FILTER PENCARIAN
  // ==========================================
  List<Map<String, String>> _filterProduk(List<Map<String, String>> produk) {
    return produk.where((p) {
      final nama = (p['nama_produk'] ?? '').toLowerCase();

      final kategori = (p['kategori'] ?? '').toLowerCase();

      final penjual = (p['nama_penjual'] ?? '').toLowerCase();

      final cocokPencarian =
          nama.contains(_searchQuery) ||
          kategori.contains(_searchQuery) ||
          penjual.contains(_searchQuery);

      return _sesuaiKategori(p) && cocokPencarian;
    }).toList();
  }

  // ==========================================
  // BUKA DETAIL PRODUK
  // ==========================================
  void _bukaDetail(Map<String, String> produk) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailProductScreen(product: produk)),
    );
  }

  // ==========================================
  // BOTTOM NAVIGATION
  // TETAP SEPERTI KODE ASLI
  // ==========================================
  void _onBottomNavigationTap(int index) {
    switch (index) {
      case 0:
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }
        break;

      case 1:
        break;

      case 2:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const CartScreen()),
        );
        break;

      case 3:
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AkunScreen(
              nama: _namaUser,
              email: _emailUser,
              showScaffold: true,
              onProfileUpdated: _ambilProfilUser,
            ),
          ),
        );
        break;
    }
  }

  // ==========================================
  // KARTU KATEGORI
  // ==========================================
  Widget _buildKategori(Map<String, dynamic> item) {
    final nama = item['nama'] as String;
    final ikon = item['ikon'] as IconData;
    final aktif = _kategoriAktif == nama;

    return GestureDetector(
      onTap: () {
        setState(() {
          _kategoriAktif = nama;
        });
      },
      child: SizedBox(
        width: 62,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: aktif ? primaryColor : const Color(0xFFE5F3EB),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                ikon,
                color: aktif ? Colors.white : primaryColor,
                size: 23,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              nama,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: aktif ? FontWeight.w700 : FontWeight.w500,
                color: aktif ? primaryColor : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // GAMBAR PRODUK
  // ==========================================
  Widget _gambarProduk(Map<String, String> produk) {
    final foto = produk['foto_url'] ?? '';

    if (foto.startsWith('http://') || foto.startsWith('https://')) {
      return Image.network(
        foto,
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (context, error, stackTrace) => _gambarKosong(),
      );
    }

    if (foto.startsWith('assets/')) {
      return Image.asset(
        foto,
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (context, error, stackTrace) => _gambarKosong(),
      );
    }

    return _gambarKosong();
  }

  Widget _gambarKosong() {
    return Center(
      child: Icon(Icons.image_outlined, size: 38, color: Colors.grey.shade400),
    );
  }

  // ==========================================
  // FOTO PROFIL TOKO
  // ==========================================
  Widget _buildFotoToko(String foto) {
    if (foto.isEmpty ||
        (!foto.startsWith('http://') && !foto.startsWith('https://'))) {
      return CircleAvatar(
        radius: 12,
        backgroundColor: const Color(0xFFE5F3EB),
        child: Icon(Icons.storefront, size: 14, color: primaryColor),
      );
    }

    return ClipOval(
      child: Image.network(
        foto,
        width: 24,
        height: 24,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return CircleAvatar(
            radius: 12,
            backgroundColor: const Color(0xFFE5F3EB),
            child: Icon(Icons.storefront, size: 14, color: primaryColor),
          );
        },
      ),
    );
  }

  // ==========================================
  // KARTU PRODUK
  // ==========================================
  Widget _buildKartuProduk(Map<String, String> produk) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _bukaDetail(produk),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE9EEEB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  color: const Color(0xFFF8FAF9),
                  child: _gambarProduk(produk),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      produk['nama_produk'] ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF303B34),
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      produk['price'] ?? 'Rp0',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),

                    const SizedBox(height: 8),

                    // FOTO DAN NAMA TOKO
                    Row(
                      children: [
                        _buildFotoToko(produk['foto_toko'] ?? ''),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            produk['nama_penjual'] ?? 'Penjual UMKM',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade600,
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
        ),
      ),
    );
  }

  // ==========================================
  // DAFTAR PRODUK
  // ==========================================
  Widget _buildDaftarProduk() {
    return FutureBuilder<List<Map<String, String>>>(
      future: _produkFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: CircularProgressIndicator(color: primaryColor));
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Produk gagal dimuat.'),
                TextButton(
                  onPressed: _refreshProduk,
                  child: Text(
                    'Coba Lagi',
                    style: TextStyle(color: primaryColor),
                  ),
                ),
              ],
            ),
          );
        }

        final semuaProduk = snapshot.data ?? [];
        final hasil = _filterProduk(semuaProduk);

        if (hasil.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 45,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    semuaProduk.isEmpty
                        ? 'Belum ada produk yang tersedia.'
                        : 'Produk tidak ditemukan.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                ],
              ),
            ),
          );
        }

        return GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
          itemCount: hasil.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.69,
          ),
          itemBuilder: (context, index) {
            return _buildKartuProduk(hasil[index]);
          },
        );
      },
    );
  }

  // ==========================================
  // BUILD
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,

      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF26332D),
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Kategori Produk',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // PENCARIAN
              TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value.trim().toLowerCase();
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Cari produk atau kategori...',
                  hintStyle: const TextStyle(fontSize: 12),
                  prefixIcon: Icon(Icons.search_rounded, color: primaryColor),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();

                            setState(() {
                              _searchQuery = '';
                            });
                          },
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: Color(0xFFE5EBE7)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: Color(0xFFE5EBE7)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide(color: primaryColor),
                  ),
                ),
              ),

              const SizedBox(height: 22),

              const Text(
                'Kategori',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF26332D),
                ),
              ),

              const SizedBox(height: 12),

              // PILIHAN KATEGORI
              SizedBox(
                width: double.infinity,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: _kategori
                      .where((item) => item['nama'] != 'Semua')
                      .map(_buildKategori)
                      .toList(),
                ),
              ),

              const SizedBox(height: 22),

              // JUDUL PRODUK
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _kategoriAktif == 'Semua'
                          ? 'Semua Produk'
                          : 'Produk $_kategoriAktif',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF26332D),
                      ),
                    ),
                  ),
                  Text(
                    'Terbaru',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ],
              ),

              // DAFTAR PRODUK
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refreshProduk,
                  color: primaryColor,
                  child: _buildDaftarProduk(),
                ),
              ),
            ],
          ),
        ),
      ),

      // BOTTOM NAVIGATION TETAP
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 1,
        onTap: _onBottomNavigationTap,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.grey,
        selectedFontSize: 12,
        unselectedFontSize: 12,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.grid_view_outlined),
            activeIcon: Icon(Icons.grid_view),
            label: 'Kategori',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.shopping_cart_outlined),
            activeIcon: Icon(Icons.shopping_cart),
            label: 'Keranjang',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Akun',
          ),
        ],
      ),
    );
  }
}
