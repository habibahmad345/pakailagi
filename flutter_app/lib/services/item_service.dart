import 'package:http/http.dart' as http;
import 'api_client.dart';

class ItemPage {
  final List<Map<String, dynamic>> items;
  final bool hasMore;
  ItemPage(this.items, this.hasMore);
}

class ItemService {
  static Future<List<Map<String, dynamic>>> categories() async {
    final data = await ApiClient.get('/categories');
    return List<Map<String, dynamic>>.from(data);
  }

  static ItemPage _toPage(dynamic data) => ItemPage(
        List<Map<String, dynamic>>.from(data['data']),
        (data['current_page'] as int) < (data['last_page'] as int),
      );

  static Future<ItemPage> itemsPage({
    String? q,
    int? categoryId,
    String? type,
    double? lat,
    double? lng,
    double radius = 20,
    int page = 1,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      if (q != null && q.isNotEmpty) 'q': q,
      if (categoryId != null) 'category_id': categoryId,
      if (type != null) 'type': type,
      if (lat != null && lng != null) ...{
        'lat': lat,
        'lng': lng,
        'radius': radius,
      },
    };
    final data = await ApiClient.get('/items', query: query);
    return _toPage(data);
  }

  // Barang milik pengguna yang sedang login (semua status)
  static Future<ItemPage> minePage({int page = 1}) async {
    final data = await ApiClient.get('/items/mine', query: {'page': page});
    return _toPage(data);
  }

  static Future<Map<String, dynamic>> detail(int id) async {
    final data = await ApiClient.get('/items/$id');
    return Map<String, dynamic>.from(data);
  }

  static Future<void> updateStatus(int id, String status) async {
    await ApiClient.put('/items/$id', {'status': status});
  }

  // Ubah data barang (tanpa foto)
  static Future<void> update(int id, Map<String, dynamic> body) async {
    await ApiClient.put('/items/$id', body);
  }

  static Future<void> addImages(
      int itemId, List<http.MultipartFile> images) async {
    await ApiClient.postMultipart('/items/$itemId/images', {}, images);
  }

  static Future<void> deleteImage(int itemId, int imageId) async {
    await ApiClient.delete('/items/$itemId/images/$imageId');
  }

  static Future<void> delete(int id) async {
    await ApiClient.delete('/items/$id');
  }

  static Future<Map<String, dynamic>> create({
    required int categoryId,
    required String title,
    String? description,
    required String type, // 'jual' atau 'gratis'
    String? price,
    required String kondisi,
    String? city,
    double? lat,
    double? lng,
    required List<http.MultipartFile> images,
  }) async {
    final fields = <String, String>{
      'category_id': '$categoryId',
      'title': title,
      'type': type,
      'kondisi': kondisi,
      if (description != null && description.isNotEmpty)
        'description': description,
      if (type == 'jual' && price != null && price.isNotEmpty) 'price': price,
      if (city != null && city.isNotEmpty) 'city': city,
      if (lat != null && lng != null) ...{
        'latitude': '$lat',
        'longitude': '$lng',
      },
    };
    final data = await ApiClient.postMultipart('/items', fields, images);
    return Map<String, dynamic>.from(data);
  }
}