import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'detail_chat_penjual_screen.dart';

class ChatMasukScreen extends StatefulWidget {
  const ChatMasukScreen({super.key});

  @override
  State<ChatMasukScreen> createState() => _ChatMasukScreenState();
}

class _ChatMasukScreenState extends State<ChatMasukScreen> {
  final supabase = Supabase.instance.client;

  static const Color warnaUtama = Color(0xFF006B42);
  static const Color warnaLatar = Color(0xFFF5F7F6);

  // Cache profil pembeli.
  final Map<String, Future<Map<String, dynamic>?>> _cacheProfil = {};

  // Menyimpan waktu baca terbaru setelah kembali dari detail chat.
  final Map<String, String?> _readAtOverrides = {};

  String? get sellerId => supabase.auth.currentUser?.id;

  // ==========================================
  // AMBIL PROFIL PEMBELI
  // ==========================================

  Future<Map<String, dynamic>?> _ambilProfilPembeli(String buyerId) {
    return _cacheProfil.putIfAbsent(buyerId, () async {
      try {
        final data = await supabase
            .from('profiles')
            .select('id, nama, foto_profil')
            .eq('id', buyerId)
            .maybeSingle();

        return data;
      } catch (e) {
        debugPrint('Gagal mengambil profil pembeli: $e');
        return null;
      }
    });
  }

  // ==========================================
  // NAMA PEMBELI
  // ==========================================

  String _ambilNamaPembeli(Map<String, dynamic>? profil) {
    final nama = profil?['nama']?.toString().trim() ?? '';
    return nama.isNotEmpty ? nama : 'Pembeli';
  }

  // ==========================================
  // FOTO PROFIL PEMBELI
  // ==========================================

  String _ambilFotoProfil(Map<String, dynamic>? profil) {
    final foto = profil?['foto_profil']?.toString().trim() ?? '';

    if (foto.startsWith('https://') || foto.startsWith('http://')) {
      return foto;
    }

    return '';
  }

  Widget _fotoDefault() {
    return const Center(child: Icon(Icons.person, color: warnaUtama, size: 32));
  }

  Widget _buildFotoProfil(String foto) {
    return Container(
      width: 58,
      height: 58,
      decoration: const BoxDecoration(
        color: Color(0xFFE8F1EC),
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: foto.isNotEmpty
          ? Image.network(
              foto,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return _fotoDefault();
              },
            )
          : _fotoDefault(),
    );
  }

  // ==========================================
  // FORMAT WAKTU
  // ==========================================

  String _formatWaktu(dynamic waktu) {
    if (waktu == null) return '';

    final date = DateTime.tryParse(waktu.toString());

    if (date == null) return '';

    final local = date.toLocal();

    final jam = local.hour.toString().padLeft(2, '0');
    final menit = local.minute.toString().padLeft(2, '0');

    return '$jam:$menit';
  }

  // ==========================================
  // HITUNG PESAN BELUM DIBACA
  // ==========================================

  int _hitungBelumDibaca(
    List<Map<String, dynamic>> messages,
    dynamic lastReadAt,
  ) {
    final user = supabase.auth.currentUser;

    if (user == null) return 0;

    final waktuDibaca = lastReadAt == null
        ? null
        : DateTime.tryParse(lastReadAt.toString());

    int jumlah = 0;

    for (final message in messages) {
      final senderId = message['sender_id']?.toString();

      // Pesan yang dikirim penjual tidak dihitung.
      if (senderId == user.id) continue;

      final createdAt = DateTime.tryParse(
        message['created_at']?.toString() ?? '',
      );

      if (createdAt == null) continue;

      if (waktuDibaca == null || createdAt.isAfter(waktuDibaca)) {
        jumlah++;
      }
    }

    return jumlah;
  }

  // ==========================================
  // AMBIL WAKTU BACA TERBARU DARI SUPABASE
  // ==========================================

  Future<void> _ambilWaktuBacaTerbaru(String chatId) async {
    try {
      final user = supabase.auth.currentUser;

      if (user == null) return;

      final data = await supabase
          .from('chats')
          .select('seller_last_read_at')
          .eq('id', chatId)
          .eq('seller_id', user.id)
          .maybeSingle();

      if (!mounted || data == null) return;

      setState(() {
        _readAtOverrides[chatId] = data['seller_last_read_at']?.toString();
      });
    } catch (e) {
      debugPrint('Gagal memperbarui waktu baca: $e');
    }
  }

  // ==========================================
  // BUKA DETAIL CHAT
  // ==========================================

  Future<void> _bukaDetailChat(
    BuildContext context,
    Map<String, dynamic> chat,
  ) async {
    final idChat = chat['id']?.toString() ?? '';
    final idPembeli = chat['buyer_id']?.toString() ?? '';

    if (idChat.isEmpty || idPembeli.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data room chat tidak lengkap.')),
      );
      return;
    }

    // Buka halaman percakapan.
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            DetailChatPenjualScreen(chatId: idChat, buyerId: idPembeli),
      ),
    );

    // Setelah kembali, ambil waktu baca terbaru.
    if (!mounted) return;

    await _ambilWaktuBacaTerbaru(idChat);
  }

  // ==========================================
  // BADGE PESAN BELUM DIBACA
  // ==========================================

  Widget _buildBadgeBelumDibaca(int jumlah) {
    if (jumlah <= 0) {
      return const SizedBox.shrink();
    }

    return Container(
      constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: const BoxDecoration(
        color: warnaUtama,
        shape: BoxShape.circle,
      ),
      child: Text(
        jumlah > 99 ? '99+' : jumlah.toString(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ==========================================
  // ITEM CHAT
  // ==========================================

  Widget _buildItemChat(Map<String, dynamic> chat) {
    final idChat = chat['id']?.toString() ?? '';
    final buyerId = chat['buyer_id']?.toString() ?? '';

    if (idChat.isEmpty || buyerId.isEmpty) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<Map<String, dynamic>?>(
      future: _ambilProfilPembeli(buyerId),
      builder: (context, profilSnapshot) {
        final profil = profilSnapshot.data;

        final namaPembeli = _ambilNamaPembeli(profil);
        final fotoProfil = _ambilFotoProfil(profil);

        return StreamBuilder<List<Map<String, dynamic>>>(
          key: ValueKey('messages_$idChat'),
          stream: supabase
              .from('messages')
              .stream(primaryKey: ['id'])
              .eq('chat_id', idChat)
              .order('created_at', ascending: true),
          builder: (context, snapshot) {
            final messages = snapshot.data ?? [];

            final pesanTerakhir = messages.isNotEmpty ? messages.last : null;

            final isiPesanTerakhir =
                pesanTerakhir?['message']?.toString() ??
                (snapshot.connectionState == ConnectionState.waiting
                    ? 'Memuat pesan...'
                    : 'Belum ada pesan');

            final waktuPesan = _formatWaktu(pesanTerakhir?['created_at']);

            // Gunakan waktu baca terbaru jika sudah kembali
            // dari halaman detail chat.
            final waktuBaca = _readAtOverrides.containsKey(idChat)
                ? _readAtOverrides[idChat]
                : chat['seller_last_read_at'];

            final jumlahBelumDibaca = _hitungBelumDibaca(messages, waktuBaca);

            final pesanDariPenjual =
                pesanTerakhir?['sender_id']?.toString() ==
                supabase.auth.currentUser?.id;

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              elevation: 1,
              shadowColor: Colors.black.withValues(alpha: 0.04),
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(17),
                side: BorderSide(color: Colors.grey.shade100),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _bukaDetailChat(context, chat),
                child: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    children: [
                      _buildFotoProfil(fotoProfil),
                      const SizedBox(width: 13),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // NAMA DAN WAKTU
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    namaPembeli,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF202A25),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  waktuPesan,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: jumlahBelumDibaca > 0
                                        ? warnaUtama
                                        : Colors.grey.shade500,
                                    fontWeight: jumlahBelumDibaca > 0
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 7),

                            // PESAN TERAKHIR DAN BADGE
                            Row(
                              children: [
                                if (pesanDariPenjual)
                                  Text(
                                    'Anda: ',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),

                                Expanded(
                                  child: Text(
                                    isiPesanTerakhir,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: jumlahBelumDibaca > 0
                                          ? const Color(0xFF303A34)
                                          : Colors.grey.shade600,
                                      fontWeight: jumlahBelumDibaca > 0
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),

                                const SizedBox(width: 7),

                                _buildBadgeBelumDibaca(jumlahBelumDibaca),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 5),

                      Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: Colors.grey.shade400,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // CHAT KOSONG
  // ==========================================

  Widget _buildChatKosong() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 85,
              height: 85,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F1EC),
                borderRadius: BorderRadius.circular(25),
              ),
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: warnaUtama,
                size: 42,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Belum Ada Chat',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Color(0xFF26332B),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Pesan dari pembeli akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final idPenjual = sellerId;

    if (idPenjual == null) {
      return const Scaffold(
        body: Center(child: Text('Silakan login terlebih dahulu.')),
      );
    }

    return Scaffold(
      backgroundColor: warnaLatar,
      appBar: AppBar(
        backgroundColor: warnaUtama,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 18,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chat Pembeli',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 2),
            Text(
              'Pesan dari pembeli',
              style: TextStyle(
                fontSize: 11,
                color: Colors.white70,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: supabase
            .from('chats')
            .stream(primaryKey: ['id'])
            .eq('seller_id', idPenjual)
            .order('created_at', ascending: false),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Gagal memuat daftar chat:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: warnaUtama),
            );
          }

          final chats = snapshot.data ?? [];

          if (chats.isEmpty) {
            return _buildChatKosong();
          }

          return ListView.builder(
            padding: const EdgeInsets.only(top: 9, bottom: 20),
            itemCount: chats.length,
            itemBuilder: (context, index) {
              return _buildItemChat(chats[index]);
            },
          );
        },
      ),
    );
  }
}
