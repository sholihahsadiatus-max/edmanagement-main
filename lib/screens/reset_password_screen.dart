import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  static const Color hijau = Color(0xFF006B42);

  final TextEditingController _passwordController = TextEditingController();

  final TextEditingController _konfirmasiController = TextEditingController();

  bool _sembunyikanPassword = true;
  bool _sembunyikanKonfirmasi = true;
  bool _loading = false;

  Future<void> _ubahPassword() async {
    final password = _passwordController.text;
    final konfirmasi = _konfirmasiController.text;

    if (password.isEmpty || konfirmasi.isEmpty) {
      _pesan('Semua kolom harus diisi.');
      return;
    }

    if (password.length < 6) {
      _pesan('Password minimal 6 karakter.');
      return;
    }

    if (password != konfirmasi) {
      _pesan('Konfirmasi password tidak sesuai.');
      return;
    }

    setState(() => _loading = true);

    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: password),
      );

      if (!mounted) return;

      await Supabase.instance.client.auth.signOut();

      if (!mounted) return;

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          icon: const Icon(Icons.check_circle_outline, color: hijau, size: 48),
          title: const Text('Password Berhasil Diubah'),
          content: const Text(
            'Password akun NAYORA kamu berhasil diperbarui. '
            'Silakan login menggunakan password baru.',
            textAlign: TextAlign.center,
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: hijau,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Selesai'),
              ),
            ),
          ],
        ),
      );

      if (!mounted) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthException catch (e) {
      _pesan('Gagal mengubah password: ${e.message}');
    } catch (e) {
      _pesan('Terjadi kesalahan: $e');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _pesan(String pesan) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(pesan), backgroundColor: Colors.red));
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _konfirmasiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      appBar: AppBar(
        backgroundColor: hijau,
        foregroundColor: Colors.white,
        title: const Text('Buat Password Baru'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 30),
              const Icon(Icons.lock_reset_rounded, color: hijau, size: 75),
              const SizedBox(height: 20),
              const Text(
                'Atur Ulang Password',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              const Text(
                'Buat password baru untuk mengamankan akun NAYORA kamu.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
              const SizedBox(height: 35),
              const Text(
                'Password Baru',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _sembunyikanPassword,
                decoration: InputDecoration(
                  hintText: 'Masukkan password baru',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  suffixIcon: IconButton(
                    onPressed: () {
                      setState(() {
                        _sembunyikanPassword = !_sembunyikanPassword;
                      });
                    },
                    icon: Icon(
                      _sembunyikanPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Konfirmasi Password',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _konfirmasiController,
                obscureText: _sembunyikanKonfirmasi,
                decoration: InputDecoration(
                  hintText: 'Ulangi password baru',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  suffixIcon: IconButton(
                    onPressed: () {
                      setState(() {
                        _sembunyikanKonfirmasi = !_sembunyikanKonfirmasi;
                      });
                    },
                    icon: Icon(
                      _sembunyikanKonfirmasi
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _loading ? null : _ubahPassword,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: hijau,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _loading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'SIMPAN PASSWORD BARU',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
