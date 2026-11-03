import 'package:supabase_flutter/supabase_flutter.dart';

class InformasiTokoService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ID penjual yang sedang login.
  String get _userId {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    return user.id;
  }

  // Menyimpan informasi operasional toko saja.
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

  // Mengambil informasi operasional toko.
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
}
