import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'chat_penjual_screen.dart';

class RiwayatChatPembeliScreen extends StatefulWidget {
  const RiwayatChatPembeliScreen({super.key});

  @override
  State<RiwayatChatPembeliScreen> createState() =>
      _RiwayatChatPembeliScreenState();
}

class _RiwayatChatPembeliScreenState extends State<RiwayatChatPembeliScreen> {
  final supabase = Supabase.instance.client;

  static const Color warnaUtama = Color(0xFF006B42);
  static const Color warnaLatar = Color(0xFFF5F7F6);

  final Map<String, Future<Map<String, dynamic>?>> _cacheToko = {};

  String? get buyerId => supabase.auth.currentUser?.id;

  // ==========================================
  // AMBIL INFORMASI TOKO
  // ==========================================

  Future<Map<String, dynamic>?> _ambilToko(String sellerId) {
    return _cacheToko.putIfAbsent(sellerId, () async {
      try {
        return await supabase
            .from('store_settings')
            .select('seller_id, nama_toko, foto_url')
            .eq('seller_id', sellerId)
            .maybeSingle();
      } catch (e) {
        debugPrint('Gagal mengambil informasi toko: $e');
        return null;
      }
    });
  }

  String _namaToko(Map<String, dynamic>? toko) {
    final nama = toko?['nama_toko']?.toString().trim() ?? '';
    return nama.isNotEmpty ? nama : 'Toko NAYORA';
  }

  String _fotoToko(Map<String, dynamic>? toko) {
    final foto = toko?['foto_url']?.toString().trim() ?? '';

    if (foto.startsWith('https://') || foto.startsWith('http://')) {
      return foto;
    }

    return '';
  }

  Widget _fotoDefault() {
    return const Icon(Icons.storefront, color: warnaUtama, size: 30);
  }

  Widget _buildFoto(String foto) {
    return Container(
      width: 56,
      height: 56,
      decoration: const BoxDecoration(
        color: Color(0xFFE8F1EC),
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: foto.isEmpty
          ? _fotoDefault()
          : Image.network(
              foto,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return _fotoDefault();
              },
            ),
    );
  }

  // ==========================================
  // FORMAT WAKTU
  // ==========================================

  DateTime? _tanggal(dynamic waktu) {
    if (waktu == null) return null;
    return DateTime.tryParse(waktu.toString());
  }

  String _formatWaktu(dynamic waktu) {
    final date = _tanggal(waktu);

    if (date == null) return '';

    final local = date.toLocal();
    final jam = local.hour.toString().padLeft(2, '0');
    final menit = local.minute.toString().padLeft(2, '0');

    return '$jam:$menit';
  }

  // ==========================================
  // PESAN BERDASARKAN CHAT
  // ==========================================

  List<Map<String, dynamic>> _pesanChat(
    List<Map<String, dynamic>> semuaPesan,
    String chatId,
  ) {
    return semuaPesan.where((pesan) {
      return pesan['chat_id']?.toString() == chatId;
    }).toList();
  }

  // ==========================================
  // HITUNG PESAN BELUM DIBACA
  // ==========================================

  int _hitungBelumDibaca(List<Map<String, dynamic>> messages) {
    final idPembeli = buyerId;

    if (idPembeli == null) return 0;

    return messages.where((message) {
      return message['sender_id']?.toString() != idPembeli &&
          message['is_read'] != true;
    }).length;
  }

  // ==========================================
  // WAKTU PESAN TERAKHIR
  // ==========================================

  DateTime _waktuTerakhir(
    Map<String, dynamic> chat,
    List<Map<String, dynamic>> messages,
  ) {
    if (messages.isNotEmpty) {
      final waktuPesan = _tanggal(messages.last['created_at']);

      if (waktuPesan != null) {
        return waktuPesan;
      }
    }

    return _tanggal(chat['created_at']) ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  // ==========================================
  // BUKA DETAIL CHAT
  // ==========================================

  Future<void> _bukaChat(Map<String, dynamic> chat, String namaPenjual) async {
    final idChat = chat['id']?.toString() ?? '';
    final sellerId = chat['seller_id']?.toString() ?? '';

    if (idChat.isEmpty || sellerId.isEmpty) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatPenjualScreen(
          sellerId: sellerId,
          namaPenjual: namaPenjual,
          product: const {},
          initialChatId: idChat,
        ),
      ),
    );

    if (!mounted) return;

    setState(() {});
  }

  // ==========================================
  // BADGE
  // ==========================================

  Widget _buildBadge(int jumlah) {
    if (jumlah <= 0) return const SizedBox.shrink();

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
  // ITEM RIWAYAT CHAT
  // ==========================================

  Widget _buildItemChat(
    Map<String, dynamic> chat,
    List<Map<String, dynamic>> semuaPesan,
  ) {
    final chatId = chat['id']?.toString() ?? '';
    final sellerId = chat['seller_id']?.toString() ?? '';

    if (chatId.isEmpty || sellerId.isEmpty) {
      return const SizedBox.shrink();
    }

    final messages = _pesanChat(semuaPesan, chatId);

    final pesanTerakhir = messages.isNotEmpty ? messages.last : null;

    final isiPesan = pesanTerakhir?['message']?.toString() ?? 'Belum ada pesan';

    final waktu = _formatWaktu(
      pesanTerakhir?['created_at'] ?? chat['created_at'],
    );

    final jumlahBelumDibaca = _hitungBelumDibaca(messages);

    final pesanDariPembeli = pesanTerakhir?['sender_id']?.toString() == buyerId;

    return FutureBuilder<Map<String, dynamic>?>(
      future: _ambilToko(sellerId),
      builder: (context, tokoSnapshot) {
        final toko = tokoSnapshot.data;
        final namaPenjual = _namaToko(toko);
        final foto = _fotoToko(toko);

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          color: Colors.white,
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _bukaChat(chat, namaPenjual),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  _buildFoto(foto),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                namaPenjual,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF202A25),
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              waktu,
                              style: TextStyle(
                                fontSize: 10,
                                color: jumlahBelumDibaca > 0
                                    ? warnaUtama
                                    : Colors.grey,
                                fontWeight: jumlahBelumDibaca > 0
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            if (pesanDariPembeli)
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
                                isiPesan,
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
                            _buildBadge(jumlahBelumDibaca),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Icon(Icons.chevron_right, color: Colors.grey.shade400),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // KOSONG
  // ==========================================

  Widget _buildKosong() {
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
              'Belum Ada Riwayat Chat',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Color(0xFF26332B),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Percakapan dengan penjual akan muncul di sini.',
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
    final idPembeli = buyerId;

    if (idPembeli == null) {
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
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Riwayat Chat',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 2),
            Text(
              'Percakapan dengan penjual',
              style: TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: supabase
            .from('chats')
            .stream(primaryKey: ['id'])
            .eq('buyer_id', idPembeli),
        builder: (context, chatSnapshot) {
          if (chatSnapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Gagal memuat riwayat chat:\n${chatSnapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (chatSnapshot.connectionState == ConnectionState.waiting &&
              !chatSnapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: warnaUtama),
            );
          }

          final chats = chatSnapshot.data ?? [];

          if (chats.isEmpty) {
            return _buildKosong();
          }

          return StreamBuilder<List<Map<String, dynamic>>>(
            stream: supabase
                .from('messages')
                .stream(primaryKey: ['id'])
                .order('created_at', ascending: true),
            builder: (context, messageSnapshot) {
              if (messageSnapshot.hasError) {
                return Center(
                  child: Text(
                    'Gagal memuat pesan:\n${messageSnapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                );
              }

              if (messageSnapshot.connectionState == ConnectionState.waiting &&
                  !messageSnapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: warnaUtama),
                );
              }

              final semuaPesan = messageSnapshot.data ?? [];

              final chatsTerurut = List<Map<String, dynamic>>.from(chats);

              chatsTerurut.sort((a, b) {
                final pesanA = _pesanChat(semuaPesan, a['id'].toString());

                final pesanB = _pesanChat(semuaPesan, b['id'].toString());

                return _waktuTerakhir(
                  b,
                  pesanB,
                ).compareTo(_waktuTerakhir(a, pesanA));
              });

              return ListView.builder(
                padding: const EdgeInsets.only(top: 9, bottom: 20),
                itemCount: chatsTerurut.length,
                itemBuilder: (context, index) {
                  return _buildItemChat(chatsTerurut[index], semuaPesan);
                },
              );
            },
          );
        },
      ),
    );
  }
}
