import 'package:flutter/material.dart';
import 'package:edmanagement/providers/informasi_toko_provider.dart';

class InformasiTokoScreen extends StatefulWidget {
  const InformasiTokoScreen({super.key});

  @override
  State<InformasiTokoScreen> createState() => _InformasiTokoScreenState();
}

class _InformasiTokoScreenState extends State<InformasiTokoScreen> {
  static const Color primaryColor = Color(0xFF006B42);

  final InformasiTokoService _tokoService = InformasiTokoService();
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _kategoriController = TextEditingController();
  final TextEditingController _alamatController = TextEditingController();

  TimeOfDay? _jamBuka;
  TimeOfDay? _jamTutup;

  bool _aktif = true;
  bool _sedangMemuat = true;
  bool _sedangDisimpan = false;

  @override
  void initState() {
    super.initState();
    _ambilInformasiToko();
  }

  @override
  void dispose() {
    _kategoriController.dispose();
    _alamatController.dispose();
    super.dispose();
  }

  // Mengambil data dari Supabase.
  Future<void> _ambilInformasiToko() async {
    try {
      final data = await _tokoService.ambilTokoSaya();

      if (data != null && mounted) {
        setState(() {
          _kategoriController.text = data['kategori'] ?? '';
          _alamatController.text = data['alamat'] ?? '';
          _aktif = data['aktif'] ?? true;

          _jamBuka = _parseJam(data['jam_buka']);
          _jamTutup = _parseJam(data['jam_tutup']);
        });
      }
    } catch (e) {
      _pesan('Gagal mengambil informasi toko: $e');
    } finally {
      if (mounted) {
        setState(() => _sedangMemuat = false);
      }
    }
  }

  TimeOfDay? _parseJam(dynamic value) {
    if (value == null) return null;

    final bagian = value.toString().split(':');
    if (bagian.length < 2) return null;

    return TimeOfDay(
      hour: int.tryParse(bagian[0]) ?? 0,
      minute: int.tryParse(bagian[1]) ?? 0,
    );
  }

  String _formatJam(TimeOfDay? jam) {
    if (jam == null) return '';

    final hour = jam.hour.toString().padLeft(2, '0');
    final minute = jam.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  Future<void> _pilihJam(bool untukBuka) async {
    final hasil = await showTimePicker(
      context: context,
      initialTime: untukBuka
          ? (_jamBuka ?? const TimeOfDay(hour: 8, minute: 0))
          : (_jamTutup ?? const TimeOfDay(hour: 17, minute: 0)),
    );

    if (hasil == null || !mounted) return;

    setState(() {
      if (untukBuka) {
        _jamBuka = hasil;
      } else {
        _jamTutup = hasil;
      }
    });
  }

  // Menyimpan informasi operasional toko.
  Future<void> _simpanInformasiToko() async {
    if (!_formKey.currentState!.validate()) return;

    if (_jamBuka == null || _jamTutup == null) {
      _pesan('Silakan tentukan jam buka dan jam tutup.');
      return;
    }

    setState(() => _sedangDisimpan = true);

    try {
      await _tokoService.simpanInformasiToko(
        kategori: _kategoriController.text.trim(),
        alamat: _alamatController.text.trim(),
        jamBuka: _formatJam(_jamBuka),
        jamTutup: _formatJam(_jamTutup),
        aktif: _aktif,
      );

      if (!mounted) return;

      _pesan('Informasi toko berhasil disimpan.');
    } catch (e) {
      _pesan('Gagal menyimpan informasi toko: $e');
    } finally {
      if (mounted) {
        setState(() => _sedangDisimpan = false);
      }
    }
  }

  void _pesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return '$label wajib diisi';
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: primaryColor),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: primaryColor, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pilihanJam({
    required String label,
    required TimeOfDay? jam,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE0E0E0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.access_time, color: primaryColor, size: 18),
                  const SizedBox(width: 7),
                  Text(
                    jam == null ? '--:--' : _formatJam(jam),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        title: const Text('Informasi Toko', style: TextStyle(fontSize: 18)),
      ),
      body: _sedangMemuat
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.storefront_outlined,
                            color: primaryColor,
                            size: 42,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Informasi Operasional Toko',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Atur kategori, alamat, dan jam operasional toko.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    _field(
                      label: 'Kategori Toko',
                      hint: 'Contoh: Makanan, Fashion, Kerajinan',
                      controller: _kategoriController,
                      icon: Icons.category_outlined,
                    ),

                    const SizedBox(height: 18),

                    _field(
                      label: 'Alamat Toko',
                      hint: 'Masukkan alamat lengkap toko',
                      controller: _alamatController,
                      icon: Icons.location_on_outlined,
                      maxLines: 3,
                    ),

                    const SizedBox(height: 24),

                    const Text(
                      'Jam Operasional',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        _pilihanJam(
                          label: 'Jam Buka',
                          jam: _jamBuka,
                          onTap: () => _pilihJam(true),
                        ),
                        const SizedBox(width: 12),
                        _pilihanJam(
                          label: 'Jam Tutup',
                          jam: _jamTutup,
                          onTap: () => _pilihJam(false),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Status Toko',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          _aktif ? 'Toko sedang buka' : 'Toko sedang tutup',
                          style: const TextStyle(fontSize: 12),
                        ),
                        activeThumbColor: primaryColor,
                        value: _aktif,
                        onChanged: (value) {
                          setState(() => _aktif = value);
                        },
                      ),
                    ),

                    const SizedBox(height: 28),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _sedangDisimpan
                            ? null
                            : _simpanInformasiToko,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _sedangDisimpan
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Simpan Informasi Toko'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
