import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:edmanagement/screens/login_screen.dart';

import 'informasi_toko_screen.dart';
import 'laporan_penjualan_screen.dart';
import 'pengaturan_akun_screen.dart';

// =====================================================
// WARNA APLIKASI
// =====================================================

const Color warnaHijauToko = Color(0xFF006B42);
const Color warnaHijauMudaToko = Color(0xFFE8F3EE);
const Color warnaLatarToko = Color(0xFFF5F7F6);

// =====================================================
// HALAMAN TOKO SAYA
// =====================================================

class TokoSayaScreen extends StatefulWidget {
  const TokoSayaScreen({super.key});

  @override
  State<TokoSayaScreen> createState() => _TokoSayaScreenState();
}

class _TokoSayaScreenState extends State<TokoSayaScreen> {
  final SupabaseClient supabase = Supabase.instance.client;
  final ImagePicker picker = ImagePicker();

  Uint8List? fotoToko;
  String? fotoUrl;

  String namaToko = 'Toko UMKM Saya';
  String deskripsiToko = 'Kelola informasi dan aktivitas tokomu.';
  String nomorWhatsApp = '';

  bool isLoading = true;
  bool isUploading = false;
  bool isLoggingOut = false;

  String get userId {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    return user.id;
  }

  @override
  void initState() {
    super.initState();
    _ambilDataToko();
  }

  // =====================================================
  // MENGAMBIL DATA TOKO
  // =====================================================

  Future<void> _ambilDataToko() async {
    try {
      final data = await supabase
          .from('store_settings')
          .select()
          .eq('seller_id', userId)
          .maybeSingle();

      if (!mounted) return;

      if (data != null) {
        setState(() {
          namaToko = data['nama_toko'] ?? 'Toko UMKM Saya';
          deskripsiToko =
              data['deskripsi_toko'] ??
              'Kelola informasi dan aktivitas tokomu.';
          nomorWhatsApp = data['nomor_whatsapp'] ?? '';
          fotoUrl = data['foto_url'];
        });
      }
    } catch (e) {
      _tampilkanPesan('Gagal mengambil data toko: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // =====================================================
  // MENYIMPAN NAMA DAN DESKRIPSI TOKO
  // =====================================================

  Future<void> _simpanDataToko({
    required String nama,
    required String deskripsi,
  }) async {
    await supabase.from('store_settings').upsert({
      'seller_id': userId,
      'nama_toko': nama,
      'deskripsi_toko': deskripsi,
    }, onConflict: 'seller_id');

    if (!mounted) return;

    setState(() {
      namaToko = nama;
      deskripsiToko = deskripsi;
    });
  }

  // =====================================================
  // MEMILIH DAN MENGUNGGAH FOTO TOKO
  // =====================================================

  Future<void> _pilihFotoToko() async {
    if (isUploading) return;

    try {
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1200,
      );

      if (file == null) return;

      final Uint8List bytes = await file.readAsBytes();

      if (bytes.length > 2 * 1024 * 1024) {
        _tampilkanPesan('Ukuran foto maksimal 2 MB.');
        return;
      }

      final extension = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : 'jpg';

      const allowedExtensions = ['jpg', 'jpeg', 'png', 'webp'];

      if (!allowedExtensions.contains(extension)) {
        _tampilkanPesan('Format foto harus JPG, JPEG, PNG, atau WEBP.');
        return;
      }

      setState(() {
        isUploading = true;
      });

      final path = '$userId/foto_toko.$extension';

      await supabase.storage
          .from('foto-profil')
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: _contentType(extension),
            ),
          );

      final String url = supabase.storage
          .from('foto-profil')
          .getPublicUrl(path);

      await supabase.from('store_settings').upsert({
        'seller_id': userId,
        'foto_url': url,
      }, onConflict: 'seller_id');

      if (!mounted) return;

      setState(() {
        fotoToko = bytes;
        fotoUrl = url;
      });

      _tampilkanPesan('Foto profil toko berhasil diperbarui.');
    } on StorageException catch (e) {
      debugPrint('STORAGE MESSAGE: ${e.message}');
      debugPrint('STORAGE STATUS: ${e.statusCode}');
      debugPrint('STORAGE ERROR: ${e.error}');

      _tampilkanPesan('Gagal upload foto: ${e.message}');
    } catch (e) {
      debugPrint('UPLOAD FOTO ERROR: $e');

      _tampilkanPesan('Gagal mengunggah foto toko: $e');
    } finally {
      if (mounted) {
        setState(() {
          isUploading = false;
        });
      }
    }
  }

  String _contentType(String extension) {
    switch (extension) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  // =====================================================
  // MEMBUKA HALAMAN LAIN
  // =====================================================

  Future<void> _bukaHalaman(Widget halaman) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => halaman));

    if (!mounted) return;

    await _ambilDataToko();
  }

  Future<void> _bukaEditProfil() async {
    final hasil = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfilTokoScreen(
          namaToko: namaToko,
          deskripsiToko: deskripsiToko,
        ),
      ),
    );

    if (hasil == null || !mounted) return;

    try {
      await _simpanDataToko(
        nama: hasil['nama'] ?? namaToko,
        deskripsi: hasil['deskripsi'] ?? deskripsiToko,
      );

      if (!mounted) return;

      _tampilkanPesan('Profil toko berhasil diperbarui.');
    } catch (e) {
      _tampilkanPesan('Gagal menyimpan profil toko: $e');
    }
  }

  // =====================================================
  // LOGOUT / KELUAR DARI AKUN
  // =====================================================

  Future<void> _keluar() async {
    // Mencegah logout dipanggil berulang kali.
    if (isLoggingOut) return;

    // Menampilkan konfirmasi logout.
    final konfirmasi = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Keluar Akun'),
          content: const Text(
            'Apakah Anda yakin ingin keluar dari akun penjual?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: warnaHijauToko,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Keluar'),
            ),
          ],
        );
      },
    );

    if (!mounted || konfirmasi != true) return;

    setState(() {
      isLoggingOut = true;
    });

    try {
      // Mengakhiri sesi login Supabase.
      await supabase.auth.signOut();

      if (!mounted) return;

      // Menghapus seluruh halaman sebelumnya
      // dan langsung membuka halaman Login.
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (e) {
      debugPrint('ERROR LOGOUT: $e');

      if (!mounted) return;

      setState(() {
        isLoggingOut = false;
      });

      _tampilkanPesan('Gagal keluar dari akun: $e');
    }
  }

  // =====================================================
  // PESAN
  // =====================================================

  void _tampilkanPesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
    );
  }

  // =====================================================
  // FOTO PROFIL TOKO
  // =====================================================

  Widget _fotoProfil() {
    ImageProvider? imageProvider;

    if (fotoToko != null) {
      imageProvider = MemoryImage(fotoToko!);
    } else if (fotoUrl != null && fotoUrl!.isNotEmpty) {
      imageProvider = NetworkImage(fotoUrl!);
    }

    return CircleAvatar(
      radius: 42,
      backgroundColor: warnaHijauMudaToko,
      backgroundImage: imageProvider,
      child: imageProvider == null
          ? const Icon(Icons.storefront, color: warnaHijauToko, size: 42)
          : null,
    );
  }

  // =====================================================
  // MENU TOKO
  // =====================================================

  Widget _menuItem({
    required IconData icon,
    required String judul,
    required String deskripsi,
    required VoidCallback onTap,
    Color warnaIcon = warnaHijauToko,
    bool isLogout = false,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
        leading: Container(
          width: 43,
          height: 43,
          decoration: BoxDecoration(
            color: isLogout
                ? Colors.red.withValues(alpha: 0.08)
                : warnaHijauMudaToko,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: isLogout ? Colors.red : warnaIcon),
        ),
        title: Text(
          judul,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isLogout ? Colors.red : Colors.black87,
          ),
        ),
        subtitle: Text(
          deskripsi,
          style: const TextStyle(fontSize: 11, color: Colors.grey),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: onTap,
      ),
    );
  }

  // =====================================================
  // TAMPILAN UTAMA
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: warnaLatarToko,
      appBar: AppBar(
        backgroundColor: warnaHijauToko,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Toko Saya',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: warnaHijauToko),
            )
          : RefreshIndicator(
              color: warnaHijauToko,
              onRefresh: _ambilDataToko,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // PROFIL TOKO
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            _fotoProfil(),
                            InkWell(
                              onTap: isUploading ? null : _pilihFotoToko,
                              borderRadius: BorderRadius.circular(30),
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: const BoxDecoration(
                                  color: warnaHijauToko,
                                  shape: BoxShape.circle,
                                ),
                                child: isUploading
                                    ? const Padding(
                                        padding: EdgeInsets.all(7),
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.camera_alt,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          namaToko,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          deskripsiToko,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 15),
                        OutlinedButton.icon(
                          onPressed: _bukaEditProfil,
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const Text('Edit Profil Toko'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: warnaHijauToko,
                            side: const BorderSide(color: warnaHijauToko),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Kelola Toko',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  // INFORMASI TOKO
                  _menuItem(
                    icon: Icons.store_outlined,
                    judul: 'Informasi Toko',
                    deskripsi: 'Kategori, alamat, dan jam operasional toko',
                    onTap: () {
                      _bukaHalaman(const InformasiTokoScreen());
                    },
                  ),

                  // NOMOR WHATSAPP
                  _menuItem(
                    icon: Icons.chat_outlined,
                    judul: 'Nomor WhatsApp',
                    deskripsi: nomorWhatsApp.isEmpty
                        ? 'Atur nomor WhatsApp toko'
                        : 'Nomor WhatsApp: $nomorWhatsApp',
                    onTap: () {
                      _bukaHalaman(const NomorWhatsAppScreen());
                    },
                  ),

                  // LAPORAN PENJUALAN
                  _menuItem(
                    icon: Icons.bar_chart_outlined,
                    judul: 'Laporan Penjualan',
                    deskripsi: 'Lihat laporan dan aktivitas penjualan',
                    onTap: () {
                      _bukaHalaman(const LaporanPenjualanScreen());
                    },
                  ),

                  const SizedBox(height: 15),

                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Pengaturan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  // PENGATURAN AKUN
                  _menuItem(
                    icon: Icons.settings_outlined,
                    judul: 'Pengaturan Akun',
                    deskripsi: 'Kelola informasi dan keamanan akun',
                    onTap: () {
                      _bukaHalaman(const PengaturanAkunScreen());
                    },
                  ),

                  // KELUAR
                  _menuItem(
                    icon: Icons.logout,
                    judul: isLoggingOut ? 'Sedang Keluar...' : 'Keluar',
                    deskripsi: 'Keluar dari akun penjual',
                    warnaIcon: Colors.red,
                    isLogout: true,
                    onTap: isLoggingOut ? () {} : _keluar,
                  ),

                  const SizedBox(height: 20),

                  const Center(
                    child: Text(
                      'ED Management',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

// =====================================================
// HALAMAN EDIT PROFIL TOKO
// HANYA NAMA DAN DESKRIPSI
// =====================================================

class EditProfilTokoScreen extends StatefulWidget {
  final String namaToko;
  final String deskripsiToko;

  const EditProfilTokoScreen({
    super.key,
    required this.namaToko,
    required this.deskripsiToko,
  });

  @override
  State<EditProfilTokoScreen> createState() => _EditProfilTokoScreenState();
}

class _EditProfilTokoScreenState extends State<EditProfilTokoScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _namaController;
  late final TextEditingController _deskripsiController;

  @override
  void initState() {
    super.initState();

    _namaController = TextEditingController(text: widget.namaToko);

    _deskripsiController = TextEditingController(text: widget.deskripsiToko);
  }

  @override
  void dispose() {
    _namaController.dispose();
    _deskripsiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: warnaLatarToko,
      appBar: AppBar(
        backgroundColor: warnaHijauToko,
        foregroundColor: Colors.white,
        title: const Text('Edit Profil Toko'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Nama Toko',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _namaController,
              decoration: InputDecoration(
                hintText: 'Masukkan nama toko',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama toko wajib diisi';
                }
                return null;
              },
            ),

            const SizedBox(height: 20),

            const Text(
              'Deskripsi Toko',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _deskripsiController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Ceritakan tentang toko Anda',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Deskripsi toko wajib diisi';
                }
                return null;
              },
            ),

            const SizedBox(height: 25),

            SizedBox(
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: warnaHijauToko,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  if (!_formKey.currentState!.validate()) return;

                  Navigator.pop(context, {
                    'nama': _namaController.text.trim(),
                    'deskripsi': _deskripsiController.text.trim(),
                  });
                },
                child: const Text('Simpan Profil Toko'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// HALAMAN NOMOR WHATSAPP
// HANYA NOMOR WHATSAPP
// =====================================================

class NomorWhatsAppScreen extends StatefulWidget {
  const NomorWhatsAppScreen({super.key});

  @override
  State<NomorWhatsAppScreen> createState() => _NomorWhatsAppScreenState();
}

class _NomorWhatsAppScreenState extends State<NomorWhatsAppScreen> {
  final SupabaseClient supabase = Supabase.instance.client;
  final TextEditingController _nomorController = TextEditingController();

  bool isLoading = true;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    _ambilNomorWhatsApp();
  }

  @override
  void dispose() {
    _nomorController.dispose();
    super.dispose();
  }

  Future<void> _ambilNomorWhatsApp() async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Pengguna belum login.');
      }

      final data = await supabase
          .from('store_settings')
          .select('nomor_whatsapp')
          .eq('seller_id', user.id)
          .maybeSingle();

      if (!mounted) return;

      _nomorController.text = data?['nomor_whatsapp'] ?? '';
    } catch (e) {
      _pesan('Gagal mengambil nomor WhatsApp: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<void> _simpanNomorWhatsApp() async {
    final nomor = _nomorController.text.trim();

    if (nomor.isEmpty) {
      _pesan('Nomor WhatsApp wajib diisi.');
      return;
    }

    final user = supabase.auth.currentUser;

    if (user == null) {
      _pesan('Pengguna belum login.');
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      await supabase.from('store_settings').upsert({
        'seller_id': user.id,
        'nomor_whatsapp': nomor,
      }, onConflict: 'seller_id');

      if (!mounted) return;

      _pesan('Nomor WhatsApp berhasil disimpan.');
    } catch (e) {
      _pesan('Gagal menyimpan nomor WhatsApp: $e');
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  void _pesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: warnaLatarToko,
      appBar: AppBar(
        backgroundColor: warnaHijauToko,
        foregroundColor: Colors.white,
        title: const Text('Nomor WhatsApp'),
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: warnaHijauToko),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.chat, color: warnaHijauToko, size: 42),
                      SizedBox(height: 10),
                      Text(
                        'Nomor WhatsApp Toko',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Nomor ini digunakan pembeli untuk menghubungi penjual.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                const Text(
                  'Nomor WhatsApp',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),

                const SizedBox(height: 8),

                TextField(
                  controller: _nomorController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: 'Contoh: 628123456789',
                    prefixIcon: const Icon(
                      Icons.phone_android,
                      color: warnaHijauToko,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(height: 25),

                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: isSaving ? null : _simpanNomorWhatsApp,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: warnaHijauToko,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isSaving
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Simpan Nomor WhatsApp'),
                  ),
                ),
              ],
            ),
    );
  }
}
