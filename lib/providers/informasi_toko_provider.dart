import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class InformasiTokoService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String get _userId {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    return user.id;
  }

  // =========================================
  // INFORMASI OPERASIONAL
  // =========================================

  Future<void> simpanInformasiToko({
    required String kategori,
    required String alamat,
    required String jamBuka,
    required String jamTutup,
    required bool aktif,
  }) async {
    await _supabase.from('informasi_toko').upsert({
      'user_id': _userId,
      'kategori': kategori,
      'alamat': alamat,
      'jam_buka': jamBuka,
      'jam_tutup': jamTutup,
      'aktif': aktif,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  Future<Map<String, dynamic>?> ambilTokoSaya() async {
    return await _supabase
        .from('informasi_toko')
        .select()
        .eq('user_id', _userId)
        .maybeSingle();
  }

  Stream<List<Map<String, dynamic>>> pantauTokoAktif() {
    return _supabase
        .from('informasi_toko')
        .stream(primaryKey: ['id'])
        .eq('aktif', true);
  }

  // =========================================
  // INFORMASI DASAR TOKO
  // =========================================

  Future<Map<String, dynamic>?> ambilPengaturanToko() async {
    return await _supabase
        .from('store_settings')
        .select(
          'nama_toko, deskripsi_toko, '
          'latitude, longitude, location_public, '
          'provinsi, kabupaten, kecamatan, desa, '
          'kode_pos, alamat_jalan',
        )
        .eq('seller_id', _userId)
        .maybeSingle();
  }

  Future<void> simpanDetailToko({
    required String namaToko,
    required String deskripsiToko,
  }) async {
    await _supabase.from('store_settings').upsert({
      'seller_id': _userId,
      'nama_toko': namaToko,
      'deskripsi_toko': deskripsiToko,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'seller_id');
  }

  // =========================================
  // SIMPAN LOKASI TOKO
  // =========================================

  Future<void> simpanLokasiToko({
    required double latitude,
    required double longitude,
    required bool locationPublic,
    required String provinsi,
    required String kabupaten,
    required String kecamatan,
    required String desa,
    required String kodePos,
    required String alamatJalan,
  }) async {
    try {
      final hasil = await _supabase
          .from('store_settings')
          .upsert({
            'seller_id': _userId,
            'latitude': latitude,
            'longitude': longitude,
            'location_public': locationPublic,
            'provinsi': provinsi,
            'kabupaten': kabupaten,
            'kecamatan': kecamatan,
            'desa': desa,
            'kode_pos': kodePos,
            'alamat_jalan': alamatJalan,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }, onConflict: 'seller_id')
          .select()
          .single();

      debugPrint('HASIL SIMPAN LOKASI: $hasil');
    } catch (e) {
      debugPrint('ERROR SIMPAN LOKASI: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> ambilLokasiToko() async {
    return await _supabase
        .from('store_settings')
        .select(
          'latitude, longitude, location_public, '
          'provinsi, kabupaten, kecamatan, desa, '
          'kode_pos, alamat_jalan',
        )
        .eq('seller_id', _userId)
        .maybeSingle();
  }
}
