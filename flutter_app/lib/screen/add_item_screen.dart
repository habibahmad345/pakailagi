import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../services/api_client.dart';
import '../services/item_service.dart';

class _Photo {
  final String name;
  final Uint8List bytes;
  _Photo(this.name, this.bytes);
}

class AddItemScreen extends StatefulWidget {
  const AddItemScreen({super.key});

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  static const _maxPhotos = 5;
  static const _maxPhotoBytes = 1536 * 1024; // 1,5 MB per foto

  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _price = TextEditingController();
  final _city = TextEditingController();
  final _picker = ImagePicker();

  List<Map<String, dynamic>> _categories = [];
  int? _categoryId;
  String _type = 'jual';
  String _kondisi = 'baik';
  final List<_Photo> _photos = [];
  double? _lat;
  double? _lng;

  bool _saving = false;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await ItemService.categories();
      if (mounted) setState(() => _categories = cats);
    } catch (e) {
      _snack('Kategori gagal dimuat: $e');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickPhotos() async {
    if (_photos.length >= _maxPhotos) {
      _snack('Maksimal $_maxPhotos foto.');
      return;
    }
    try {
      final picked = await _picker.pickMultiImage();
      for (final x in picked) {
        if (_photos.length >= _maxPhotos) {
          _snack('Maksimal $_maxPhotos foto, sisanya diabaikan.');
          break;
        }
        final bytes = await x.readAsBytes();
        if (bytes.length > _maxPhotoBytes) {
          _snack('${x.name} lebih dari 1,5 MB. Kecilkan dulu fotonya.');
          continue;
        }
        _photos.add(_Photo(x.name, bytes));
      }
      if (mounted) setState(() {});
    } catch (e) {
      _snack('Gagal memilih foto: $e');
    }
  }

  Future<void> _useLocation() async {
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
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
    } catch (e) {
      _snack('Tidak bisa mengambil lokasi: $e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_photos.isEmpty) {
      _snack('Tambahkan minimal satu foto.');
      return;
    }

    setState(() => _saving = true);
    try {
      await ItemService.create(
        categoryId: _categoryId!,
        title: _title.text.trim(),
        description: _desc.text.trim(),
        type: _type,
        price: _price.text.trim(),
        kondisi: _kondisi,
        city: _city.text.trim(),
        lat: _lat,
        lng: _lng,
        images: [
          for (final p in _photos)
            http.MultipartFile.fromBytes('images[]', p.bytes, filename: p.name),
        ],
      );
      if (!mounted) return;
      _snack('Barang berhasil diunggah.');
      Navigator.of(context).pop(true);
    } catch (e) {
      _snack(e is ApiException ? e.message : 'Gagal mengunggah: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _price.dispose();
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Jual / Beri Barang')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ---------- Foto ----------
            const Text('Foto (maks. 5)',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            SizedBox(
              height: 96,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  InkWell(
                    onTap: _saving ? null : _pickPhotos,
                    child: Container(
                      width: 96,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined),
                          SizedBox(height: 4),
                          Text('Tambah', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                  for (var i = 0; i < _photos.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _photos[i].bytes,
                              width: 96,
                              height: 96,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: InkWell(
                              onTap: () => setState(() => _photos.removeAt(i)),
                              child: const CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.black54,
                                child: Icon(Icons.close,
                                    size: 14, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            const Text('Ukuran maksimal 1,5 MB per foto.',
                style: TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 16),

            // ---------- Judul & deskripsi ----------
            TextFormField(
              controller: _title,
              maxLength: 150,
              decoration: const InputDecoration(
                labelText: 'Judul barang',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Judul wajib diisi' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _desc,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Deskripsi',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // ---------- Kategori & kondisi ----------
            DropdownButtonFormField<int>(
              value: _categoryId,
              decoration: const InputDecoration(
                labelText: 'Kategori',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in _categories)
                  DropdownMenuItem<int>(
                    value: c['id'] as int,
                    child: Text(c['name']),
                  ),
              ],
              onChanged: (v) => setState(() => _categoryId = v),
              validator: (v) => v == null ? 'Pilih kategori' : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _kondisi,
              decoration: const InputDecoration(
                labelText: 'Kondisi',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'seperti_baru', child: Text('Seperti baru')),
                DropdownMenuItem(value: 'baik', child: Text('Baik')),
                DropdownMenuItem(value: 'cukup', child: Text('Cukup')),
                DropdownMenuItem(
                    value: 'perlu_perbaikan', child: Text('Perlu perbaikan')),
              ],
              onChanged: (v) => setState(() => _kondisi = v ?? 'baik'),
            ),
            const SizedBox(height: 16),

            // ---------- Tipe & harga ----------
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                    value: 'jual',
                    label: Text('Dijual'),
                    icon: Icon(Icons.sell_outlined)),
                ButtonSegment(
                    value: 'gratis',
                    label: Text('Gratis'),
                    icon: Icon(Icons.volunteer_activism_outlined)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            if (_type == 'jual') ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Harga',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (_type != 'jual') return null;
                  if (v == null || v.trim().isEmpty) return 'Harga wajib diisi';
                  return null;
                },
              ),
            ],
            const SizedBox(height: 16),

            // ---------- Lokasi ----------
            TextFormField(
              controller: _city,
              decoration: const InputDecoration(
                labelText: 'Kota (contoh: Gresik)',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Kota wajib diisi' : null,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _locating ? null : _useLocation,
              icon: _locating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
              label: Text(_lat == null
                  ? 'Pakai lokasi saya sekarang'
                  : 'Lokasi terpasang (${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)})'),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tanpa titik lokasi, barang tidak muncul di pencarian "Dekat saya".',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 24),

            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Unggah barang'),
            ),
          ],
        ),
      ),
    );
  }
}