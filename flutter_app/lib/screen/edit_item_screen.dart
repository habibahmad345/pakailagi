import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../services/api_client.dart';
import '../services/item_service.dart';

class _NewPhoto {
  final String name;
  final Uint8List bytes;
  _NewPhoto(this.name, this.bytes);
}

class EditItemScreen extends StatefulWidget {
  final int itemId;
  const EditItemScreen({super.key, required this.itemId});

  @override
  State<EditItemScreen> createState() => _EditItemScreenState();
}

class _EditItemScreenState extends State<EditItemScreen> {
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

  final List<Map<String, dynamic>> _existing = []; // foto yang sudah tersimpan
  final Set<int> _removedIds = {}; // foto lama yang akan dihapus
  final List<_NewPhoto> _newPhotos = []; // foto baru yang akan ditambahkan

  double? _lat;
  double? _lng;

  bool _loading = true;
  bool _saving = false;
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
      final cats = await ItemService.categories();
      final item = await ItemService.detail(widget.itemId);
      if (!mounted) return;

      final price = double.tryParse(item['price'].toString());

      setState(() {
        _categories = cats;
        _categoryId = item['category_id'] as int?;
        _title.text = item['title']?.toString() ?? '';
        _desc.text = item['description']?.toString() ?? '';
        _type = item['type']?.toString() ?? 'jual';
        _kondisi = item['kondisi']?.toString() ?? 'baik';
        _price.text =
            (price != null && price > 0) ? price.round().toString() : '';
        _city.text = item['city']?.toString() ?? '';
        _lat = double.tryParse('${item['latitude']}');
        _lng = double.tryParse('${item['longitude']}');
        _existing
          ..clear()
          ..addAll(List<Map<String, dynamic>>.from(item['images'] ?? []));
        _removedIds.clear();
        _newPhotos.clear();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _keptPhotos =>
      _existing.where((p) => !_removedIds.contains(p['id'])).toList();

  int get _totalPhotos => _keptPhotos.length + _newPhotos.length;

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickPhotos() async {
    if (_totalPhotos >= _maxPhotos) {
      _snack('Maksimal $_maxPhotos foto.');
      return;
    }
    try {
      final picked = await _picker.pickMultiImage();
      for (final x in picked) {
        if (_totalPhotos >= _maxPhotos) {
          _snack('Maksimal $_maxPhotos foto, sisanya diabaikan.');
          break;
        }
        final bytes = await x.readAsBytes();
        if (bytes.length > _maxPhotoBytes) {
          _snack('${x.name} lebih dari 1,5 MB. Kecilkan dulu fotonya.');
          continue;
        }
        _newPhotos.add(_NewPhoto(x.name, bytes));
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_totalPhotos == 0) {
      _snack('Barang harus punya minimal satu foto.');
      return;
    }

    setState(() => _saving = true);
    try {
      // 1. Ubah data barang
      await ItemService.update(widget.itemId, {
        'category_id': _categoryId,
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'type': _type,
        'price': _type == 'jual' ? int.tryParse(_price.text.trim()) ?? 0 : 0,
        'kondisi': _kondisi,
        'city': _city.text.trim(),
        if (_lat != null && _lng != null) ...{
          'latitude': _lat,
          'longitude': _lng,
        },
      });

      // 2. Hapus foto lama yang ditandai (dulu, supaya batas 5 foto aman)
      for (final id in _removedIds.toList()) {
        await ItemService.deleteImage(widget.itemId, id);
        _removedIds.remove(id);
      }

      // 3. Tambah foto baru
      if (_newPhotos.isNotEmpty) {
        await ItemService.addImages(widget.itemId, [
          for (final p in _newPhotos)
            http.MultipartFile.fromBytes('images[]', p.bytes, filename: p.name),
        ]);
      }

      if (!mounted) return;
      _snack('Perubahan disimpan.');
      Navigator.of(context).pop(true);
    } catch (e) {
      _snack(e is ApiException ? e.message : 'Gagal menyimpan: $e');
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
      appBar: AppBar(title: const Text('Ubah Barang')),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ---------- Foto ----------
          Text('Foto ($_totalPhotos/$_maxPhotos)',
              style: const TextStyle(fontWeight: FontWeight.w600)),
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
                // foto lama
                for (final p in _keptPhotos)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            p['url'].toString(),
                            width: 96,
                            height: 96,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              width: 96,
                              height: 96,
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.image_not_supported_outlined),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: InkWell(
                            onTap: () =>
                                setState(() => _removedIds.add(p['id'] as int)),
                            child: const CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.black54,
                              child:
                                  Icon(Icons.close, size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                // foto baru
                for (var i = 0; i < _newPhotos.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            _newPhotos[i].bytes,
                            width: 96,
                            height: 96,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          left: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.green,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text('Baru',
                                style:
                                    TextStyle(color: Colors.white, fontSize: 10)),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: InkWell(
                            onTap: () => setState(() => _newPhotos.removeAt(i)),
                            child: const CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.black54,
                              child:
                                  Icon(Icons.close, size: 14, color: Colors.white),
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
          Text(
            _removedIds.isEmpty
                ? 'Ketuk ✕ untuk menghapus foto. Ukuran maksimal 1,5 MB per foto.'
                : '${_removedIds.length} foto akan dihapus saat Anda menyimpan.',
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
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
            value: _categories.any((c) => c['id'] == _categoryId)
                ? _categoryId
                : null,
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
                : 'Titik lokasi: ${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)} (ketuk untuk perbarui)'),
          ),
          const SizedBox(height: 24),

          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Simpan perubahan'),
          ),
        ],
      ),
    );
  }
}