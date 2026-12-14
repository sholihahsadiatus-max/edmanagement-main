import 'package:flutter/material.dart';
import 'package:flutter_wilayah_indonesia/services/wilayah_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Color warnaHijauOngkir = Color(0xFF006B42);
const Color warnaLatarOngkir = Color(0xFFF5F7F6);

// =====================================================
// MODEL WILAYAH
// =====================================================

class WilayahItem {
  final String code;
  final String name;

  const WilayahItem({required this.code, required this.name});
}

// =====================================================
// HALAMAN KELOLA ONGKIR
// =====================================================

class KelolaOngkirScreen extends StatefulWidget {
  const KelolaOngkirScreen({super.key});

  @override
  State<KelolaOngkirScreen> createState() => _KelolaOngkirScreenState();
}

class _KelolaOngkirScreenState extends State<KelolaOngkirScreen> {
  final SupabaseClient supabase = Supabase.instance.client;
  final TextEditingController _tarifController = TextEditingController();

  List<WilayahItem> provinsiList = [];
  List<WilayahItem> kotaList = [];
  List<WilayahItem> kecamatanList = [];
  List<WilayahItem> desaList = [];

  WilayahItem? provinsiTerpilih;
  WilayahItem? kotaTerpilih;
  WilayahItem? kecamatanTerpilih;
  WilayahItem? desaTerpilih;

  List<Map<String, dynamic>> daftarTarif = [];

  bool loadingAwal = true;
  bool loadingKota = false;
  bool loadingKecamatan = false;
  bool loadingDesa = false;
  bool menyimpan = false;

  String get sellerId {
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    return user.id;
  }

  @override
  void initState() {
    super.initState();
    _inisialisasi();
  }

  @override
  void dispose() {
    _tarifController.dispose();
    super.dispose();
  }

  // =====================================================
  // MEMUAT DATA AWAL
  // =====================================================

  Future<void> _inisialisasi() async {
    try {
      await Future.wait([_ambilProvinsi(), _ambilDaftarTarif()]);
    } catch (e) {
      _pesan('Gagal memuat data: $e');
    } finally {
      if (mounted) {
        setState(() => loadingAwal = false);
      }
    }
  }

  // =====================================================
  // MENGAMBIL PROVINSI
  // =====================================================

  Future<void> _ambilProvinsi() async {
    final data = await WilayahService.getProvinsi();

    if (!mounted) return;

    setState(() {
      provinsiList = data.map((item) {
        return WilayahItem(code: item.id, name: item.nama);
      }).toList();
    });
  }

  // =====================================================
  // MEMILIH PROVINSI
  // =====================================================

  Future<void> _pilihProvinsi(WilayahItem? item) async {
    if (item == null) return;

    setState(() {
      provinsiTerpilih = item;

      kotaTerpilih = null;
      kecamatanTerpilih = null;
      desaTerpilih = null;

      kotaList = [];
      kecamatanList = [];
      desaList = [];

      loadingKota = true;
    });

    try {
      final data = await WilayahService.getKabupatenByProvinsi(item.code);

      if (!mounted) return;

      setState(() {
        kotaList = data.map((item) {
          return WilayahItem(code: item.id, name: item.nama);
        }).toList();
      });
    } catch (e) {
      _pesan('Gagal mengambil kabupaten/kota: $e');
    } finally {
      if (mounted) {
        setState(() => loadingKota = false);
      }
    }
  }

  // =====================================================
  // MEMILIH KABUPATEN / KOTA
  // =====================================================

  Future<void> _pilihKota(WilayahItem? item) async {
    if (item == null) return;

    setState(() {
      kotaTerpilih = item;

      kecamatanTerpilih = null;
      desaTerpilih = null;

      kecamatanList = [];
      desaList = [];

      loadingKecamatan = true;
    });

    try {
      final data = await WilayahService.getKecamatanByKabupaten(item.code);

      if (!mounted) return;

      setState(() {
        kecamatanList = data.map((item) {
          return WilayahItem(code: item.id, name: item.nama);
        }).toList();
      });
    } catch (e) {
      _pesan('Gagal mengambil kecamatan: $e');
    } finally {
      if (mounted) {
        setState(() => loadingKecamatan = false);
      }
    }
  }

  // =====================================================
  // MEMILIH KECAMATAN
  // =====================================================

  Future<void> _pilihKecamatan(WilayahItem? item) async {
    if (item == null) return;

    setState(() {
      kecamatanTerpilih = item;

      desaTerpilih = null;
      desaList = [];

      loadingDesa = true;
    });

    try {
      final data = await WilayahService.getKelurahanByKecamatan(item.code);

      if (!mounted) return;

      setState(() {
        desaList = data.map((item) {
          return WilayahItem(code: item.id, name: item.nama);
        }).toList();
      });
    } catch (e) {
      _pesan('Gagal mengambil desa/kelurahan: $e');
    } finally {
      if (mounted) {
        setState(() => loadingDesa = false);
      }
    }
  }

  // =====================================================
  // MENGAMBIL DAFTAR TARIF DARI SUPABASE
  // =====================================================

  Future<void> _ambilDaftarTarif() async {
    final data = await supabase
        .from('seller_shipping_rates')
        .select()
        .eq('seller_id', sellerId)
        .order('created_at', ascending: false);

    if (!mounted) return;

    setState(() {
      daftarTarif = List<Map<String, dynamic>>.from(data);
    });
  }

  // =====================================================
  // MENYIMPAN TARIF ONGKIR
  // =====================================================

  Future<void> _simpanTarif() async {
    if (provinsiTerpilih == null ||
        kotaTerpilih == null ||
        kecamatanTerpilih == null ||
        desaTerpilih == null) {
      _pesan('Pilih provinsi sampai desa terlebih dahulu.');
      return;
    }

    final tarifText = _tarifController.text.trim();
    final tarif = num.tryParse(tarifText);

    if (tarif == null || tarif < 0) {
      _pesan('Masukkan nominal ongkir yang valid.');
      return;
    }

    setState(() => menyimpan = true);

    try {
      await supabase.from('seller_shipping_rates').upsert({
        'seller_id': sellerId,
        'province_code': provinsiTerpilih!.code,
        'province_name': provinsiTerpilih!.name,
        'city_code': kotaTerpilih!.code,
        'city_name': kotaTerpilih!.name,
        'district_code': kecamatanTerpilih!.code,
        'district_name': kecamatanTerpilih!.name,
        'village_code': desaTerpilih!.code,
        'village_name': desaTerpilih!.name,
        'shipping_cost': tarif,
        'is_active': true,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'seller_id,village_code');

      _tarifController.clear();

      if (!mounted) return;

      setState(() {
        provinsiTerpilih = null;
        kotaTerpilih = null;
        kecamatanTerpilih = null;
        desaTerpilih = null;

        kotaList = [];
        kecamatanList = [];
        desaList = [];
      });

      await _ambilDaftarTarif();

      _pesan('Tarif ongkir berhasil disimpan.');
    } catch (e) {
      _pesan('Gagal menyimpan tarif: $e');
    } finally {
      if (mounted) {
        setState(() => menyimpan = false);
      }
    }
  }

  // =====================================================
  // MENGUBAH TARIF
  // =====================================================

  Future<void> _ubahTarif(Map<String, dynamic> data) async {
    final controller = TextEditingController(
      text: data['shipping_cost'].toString(),
    );

    final hasil = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ubah Tarif Ongkir'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Tarif ongkir (Rp)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (hasil == null) return;

    final tarif = num.tryParse(hasil);

    if (tarif == null || tarif < 0) {
      _pesan('Nominal tarif tidak valid.');
      return;
    }

    try {
      await supabase
          .from('seller_shipping_rates')
          .update({
            'shipping_cost': tarif,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', data['id'])
          .eq('seller_id', sellerId);

      await _ambilDaftarTarif();

      _pesan('Tarif berhasil diperbarui.');
    } catch (e) {
      _pesan('Gagal mengubah tarif: $e');
    }
  }

  // =====================================================
  // AKTIF / NONAKTIF
  // =====================================================

  Future<void> _ubahStatus(Map<String, dynamic> data) async {
    final statusBaru = !(data['is_active'] == true);

    try {
      await supabase
          .from('seller_shipping_rates')
          .update({
            'is_active': statusBaru,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', data['id'])
          .eq('seller_id', sellerId);

      await _ambilDaftarTarif();

      _pesan(
        statusBaru
            ? 'Wilayah layanan diaktifkan.'
            : 'Wilayah layanan dinonaktifkan.',
      );
    } catch (e) {
      _pesan('Gagal mengubah status: $e');
    }
  }

  // =====================================================
  // MENGHAPUS TARIF
  // =====================================================

  Future<void> _hapusTarif(Map<String, dynamic> data) async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Tarif'),
        content: Text('Hapus tarif untuk ${data['village_name']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (konfirmasi != true) return;

    try {
      await supabase
          .from('seller_shipping_rates')
          .delete()
          .eq('id', data['id'])
          .eq('seller_id', sellerId);

      await _ambilDaftarTarif();

      _pesan('Tarif berhasil dihapus.');
    } catch (e) {
      _pesan('Gagal menghapus tarif: $e');
    }
  }

  // =====================================================
  // FORMAT RUPIAH
  // =====================================================

  String _rupiah(dynamic angka) {
    final nilai = num.tryParse(angka.toString()) ?? 0;
    final teks = nilai.toStringAsFixed(0);

    final hasil = teks.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'Rp$hasil';
  }

  void _pesan(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan), behavior: SnackBarBehavior.floating),
    );
  }

  // =====================================================
  // DROPDOWN WILAYAH
  // =====================================================

  Widget _dropdown({
    required String label,
    required List<WilayahItem> items,
    required WilayahItem? value,
    required ValueChanged<WilayahItem?>? onChanged,
    bool loading = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<WilayahItem>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        hint: Text(loading ? 'Memuat data...' : 'Pilih $label'),
        items: items.map((item) {
          return DropdownMenuItem<WilayahItem>(
            value: item,
            child: Text(item.name, overflow: TextOverflow.ellipsis),
          );
        }).toList(),
        onChanged: loading ? null : onChanged,
      ),
    );
  }

  // =====================================================
  // FORM TAMBAH TARIF
  // =====================================================

  Widget _formTarif() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tambah Wilayah Pengiriman',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tentukan desa atau kelurahan yang dapat dilayani toko Anda.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 18),

          _dropdown(
            label: 'Provinsi',
            items: provinsiList,
            value: provinsiTerpilih,
            onChanged: _pilihProvinsi,
          ),

          _dropdown(
            label: 'Kabupaten / Kota',
            items: kotaList,
            value: kotaTerpilih,
            onChanged: provinsiTerpilih == null ? null : _pilihKota,
            loading: loadingKota,
          ),

          _dropdown(
            label: 'Kecamatan',
            items: kecamatanList,
            value: kecamatanTerpilih,
            onChanged: kotaTerpilih == null ? null : _pilihKecamatan,
            loading: loadingKecamatan,
          ),

          _dropdown(
            label: 'Desa / Kelurahan',
            items: desaList,
            value: desaTerpilih,
            onChanged: kecamatanTerpilih == null
                ? null
                : (value) {
                    setState(() {
                      desaTerpilih = value;
                    });
                  },
            loading: loadingDesa,
          ),

          TextField(
            controller: _tarifController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Tarif Ongkir (Rp)',
              hintText: 'Contoh: 10000',
              prefixIcon: const Icon(
                Icons.payments_outlined,
                color: warnaHijauOngkir,
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),

          const SizedBox(height: 18),

          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: menyimpan ? null : _simpanTarif,
              icon: menyimpan
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(menyimpan ? 'Menyimpan...' : 'Simpan Tarif Ongkir'),
              style: ElevatedButton.styleFrom(
                backgroundColor: warnaHijauOngkir,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // ITEM DAFTAR TARIF
  // =====================================================

  Widget _itemTarif(Map<String, dynamic> data) {
    final aktif = data['is_active'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_outlined, color: warnaHijauOngkir),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  data['village_name']?.toString() ?? '-',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              Text(
                _rupiah(data['shipping_cost']),
                style: const TextStyle(
                  color: warnaHijauOngkir,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),

          Text(
            '${data['district_name']}, '
            '${data['city_name']}, '
            '${data['province_name']}',
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),

          const Divider(height: 20),

          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      aktif ? Icons.check_circle : Icons.pause_circle,
                      size: 16,
                      color: aktif ? warnaHijauOngkir : Colors.grey,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      aktif ? 'Aktif' : 'Nonaktif',
                      style: TextStyle(
                        fontSize: 12,
                        color: aktif ? warnaHijauOngkir : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Ubah tarif',
                onPressed: () => _ubahTarif(data),
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),

              IconButton(
                tooltip: aktif ? 'Nonaktifkan' : 'Aktifkan',
                onPressed: () => _ubahStatus(data),
                icon: Icon(
                  aktif ? Icons.toggle_on : Icons.toggle_off,
                  color: aktif ? warnaHijauOngkir : Colors.grey,
                  size: 27,
                ),
              ),

              IconButton(
                tooltip: 'Hapus',
                onPressed: () => _hapusTarif(data),
                icon: const Icon(
                  Icons.delete_outline,
                  color: Colors.red,
                  size: 20,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================
  // TAMPILAN UTAMA
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: warnaLatarOngkir,
      appBar: AppBar(
        title: const Text('Kelola Ongkir'),
        backgroundColor: warnaHijauOngkir,
        foregroundColor: Colors.white,
      ),
      body: loadingAwal
          ? const Center(
              child: CircularProgressIndicator(color: warnaHijauOngkir),
            )
          : RefreshIndicator(
              color: warnaHijauOngkir,
              onRefresh: _inisialisasi,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _formTarif(),

                  const SizedBox(height: 24),

                  const Text(
                    'Daftar Wilayah Pengiriman',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),

                  const SizedBox(height: 12),

                  if (daftarTarif.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.local_shipping_outlined,
                            size: 38,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Belum ada wilayah pengiriman.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    ...daftarTarif.map(_itemTarif),
                ],
              ),
            ),
    );
  }
}
