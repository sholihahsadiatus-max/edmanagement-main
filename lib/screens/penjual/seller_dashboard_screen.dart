import 'package:flutter/material.dart';

import 'dashboard_penjual_screen.dart';
import 'kelola_produk_screen.dart';
import 'pesanan_masuk_screen.dart';
import 'toko_saya_screen.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  // WARNA IDENTITAS NAYORA
  static const Color hijau = Color(0xFF006B42);
  static const Color latar = Color(0xFFF5F7F6);

  // INDEX HALAMAN YANG AKTIF
  int _selectedIndex = 0;

  // =====================================================
  // NAVIGASI ANTAR HALAMAN
  // =====================================================

  void _pindahHalaman(int index) {
    if (index < 0 || index > 3) return;

    setState(() {
      _selectedIndex = index;
    });
  }

  // =====================================================
  // BUILD HALAMAN UTAMA PENJUAL
  // =====================================================

  @override
  Widget build(BuildContext context) {
    // DAFTAR HALAMAN PENJUAL
    final List<Widget> halaman = [
      DashboardPenjualScreen(
        onKelolaProduk: () => _pindahHalaman(1),
        onPesananMasuk: () => _pindahHalaman(2),
      ),

      const KelolaProdukScreen(),

      const PesananMasukScreen(),

      const TokoSayaScreen(),
    ];

    return Scaffold(
      backgroundColor: latar,

      // =================================================
      // BODY HALAMAN
      // APPBAR DIHILANGKAN AGAR HEADER NAYORA LANGSUNG
      // TAMPIL TANPA JUDUL DASHBOARD PENJUAL
      // =================================================
      body: SafeArea(
        child: IndexedStack(index: _selectedIndex, children: halaman),
      ),

      // =================================================
      // NAVIGASI BAWAH
      // =================================================
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _pindahHalaman,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: hijau,
        unselectedItemColor: Colors.grey,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        elevation: 8,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.inventory_2_outlined),
            activeIcon: Icon(Icons.inventory_2_rounded),
            label: 'Produk',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long_rounded),
            label: 'Pesanan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.storefront_outlined),
            activeIcon: Icon(Icons.storefront_rounded),
            label: 'Toko Saya',
          ),
        ],
      ),
    );
  }
}
