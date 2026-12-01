import 'api_client.dart';

// Jam pesan: ambil HH:mm dari teks waktu server
String messageTime(dynamic raw) {
  if (raw == null) return '';
  final s = raw.toString();
  try {
    if (s.contains('T')) {
      final d = DateTime.parse(s).toLocal();
      return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    final parts = s.split(' '); // "2026-11-21 10:30:05"
    if (parts.length >= 2 && parts[1].length >= 5) {
      return parts[1].substring(0, 5);
    }
  } catch (_) {}
  return '';
}

class ChatService {
  static Future<List<Map<String, dynamic>>> conversations() async {
    final data = await ApiClient.get('/conversations');
    return List<Map<String, dynamic>>.from(data);
  }

  // Mulai chat untuk satu barang (kalau sudah ada, dikembalikan yang lama)
  static Future<Map<String, dynamic>> start(int itemId) async {
    final data = await ApiClient.post('/conversations', {'item_id': itemId});
    return Map<String, dynamic>.from(data);
  }

  static Future<List<Map<String, dynamic>>> messages(
    int conversationId, {
    int? afterId,
  }) async {
    final data = await ApiClient.get(
      '/conversations/$conversationId/messages',
      query: afterId != null ? {'after_id': afterId} : null,
    );
    return List<Map<String, dynamic>>.from(data);
  }

  static Future<Map<String, dynamic>> send(int conversationId, String body) async {
    final data = await ApiClient.post(
      '/conversations/$conversationId/messages',
      {'body': body},
    );
    return Map<String, dynamic>.from(data);
  }
}