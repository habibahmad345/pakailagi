import 'api_client.dart';

class AuthService {
  static Future<void> login(String email, String password) async {
    final data = await ApiClient.post('/login', {
      'email': email,
      'password': password,
    });
    await ApiClient.saveToken(data['token']);
  }

  static Future<void> register({
    required String name,
    required String email,
    required String password,
    String? city,
  }) async {
    final data = await ApiClient.post('/register', {
      'name': name,
      'email': email,
      'password': password,
      if (city != null && city.isNotEmpty) 'city': city,
    });
    await ApiClient.saveToken(data['token']);
  }

  static Future<Map<String, dynamic>> me() async {
    final data = await ApiClient.get('/me');
    return Map<String, dynamic>.from(data);
  }

  static Future<Map<String, dynamic>> updateProfile(
      Map<String, dynamic> body) async {
    final data = await ApiClient.put('/profile', body);
    return Map<String, dynamic>.from(data);
  }

  static Future<void> logout() async {
    try {
      await ApiClient.post('/logout', {});
    } catch (_) {}
    await ApiClient.clearToken();
  }
}