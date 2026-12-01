import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'pilih_lokasi_screen.dart';

class EditAkunScreen extends StatefulWidget {
  const EditAkunScreen({super.key});

  @override
  State<EditAkunScreen> createState() => _EditAkunScreenState();
}

class _EditAkunScreenState extends State<EditAkunScreen> {
  static const Color primaryColor = Color(0xFF006B42);
  static const Color backgroundColor = Color(0xFFF5F7F6);
  static const Color coralColor = Color(0xFFE2725B);

  final SupabaseClient _supabase = Supabase.instance.client;

  final _namaController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _alamatController = TextEditingController();

  double? _latitude;
  double? _longitude;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isOpeningMap = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  // Mengambil data akun dan lokasi dari profiles.
  Future<void> _loadProfile() async {
    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Pengguna belum login.');
      }

      final data = await _supabase
          .from('profiles')
          .select('id, nama, no_handphone, email, alamat, latitude, longitude')
          .eq('id', user.id)
          .maybeSingle();

      if (data != null) {
        _namaController.text = (data['nama'] ?? '').toString();
        _emailController.text = (data['email'] ?? user.email ?? '').toString();
        _phoneController.text = (data['no_handphone'] ?? '').toString();
        _alamatController.text = (data['alamat'] ?? '').toString();

        _latitude = double.tryParse(data['latitude']?.toString() ?? '');

        _longitude = double.tryParse(data['longitude']?.toString() ?? '');
      } else {
        _emailController.text = user.email ?? '';
      }
    } catch (e) {
      debugPrint('ERROR LOAD PROFILE: $e');

      if (mounted) {
        _showMessage('Gagal mengambil data akun: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Membuka halaman pemilihan lokasi NAYORA.
  Future<void> _bukaPilihLokasi() async {
    if (_isOpeningMap) return;

    setState(() {
      _isOpeningMap = true;
    });

    try {
      final hasil = await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const PilihLokasiScreen()),
      );

      // Jika lokasi berhasil disimpan, muat ulang data profil.
      if (hasil == true && mounted) {
        await _muatUlangLokasi();

        if (mounted) {
          _showMessage('Lokasi rumah berhasil diperbarui.');
        }
      }
    } catch (e) {
      debugPrint('ERROR MEMBUKA MAPS: $e');

      if (mounted) {
        _showMessage('Tidak dapat membuka halaman Maps: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningMap = false;
        });
      }
    }
  }

  // Memperbarui alamat dan koordinat setelah kembali dari Maps.
  Future<void> _muatUlangLokasi() async {
    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Pengguna belum login.');
      }

      final data = await _supabase
          .from('profiles')
          .select('alamat, latitude, longitude')
          .eq('id', user.id)
          .maybeSingle();

      if (data != null && mounted) {
        setState(() {
          _alamatController.text = (data['alamat'] ?? '').toString();

          _latitude = double.tryParse(data['latitude']?.toString() ?? '');

          _longitude = double.tryParse(data['longitude']?.toString() ?? '');
        });
      }
    } catch (e) {
      debugPrint('ERROR REFRESH LOKASI: $e');

      if (mounted) {
        _showMessage('Gagal memperbarui informasi lokasi.');
      }
    }
  }

  // Menyimpan perubahan nama dan nomor HP.
  // Alamat dan koordinat disimpan langsung oleh PilihLokasiScreen.
  Future<void> _saveProfile() async {
    if (_namaController.text.trim().isEmpty) {
      _showMessage('Nama tidak boleh kosong.');
      return;
    }

    if (_phoneController.text.trim().isEmpty) {
      _showMessage('Nomor HP tidak boleh kosong.');
      return;
    }

    if (_alamatController.text.trim().isEmpty ||
        _latitude == null ||
        _longitude == null) {
      _showMessage(
        'Silakan tentukan lokasi rumah melalui Maps terlebih dahulu.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final user = _supabase.auth.currentUser;

      if (user == null) {
        throw Exception('Pengguna belum login.');
      }

      final result = await _supabase
          .from('profiles')
          .update({
            'nama': _namaController.text.trim(),
            'no_handphone': _phoneController.text.trim(),
          })
          .eq('id', user.id)
          .select('id')
          .maybeSingle();

      if (result == null) {
        throw Exception(
          'Profil tidak ditemukan atau tidak dapat diperbarui. '
          'Periksa data profiles dan kebijakan RLS.',
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data akun berhasil diperbarui.'),
          backgroundColor: primaryColor,
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('UPDATE PROFILE GAGAL: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  String get _latitudeText => _latitude?.toStringAsFixed(6) ?? '-';

  String get _longitudeText => _longitude?.toStringAsFixed(6) ?? '-';

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _alamatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Edit Akun',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(
                    child: CircleAvatar(
                      radius: 48,
                      backgroundColor: Color(0xFFE0E0E0),
                      child: Icon(Icons.person, size: 52, color: Colors.grey),
                    ),
                  ),

                  const SizedBox(height: 30),

                  _buildLabel('Nama'),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _namaController,
                    hintText: 'Masukkan nama sesuai registrasi',
                    icon: Icons.person_outline,
                  ),

                  const SizedBox(height: 20),

                  _buildLabel('Email'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _emailController,
                    readOnly: true,
                    decoration: _inputDecoration(
                      hintText: 'Email akun',
                      icon: Icons.email_outlined,
                    ).copyWith(filled: true, fillColor: Colors.grey.shade200),
                  ),

                  const SizedBox(height: 20),

                  _buildLabel('Nomor HP'),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _phoneController,
                    hintText: 'Masukkan nomor HP',
                    icon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                  ),

                  const SizedBox(height: 24),

                  // BAGIAN LOKASI RUMAH
                  _buildLabel('Lokasi Rumah'),
                  const SizedBox(height: 8),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE6F4EC),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.location_on,
                                color: primaryColor,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 11),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Alamat Rumah',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'Atur lokasi rumah melalui peta NAYORA',
                                    style: TextStyle(
                                      color: Colors.grey,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 15),

                        // Nama alamat.
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: backgroundColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Nama Alamat',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _alamatController.text.isEmpty
                                    ? 'Belum ada lokasi rumah'
                                    : _alamatController.text,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF26332D),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 10),

                        // Koordinat lokasi.
                        Row(
                          children: [
                            Expanded(
                              child: _buildCoordinateItem(
                                'Latitude',
                                _latitudeText,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: _buildCoordinateItem(
                                'Longitude',
                                _longitudeText,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),

                        // Tombol membuka halaman Maps NAYORA.
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: OutlinedButton.icon(
                            onPressed: _isOpeningMap ? null : _bukaPilihLokasi,
                            icon: _isOpeningMap
                                ? const SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: primaryColor,
                                    ),
                                  )
                                : const Icon(Icons.map_outlined, size: 19),
                            label: Text(
                              _isOpeningMap
                                  ? 'Membuka Maps...'
                                  : _latitude == null
                                  ? 'Pilih Lokasi melalui Maps'
                                  : 'Ubah Lokasi melalui Maps',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: primaryColor,
                              side: const BorderSide(color: primaryColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 14,
                              color: coralColor,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Pilih titik rumah dengan tepat agar alamat '
                                'yang tersimpan sesuai dengan lokasi kamu.',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 10,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Tombol simpan perubahan akun.
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        disabledBackgroundColor: Colors.grey.shade400,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Simpan Perubahan',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildCoordinateItem(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 10)),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Color(0xFF26332D),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hintText,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryColor, width: 1.5),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: _inputDecoration(hintText: hintText, icon: icon),
    );
  }
}
