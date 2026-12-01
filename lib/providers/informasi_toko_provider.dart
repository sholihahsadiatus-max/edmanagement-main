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

  // Menyimpan informasi operasional toko.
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

  // Mengambil informasi toko milik penjual.
  Future<Map<String, dynamic>?> ambilTokoSaya() async {
    return await _supabase
        .from('informasi_toko')
        .select()
        .eq('user_id', _userId)
        .maybeSingle();
  }

  // Memantau toko yang aktif.
  Stream<List<Map<String, dynamic>>> pantauTokoAktif() {
    return _supabase
        .from('informasi_toko')
        .stream(primaryKey: ['id'])
        .eq('aktif', true);
  }

  // Mengambil lokasi toko dari store_settings.
  Future<Map<String, dynamic>?> ambilLokasiToko() async {
    return await _supabase
        .from('store_settings')
        .select('latitude, longitude, location_public')
        .eq('seller_id', _userId)
        .maybeSingle();
  }

  // Menyimpan koordinat dan pengaturan publikasi lokasi toko.
  Future<void> simpanLokasiToko({
    required double latitude,
    required double longitude,
    required bool locationPublic,
  }) async {
    try {
      final hasil = await _supabase
          .from('store_settings')
          .upsert({
            'seller_id': _userId,
            'latitude': latitude,
            'longitude': longitude,
            'location_public': locationPublic,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }, onConflict: 'seller_id')
          .select('seller_id, latitude, longitude, location_public')
          .single();

      debugPrint('HASIL SIMPAN LOKASI: $hasil');
    } catch (e) {
      debugPrint('ERROR SIMPAN LOKASI: $e');
      rethrow;
    }
  }
}
