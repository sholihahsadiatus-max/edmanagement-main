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

  String? get sellerId => supabase.auth.currentUser?.id;

  // ==========================================
  // FORMAT HARGA
  // ==========================================

  String _formatHarga(dynamic harga) {
    final nilai = double.tryParse(harga?.toString() ?? '0') ?? 0;

    final hasil = nilai
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (match) => '.');

    return 'Rp$hasil';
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
  // GAMBAR PRODUK
  // ==========================================

  Widget _gambarProduk(String foto) {
    if (foto.isEmpty) {
      return Container(
        width: 55,
        height: 55,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.shopping_bag_outlined, color: Colors.grey),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        foto,
        width: 55,
        height: 55,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: 55,
            height: 55,
            color: Colors.grey.shade200,
            child: const Icon(
              Icons.image_not_supported_outlined,
              color: Colors.grey,
            ),
          );
        },
      ),
    );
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

      // Hanya pesan dari pembeli yang dihitung.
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
  // BUKA DETAIL CHAT
  // ==========================================

  void _bukaDetailChat(BuildContext context, Map<String, dynamic> chat) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetailChatPenjualScreen(
          chatId: chat['id'].toString(),
          buyerId: chat['buyer_id'].toString(),
        ),
      ),
    );
  }

  // ==========================================
  // ITEM CHAT
  // ==========================================

  Widget _buildItemChat(Map<String, dynamic> chat) {
    final chatId = chat['id'].toString();

    final namaProduk = chat['product_name']?.toString() ?? 'Produk UMKM';

    final fotoProduk = chat['product_image']?.toString() ?? '';

    final hargaProduk = _formatHarga(chat['product_price']);

    final buyerId = chat['buyer_id']?.toString() ?? '';

    final namaPembeli = buyerId.isEmpty
        ? 'Pembeli'
        : 'Pembeli ${buyerId.substring(0, buyerId.length > 8 ? 8 : buyerId.length)}';

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: supabase
          .from('messages')
          .stream(primaryKey: ['id'])
          .eq('chat_id', chatId)
          .order('created_at', ascending: true),
      builder: (context, snapshot) {
        final messages = snapshot.data ?? [];

        final pesanTerakhir = messages.isNotEmpty ? messages.last : null;

        final isiPesanTerakhir =
            pesanTerakhir?['message']?.toString() ?? 'Belum ada pesan';

        final waktuPesan = _formatWaktu(pesanTerakhir?['created_at']);

        final jumlahBelumDibaca = _hitungBelumDibaca(
          messages,
          chat['seller_last_read_at'],
        );

        return InkWell(
          onTap: () => _bukaDetailChat(context, chat),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                _gambarProduk(fotoProduk),
                const SizedBox(width: 12),

                // INFORMASI CHAT
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                              ),
                            ),
                          ),
                          Text(
                            waktuPesan,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 4),

                      Text(
                        namaProduk,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF006B42),
                        ),
                      ),

                      Text(
                        hargaProduk,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isiPesanTerakhir,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),

                          if (jumlahBelumDibaca > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: const BoxDecoration(
                                color: Color(0xFF006B42),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                jumlahBelumDibaca > 99
                                    ? '99+'
                                    : jumlahBelumDibaca.toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        );
      },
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
      backgroundColor: const Color(0xFFF5F7F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFF006B42),
        foregroundColor: Colors.white,
        title: const Text(
          'Chat Pembeli',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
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
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF006B42)),
            );
          }

          final chats = snapshot.data ?? [];

          if (chats.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chat_bubble_outline, size: 55, color: Colors.grey),
                  SizedBox(height: 12),
                  Text(
                    'Belum ada pesan dari pembeli.',
                    style: TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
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
