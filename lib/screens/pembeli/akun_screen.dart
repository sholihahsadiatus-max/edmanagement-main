import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

import 'edit_akun_screen.dart';
import 'pesanan_saya_screen.dart';
import 'pilih_lokasi_screen.dart';
import 'cart_screen.dart';
import 'riwayat_chat_pembeli_screen.dart';

class AkunScreen extends StatefulWidget {
  final String? nama;
  final String? email;
  final bool showScaffold;
  final VoidCallback? onProfileUpdated;
  final ValueChanged<int>? onBottomNavTap;

  const AkunScreen({
    super.key,
    this.nama,
    this.email,
    this.showScaffold = true,
    this.onProfileUpdated,
    this.onBottomNavTap,
  });

  @override
  State<AkunScreen> createState() => _AkunScreenState();
}

class _AkunScreenState extends State<AkunScreen> {
  static const Color primaryColor = Color(0xFF006B42);
  static const Color backgroundColor = Color(0xFFF5F7F6);

  final SupabaseClient _supabase = Supabase.instance.client;
  final ImagePicker _picker = ImagePicker();

  String _nama = 'Pengguna';
  String _email = '';
  String? _fotoProfil;
  String _role = 'buyer';

  bool _isLoading = true;
  bool _isUploadingFoto = false;

  @override
  void initState() {
    super.initState();

    _nama = widget.nama ?? 'Pengguna';
    _email = widget.email ?? '';

    _loadDataAkun();
  }

  // =========================================================
  // MEMUAT DATA AKUN
  // =========================================================

  Future<void> _loadDataAkun() async {
    final user = _supabase.auth.currentUser;

    debugPrint('========== DEBUG AKUN ==========');
    debugPrint('USER LOGIN ID: ${user?.id}');
    debugPrint('USER LOGIN EMAIL: ${user?.email}');

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final profile = await _supabase
          .from('profiles')
          .select('nama,email,foto_profil,role')
          .eq('id', user.id)
          .maybeSingle();

      if (profile != null) {
        String nama = (profile['nama'] ?? 'Pengguna').toString();

        final email = (profile['email'] ?? user.email ?? '').toString();

        String? fotoProfil = profile['foto_profil']?.toString();

        final role = (profile['role'] ?? 'buyer')
            .toString()
            .trim()
            .toLowerCase();

        debugPrint('ROLE AKUN: $role');

        // Jika akun penjual, gunakan nama dan foto toko.
        if (role == 'seller' || role == 'penjual') {
          try {
            final toko = await _supabase
                .from('store_settings')
                .select('seller_id,nama_toko,foto_url')
                .eq('seller_id', user.id)
                .maybeSingle();

            debugPrint('DATA TOKO SUPABASE: $toko');

            if (toko != null) {
              final namaToko = (toko['nama_toko'] ?? '').toString().trim();

              final fotoToko = (toko['foto_url'] ?? '').toString().trim();

              if (namaToko.isNotEmpty) {
                nama = namaToko;
              }

              if (fotoToko.isNotEmpty) {
                fotoProfil = fotoToko;
              }
            }
          } catch (e) {
            debugPrint('ERROR MENGAMBIL DATA TOKO: $e');
          }
        }

        if (!mounted) return;

        setState(() {
          _nama = nama;
          _email = email;
          _fotoProfil = fotoProfil;
          _role = role;
        });
      } else {
        if (!mounted) return;

        setState(() {
          _nama = widget.nama ?? 'Pengguna';
          _email = user.email ?? widget.email ?? '';
          _role = 'buyer';
          _fotoProfil = null;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('GAGAL MEMUAT PROFIL: $e');
      debugPrint('$stackTrace');
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // =========================================================
  // MEMILIH DAN MENGUNGGAH FOTO PROFIL
  // =========================================================

  Future<void> _ubahFotoProfil() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      _tampilkanPesan('Silakan login terlebih dahulu.');
      return;
    }

    if (_isUploadingFoto) return;

    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 800,
      );

      if (image == null) return;

      if (!mounted) return;

      setState(() {
        _isUploadingFoto = true;
      });

      final Uint8List fotoBytes = await image.readAsBytes();

      final filePath =
          '${user.id}/foto_profil_${DateTime.now().millisecondsSinceEpoch}.jpg';

      await _supabase.storage
          .from('foto-profil')
          .uploadBinary(
            filePath,
            fotoBytes,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
            ),
          );

      final fotoUrl = _supabase.storage
          .from('foto-profil')
          .getPublicUrl(filePath);

      // Update foto profil.
      await _supabase
          .from('profiles')
          .update({'foto_profil': fotoUrl})
          .eq('id', user.id);

      // Jika penjual, foto toko ikut diperbarui.
      if (_role == 'seller' || _role == 'penjual') {
        try {
          await _supabase
              .from('store_settings')
              .update({'foto_url': fotoUrl})
              .eq('seller_id', user.id);

          debugPrint('FOTO TOKO BERHASIL DIPERBARUI');
        } catch (e) {
          debugPrint('GAGAL UPDATE FOTO TOKO: $e');
        }
      }

      if (!mounted) return;

      setState(() {
        _fotoProfil = fotoUrl;
      });

      widget.onProfileUpdated?.call();

      _tampilkanPesan('Foto profil berhasil diperbarui.');
    } catch (e, stackTrace) {
      debugPrint('GAGAL UPLOAD FOTO PROFIL: $e');
      debugPrint('$stackTrace');

      if (!mounted) return;

      _tampilkanPesan('Gagal mengunggah foto profil: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingFoto = false;
        });
      }
    }
  }

  // =========================================================
  // MENAMPILKAN PESAN
  // =========================================================

  void _tampilkanPesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  // =========================================================
  // FOTO PROFIL
  // =========================================================

  Widget _buildFotoProfil() {
    final foto = _fotoProfil;

    return InkWell(
      onTap: _isUploadingFoto ? null : _ubahFotoProfil,
      borderRadius: BorderRadius.circular(50),
      child: Stack(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: primaryColor.withValues(alpha: 0.1),
            child: ClipOval(
              child: foto != null && foto.isNotEmpty
                  ? Image.network(
                      foto,
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.person_outline,
                          color: primaryColor,
                          size: 36,
                        );
                      },
                    )
                  : const Icon(
                      Icons.person_outline,
                      color: primaryColor,
                      size: 36,
                    ),
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: const BoxDecoration(
                color: primaryColor,
                shape: BoxShape.circle,
              ),
              child: _isUploadingFoto
                  ? const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.camera_alt, size: 13, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // EDIT AKUN
  // =========================================================

  Future<void> _editAkun() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => EditAkunScreen()),
    );

    if (!mounted) return;

    await _loadDataAkun();

    widget.onProfileUpdated?.call();
  }

  // =========================================================
  // PESANAN SAYA
  // =========================================================

  Future<void> _bukaPesanan() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PesananSayaScreen()),
    );

    if (!mounted) return;

    await _loadDataAkun();
  }

  // =========================================================
  // KERANJANG
  // =========================================================

  Future<void> _bukaKeranjang() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => CartScreen()),
    );

    if (!mounted) return;

    await _loadDataAkun();
  }

  // =========================================================
  // RIWAYAT CHAT PEMBELI
  // =========================================================

  Future<void> _bukaRiwayatChat() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const RiwayatChatPembeliScreen()),
    );

    if (!mounted) return;

    await _loadDataAkun();
  }

  // =========================================================
  // PILIH LOKASI PEMBELI
  // =========================================================

  Future<void> _bukaPilihLokasi() async {
    final hasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const PilihLokasiScreen()),
    );

    if (!mounted) return;

    if (hasil == true) {
      _tampilkanPesan('Lokasi rumah berhasil diperbarui.');
    }
  }

  // =========================================================
  // LOGOUT
  // =========================================================

  Future<void> _logout() async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Keluar dari akun?'),
          content: const Text('Apakah Anda yakin ingin keluar dari aplikasi?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );

    if (konfirmasi != true) return;

    try {
      await _supabase.auth.signOut();

      if (!mounted) return;

      Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    } catch (e) {
      debugPrint('GAGAL LOGOUT: $e');

      if (!mounted) return;

      _tampilkanPesan('Gagal keluar dari akun.');
    }
  }

  // =========================================================
  // TENTANG APLIKASI
  // =========================================================

  void _tentangAplikasi() {
    showAboutDialog(
      context: context,
      applicationName: 'NAYORA',
      applicationVersion: '1.0.0',
      applicationIcon: const Icon(
        Icons.shopping_bag_outlined,
        color: primaryColor,
        size: 40,
      ),
      applicationLegalese: 'Marketplace Produk UMKM',
      children: const [
        SizedBox(height: 12),
        Text(
          'NAYORA merupakan aplikasi katalog dan pemesanan '
          'produk UMKM.',
        ),
      ],
    );
  }

  // =========================================================
  // NAVIGASI BOTTOM NAVIGATION
  // =========================================================

  void _onBottomNavigationTap(int index) {
    if (index == 3) return;

    if (widget.onBottomNavTap != null) {
      widget.onBottomNavTap!(index);
      return;
    }

    if (index == 0 || index == 1) {
      Navigator.pop(context, index);
    } else if (index == 2) {
      _bukaKeranjang();
    }
  }

  // =========================================================
  // BOTTOM NAVIGATION BAR
  // =========================================================

  Widget _buildBottomNavigationBar() {
    return BottomNavigationBar(
      currentIndex: 3,
      type: BottomNavigationBarType.fixed,
      backgroundColor: Colors.white,
      selectedItemColor: primaryColor,
      unselectedItemColor: Colors.grey,
      selectedFontSize: 12,
      unselectedFontSize: 12,
      onTap: _onBottomNavigationTap,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Home'),
        BottomNavigationBarItem(
          icon: Icon(Icons.grid_view_rounded),
          label: 'Kategori',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.shopping_cart_outlined),
          label: 'Keranjang',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          label: 'Akun',
        ),
      ],
    );
  }

  // =========================================================
  // WIDGET MENU
  // =========================================================

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    Color iconColor = primaryColor,
    Color titleColor = Colors.black87,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: titleColor,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.black38),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // DIVIDER MENU
  // =========================================================

  Widget _buildDivider() {
    return const Divider(
      height: 1,
      indent: 68,
      endIndent: 12,
      color: Color(0xFFECEFED),
    );
  }

  // =========================================================
  // TAMPILAN UTAMA AKUN
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final content = Container(
      color: backgroundColor,
      child: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : RefreshIndicator(
              onRefresh: _loadDataAkun,
              color: primaryColor,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Akun Saya',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),

                  const SizedBox(height: 18),

                  // PROFIL DENGAN HEADER HIJAU
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: primaryColor,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: primaryColor.withValues(alpha: 0.15),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // FOTO PROFIL
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: _buildFotoProfil(),
                        ),

                        const SizedBox(width: 15),

                        // NAMA DAN EMAIL
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _nama,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),

                              const SizedBox(height: 5),

                              Text(
                                _email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                ),
                              ),

                              const SizedBox(height: 10),

                              // TOMBOL EDIT PROFIL
                              InkWell(
                                onTap: _editAkun,
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.edit_outlined,
                                        size: 14,
                                        color: primaryColor,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Edit Profil',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: primaryColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'Menu Saya',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  // MENU SAYA
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        _buildMenuItem(
                          icon: Icons.receipt_long_outlined,
                          title: 'Pesanan Saya',
                          subtitle: 'Lihat status dan riwayat pesanan',
                          onTap: _bukaPesanan,
                        ),

                        _buildDivider(),

                        _buildMenuItem(
                          icon: Icons.shopping_cart_outlined,
                          title: 'Keranjang',
                          subtitle: 'Lihat produk yang akan dipesan',
                          onTap: _bukaKeranjang,
                        ),

                        _buildDivider(),

                        // MENU CHAT BARU
                        _buildMenuItem(
                          icon: Icons.chat_bubble_outline,
                          title: 'Chat',
                          subtitle: 'Lihat riwayat percakapan dengan penjual',
                          onTap: _bukaRiwayatChat,
                        ),

                        _buildDivider(),

                        _buildMenuItem(
                          icon: Icons.map_outlined,
                          title: 'Pilih Lokasi',
                          subtitle: 'Tentukan lokasi rumah melalui peta',
                          onTap: _bukaPilihLokasi,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'Pengaturan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  // PENGATURAN
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        _buildMenuItem(
                          icon: Icons.manage_accounts_outlined,
                          title: 'Pengaturan Akun',
                          subtitle: 'Ubah informasi profil Anda',
                          onTap: _editAkun,
                        ),

                        _buildDivider(),

                        _buildMenuItem(
                          icon: Icons.info_outline,
                          title: 'Tentang Aplikasi',
                          subtitle: 'Informasi NAYORA',
                          onTap: _tentangAplikasi,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // KELUAR
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: _buildMenuItem(
                      icon: Icons.logout,
                      title: 'Keluar',
                      subtitle: 'Keluar dari akun Anda',
                      iconColor: Colors.red,
                      titleColor: Colors.red,
                      onTap: _logout,
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
    );

    if (!widget.showScaffold) {
      return content;
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(child: content),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }
}
