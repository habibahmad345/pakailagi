import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import 'auth_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _user;
  bool _loading = true;
  bool _locating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final me = await AuthService.me();
      if (mounted) setState(() => _user = me);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _errText(Object e) => e is ApiException ? e.message : '$e';

  Future<void> _editProfile() async {
    final name = TextEditingController(text: _user?['name']?.toString() ?? '');
    final phone = TextEditingController(text: _user?['phone']?.toString() ?? '');
    final city = TextEditingController(text: _user?['city']?.toString() ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Ubah profil'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Nama'),
              ),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Telepon'),
              ),
              TextField(
                controller: city,
                decoration: const InputDecoration(labelText: 'Kota'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    final body = {
      'name': name.text.trim(),
      'phone': phone.text.trim(),
      'city': city.text.trim(),
    };
    name.dispose();
    phone.dispose();
    city.dispose();

    if (ok != true) return;
    if ((body['name'] as String).isEmpty) {
      _snack('Nama tidak boleh kosong.');
      return;
    }

    try {
      final updated = await AuthService.updateProfile(body);
      if (mounted) setState(() => _user = updated);
      _snack('Profil disimpan.');
    } catch (e) {
      _snack('Gagal menyimpan: ${_errText(e)}');
    }
  }

  Future<void> _updateLocation() async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _snack('Izin lokasi ditolak. Aktifkan izin lokasi di browser.');
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      final updated = await AuthService.updateProfile({
        'latitude': pos.latitude,
        'longitude': pos.longitude,
      });
      if (mounted) setState(() => _user = updated);
      _snack('Lokasi diperbarui.');
    } catch (e) {
      _snack('Gagal memperbarui lokasi: ${_errText(e)}');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Keluar?'),
        content: const Text('Anda perlu login lagi untuk memakai aplikasi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    await AuthService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null || _user == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error ?? 'Data tidak tersedia', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }

    final u = _user!;
    final name = u['name']?.toString() ?? '-';
    final lat = double.tryParse('${u['latitude']}');
    final lng = double.tryParse('${u['longitude']}');
    final hasLocation = lat != null && lng != null;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 8),
          Center(
            child: CircleAvatar(
              radius: 40,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 32),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(name, style: Theme.of(context).textTheme.titleLarge),
          ),
          Center(
            child: Text(
              u['email']?.toString() ?? '',
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: Text(_isEmpty(u['phone']) ? 'Belum diisi' : u['phone'].toString()),
            subtitle: const Text('Telepon'),
          ),
          ListTile(
            leading: const Icon(Icons.location_city_outlined),
            title: Text(_isEmpty(u['city']) ? 'Belum diisi' : u['city'].toString()),
            subtitle: const Text('Kota'),
          ),
          ListTile(
            leading: const Icon(Icons.place_outlined),
            title: Text(hasLocation
                ? '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}'
                : 'Belum diatur'),
            subtitle: const Text('Titik lokasi'),
          ),
          const Divider(),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _editProfile,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Ubah profil'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _locating ? null : _updateLocation,
            icon: _locating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: const Text('Perbarui lokasi saya'),
          ),
          const SizedBox(height: 4),
          const Text(
            'Titik lokasi dipakai sebagai lokasi awal barang yang Anda unggah.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 24),
          FilledButton.tonalIcon(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            label: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  bool _isEmpty(dynamic v) => v == null || v.toString().trim().isEmpty;
}