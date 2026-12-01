import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'detail_produk_screen.dart';
import 'cart_screen.dart';
import 'akun_screen.dart';
import 'kategori_screen.dart';
import 'pesanan_saya_screen.dart';
import 'toko_penjual_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Color primaryColor = Color(0xFF006B42);
  static const Color backgroundColor = Color(0xFFF5F7F6);

  int _selectedIndex = 0;

  String _namaUser = 'Pengguna';
  String _emailUser = '';

  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';

  late Future<List<Map<String, String>>> _produkFuture;

  // ==========================================
  // PRODUK LOKAL CADANGAN
  // ==========================================

  final List<Map<String, String>> products = [
    {
      'name': 'Tas Rajut',
      'nama_produk': 'Tas Rajut',
      'price': 'Rp17.000',
      'harga': '17000',
      'image': 'assets/tas rajut.jpeg',
      'foto_url': '',
      'foto_toko': '',
      'seller_id': '',
      'nama_penjual': 'Penjual UMKM',
      'kategori': 'Kerajinan',
      'stok': '10',
      'deskripsi': '',
      'varian': '',
      'id': '',
    },
    {
      'name': 'Keripik Pisang',
      'nama_produk': 'Keripik Pisang',
      'price': 'Rp10.000',
      'harga': '10000',
      'image': 'assets/rojomolo.jpeg',
      'foto_url': '',
      'foto_toko': '',
      'seller_id': '',
      'nama_penjual': 'Penjual UMKM',
      'kategori': 'Makanan',
      'stok': '10',
      'deskripsi': '',
      'varian': '',
      'id': '',
    },
    {
      'name': 'Kopi Cendana',
      'nama_produk': 'Kopi Cendana',
      'price': 'Rp25.000',
      'harga': '25000',
      'image': 'assets/kopi cendono.jpeg',
      'foto_url': '',
      'foto_toko': '',
      'seller_id': '',
      'nama_penjual': 'Penjual UMKM',
      'kategori': 'Minuman',
      'stok': '10',
      'deskripsi': '',
      'varian': '',
      'id': '',
    },
    {
      'name': 'Stik Kelor',
      'nama_produk': 'Stik Kelor',
      'price': 'Rp12.000',
      'harga': '12000',
      'image': 'assets/tiktik daun kelor.jpeg',
      'foto_url': '',
      'foto_toko': '',
      'seller_id': '',
      'nama_penjual': 'Penjual UMKM',
      'kategori': 'Makanan',
      'stok': '10',
      'deskripsi': '',
      'varian': '',
      'id': '',
    },
  ];

  // ==========================================
  // KATEGORI
  // ==========================================

  final List<Map<String, dynamic>> categories = [
    {'icon': Icons.restaurant_rounded, 'label': 'Makanan'},
    {'icon': Icons.local_drink_rounded, 'label': 'Minuman'},
    {'icon': Icons.brush_rounded, 'label': 'Kerajinan'},
    {'icon': Icons.shopping_bag_rounded, 'label': 'Fashion'},
    {'icon': Icons.more_horiz_rounded, 'label': 'Lainnya'},
  ];

  @override
  void initState() {
    super.initState();

    _getNamaUser();
    _produkFuture = _getProdukTersedia();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================
  // FORMAT HARGA
  // ==========================================

  String _formatHarga(dynamic harga) {
    final int nilai = harga is num
        ? harga.toInt()
        : int.tryParse(harga?.toString() ?? '') ?? 0;

    final String angka = nilai.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'Rp$angka';
  }

  // ==========================================
  // AMBIL DATA USER
  // ==========================================

  Future<void> _getNamaUser() async {
    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;

      if (user == null) {
        debugPrint('USER BELUM LOGIN');
        return;
      }

      final data = await supabase
          .from('profiles')
          .select('id,nama,email')
          .eq('id', user.id)
          .maybeSingle();

      if (!mounted) return;

      if (data != null) {
        setState(() {
          _namaUser = data['nama']?.toString() ?? 'Pengguna';
          _emailUser = data['email']?.toString() ?? user.email ?? '';
        });
      } else {
        setState(() {
          _emailUser = user.email ?? '';
        });
      }
    } catch (e) {
      debugPrint('ERROR AMBIL PROFILE: $e');
    }
  }

  // ==========================================
  // AMBIL PRODUK DARI SUPABASE
  // SEKALIGUS AMBIL NAMA DAN FOTO TOKO
  // ==========================================

  Future<List<Map<String, String>>> _getProdukTersedia() async {
    final supabase = Supabase.instance.client;

    try {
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

      final List<Map<String, dynamic>> produkDatabase =
          List<Map<String, dynamic>>.from(response);

      if (produkDatabase.isEmpty) {
        return products;
      }

      // KUMPULKAN SELLER ID

      final Set<String> sellerIds = produkDatabase
          .map((produk) => produk['seller_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();

      // MAP INFORMASI TOKO

      final Map<String, String> namaPenjualMap = {};
      final Map<String, String> fotoTokoMap = {};

      if (sellerIds.isNotEmpty) {
        try {
          final tokoDatabase = await supabase
              .from('store_settings')
              .select('seller_id,nama_toko,foto_url')
              .inFilter('seller_id', sellerIds.toList());

          for (final toko in tokoDatabase) {
            final sellerId = toko['seller_id']?.toString() ?? '';
            final namaToko = toko['nama_toko']?.toString().trim() ?? '';
            final fotoToko = toko['foto_url']?.toString().trim() ?? '';

            if (sellerId.isNotEmpty) {
              namaPenjualMap[sellerId] = namaToko.isNotEmpty
                  ? namaToko
                  : 'Penjual UMKM';

              fotoTokoMap[sellerId] = fotoToko;
            }
          }
        } catch (e) {
          debugPrint('ERROR AMBIL DATA TOKO: $e');
        }
      }

      // GABUNGKAN PRODUK DENGAN INFORMASI TOKO

      return produkDatabase.map((produk) {
        final sellerId = produk['seller_id']?.toString() ?? '';
        final namaProduk = produk['nama_produk']?.toString() ?? '';
        final harga = produk['harga'];
        final fotoUrl = produk['foto_url']?.toString() ?? '';
        final varian = produk['varian'];

        final namaPenjual = namaPenjualMap[sellerId] ?? 'Penjual UMKM';
        final fotoToko = fotoTokoMap[sellerId] ?? '';

        return <String, String>{
          'id': produk['id']?.toString() ?? '',
          'seller_id': sellerId,
          'nama_produk': namaProduk,
          'name': namaProduk,
          'kategori': produk['kategori']?.toString() ?? '',
          'harga': harga?.toString() ?? '0',
          'price': _formatHarga(harga),
          'stok': produk['stok']?.toString() ?? '0',
          'deskripsi': produk['deskripsi']?.toString() ?? '',
          'foto_url': fotoUrl,
          'image': fotoUrl,
          'foto_toko': fotoToko,
          'nama_penjual': namaPenjual,
          'varian': varian == null
              ? ''
              : varian is String
              ? varian
              : varian.toString(),
          'created_at': produk['created_at']?.toString() ?? '',
        };
      }).toList();
    } catch (e) {
      debugPrint('ERROR AMBIL PRODUK: $e');
      return products;
    }
  }

  // ==========================================
  // REFRESH PRODUK
  // ==========================================

  Future<void> _refreshProduk() async {
    final future = _getProdukTersedia();

    if (!mounted) return;

    setState(() {
      _produkFuture = future;
    });

    await future;
  }

  // ==========================================
  // BOTTOM NAVIGATION
  // ==========================================

  void _onBottomNavigationTap(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  // ==========================================
  // BUKA KATEGORI
  // ==========================================

  void _openCategory(String kategori) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => KategoriScreen(kategori: kategori),
      ),
    );
  }

  // ==========================================
  // BUKA DETAIL PRODUK
  // ==========================================

  void _openProduct(Map<String, String> product) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetailProductScreen(product: product),
      ),
    );
  }

  // ==========================================
  // BUKA TOKO PENJUAL
  // ==========================================

  void _openToko(String sellerId, String namaPenjual) {
    if (sellerId.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            TokoPenjualScreen(sellerId: sellerId, namaPenjual: namaPenjual),
      ),
    );
  }

  // ==========================================
  // GAMBAR PRODUK
  // ==========================================

  Widget _buildProductImage(Map<String, String> item) {
    final imageUrl = item['foto_url'] ?? '';
    final imagePath = item['image'] ?? '';

    if (imageUrl.isNotEmpty) {
      return Image.network(
        imageUrl,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _gambarKosong();
        },
      );
    }

    if (imagePath.isNotEmpty) {
      return Image.asset(
        imagePath,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return _gambarKosong();
        },
      );
    }

    return _gambarKosong();
  }

  Widget _gambarKosong() {
    return Container(
      width: double.infinity,
      color: Colors.grey.shade200,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: Colors.grey,
        size: 35,
      ),
    );
  }

  // ==========================================
  // FOTO TOKO PENJUAL
  // ==========================================

  Widget _buildFotoToko(Map<String, String> item) {
    final fotoToko = item['foto_toko'] ?? '';

    return CircleAvatar(
      radius: 12,
      backgroundColor: primaryColor.withValues(alpha: 0.1),
      child: ClipOval(
        child: fotoToko.isNotEmpty
            ? Image.network(
                fotoToko,
                width: 24,
                height: 24,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.storefront_outlined,
                    size: 14,
                    color: primaryColor,
                  );
                },
              )
            : const Icon(
                Icons.storefront_outlined,
                size: 14,
                color: primaryColor,
              ),
      ),
    );
  }

  // ==========================================
  // KARTU PRODUK REDESIGN
  // ==========================================

  Widget _buildProductCard(Map<String, String> item) {
    final name = item['name'] ?? '';
    final price = item['price'] ?? '';
    final sellerId = item['seller_id'] ?? '';
    final namaPenjual = item['nama_penjual'] ?? 'Penjual UMKM';

    return GestureDetector(
      onTap: () => _openProduct(item),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.035),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 6,
              child: SizedBox(
                width: double.infinity,
                child: _buildProductImage(item),
              ),
            ),
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      price,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        _buildFotoToko(item),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            namaPenjual,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (sellerId.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: () => _openToko(sellerId, namaPenjual),
                          child: const Padding(
                            padding: EdgeInsets.only(top: 5),
                            child: Text(
                              'Lihat Toko →',
                              style: TextStyle(
                                fontSize: 10,
                                color: primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // BANNER PROMOSI
  // ==========================================

  Widget _buildPromoBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF006B42), Color(0xFF26966B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dukung Produk Lokal!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Temukan produk UMKM berkualitas '
                  'dari berbagai daerah.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 13),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Jelajahi Sekarang',
                    style: TextStyle(
                      color: primaryColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.shopping_bag_rounded, size: 65, color: Colors.white),
        ],
      ),
    );
  }

  // ==========================================
  // ITEM KATEGORI
  // ==========================================

  Widget _buildCategoryItem(Map<String, dynamic> cat) {
    final String nama = cat['label']?.toString() ?? '';

    return GestureDetector(
      onTap: () => _openCategory(nama),
      child: SizedBox(
        width: 70,
        child: Column(
          children: [
            Container(
              width: 55,
              height: 55,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5EF),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(
                cat['icon'] as IconData? ?? Icons.category,
                color: primaryColor,
                size: 25,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              nama,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // HOME CONTENT REDESIGN
  // ==========================================

  Widget _buildHomeContent() {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refreshProduk,
        color: primaryColor,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HEADER NAYORA
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'NAYORA',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Halo, $_namaUser 👋',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5EF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      color: primaryColor,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // PENCARIAN PRODUK
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value.trim().toLowerCase();
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Cari produk UMKM...',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade400,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: primaryColor,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                            },
                            icon: const Icon(Icons.close),
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),

              const SizedBox(height: 22),

              // BANNER PROMOSI
              _buildPromoBanner(),

              const SizedBox(height: 25),

              // KATEGORI
              const Text(
                'Kategori Pilihan',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF26352D),
                ),
              ),

              const SizedBox(height: 14),

              SizedBox(
                height: 88,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (context, index) {
                    return const SizedBox(width: 12);
                  },
                  itemBuilder: (context, index) {
                    return _buildCategoryItem(categories[index]);
                  },
                ),
              ),

              const SizedBox(height: 25),

              // JUDUL PRODUK
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Produk Terbaru',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF26352D),
                    ),
                  ),
                  GestureDetector(
                    onTap: _refreshProduk,
                    child: const Text(
                      'Muat Ulang',
                      style: TextStyle(
                        fontSize: 11,
                        color: primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // GRID PRODUK
              FutureBuilder<List<Map<String, String>>>(
                future: _produkFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(30),
                        child: CircularProgressIndicator(color: primaryColor),
                      ),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        children: [
                          const Text('Produk belum dapat dimuat.'),
                          TextButton(
                            onPressed: _refreshProduk,
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    );
                  }

                  final semuaProduk = snapshot.data ?? products;

                  // FILTER PENCARIAN

                  final hasilPencarian = semuaProduk.where((item) {
                    final nama = (item['name'] ?? '').toLowerCase();
                    final kategori = (item['kategori'] ?? '').toLowerCase();
                    final penjual = (item['nama_penjual'] ?? '').toLowerCase();

                    return nama.contains(_searchQuery) ||
                        kategori.contains(_searchQuery) ||
                        penjual.contains(_searchQuery);
                  }).toList();

                  if (hasilPencarian.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(25),
                        child: Text('Produk tidak ditemukan.'),
                      ),
                    );
                  }

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: hasilPencarian.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 14,
                          childAspectRatio: 0.62,
                        ),
                    itemBuilder: (context, index) {
                      return _buildProductCard(hasilPencarian[index]);
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // BUILD UTAMA
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,

      body: IndexedStack(
        index: _selectedIndex,
        children: [
          // INDEX 0: HOME
          _buildHomeContent(),

          // INDEX 1: KERANJANG
          CartScreen(
            onBackToHome: () {
              setState(() {
                _selectedIndex = 0;
              });
            },
          ),

          // INDEX 2: PESANAN
          const PesananSayaScreen(),

          // INDEX 3: AKUN
          AkunScreen(
            nama: _namaUser,
            email: _emailUser,
            showScaffold: false,
            onProfileUpdated: _getNamaUser,
          ),
        ],
      ),

      // ==========================================
      // BOTTOM NAVIGATION
      // ==========================================
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onBottomNavigationTap,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.grey,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        elevation: 8,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.shopping_cart_outlined),
            activeIcon: Icon(Icons.shopping_cart_rounded),
            label: 'Keranjang',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long_rounded),
            label: 'Pesanan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Akun',
          ),
        ],
      ),
    );
  }
}
