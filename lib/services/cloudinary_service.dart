// File: lib/services/cloudinary_service.dart
// Image upload / delete through Cloudinary (plan 4.4, 23.4).
//
// The API secret never touches the app. The app asks a Supabase Edge Function
// for a signed upload, then uploads straight to Cloudinary:
//
//   POST {supabaseUrl}/functions/v1/cloudinary-sign
//        headers: Authorization: Bearer <anon key>, x-firebase-token: <ID token>
//        body:    {"folder": "users/<uid>/verification"}
//        returns: {"cloud_name","api_key","timestamp","signature","folder"}
//
//   POST {supabaseUrl}/functions/v1/cloudinary-delete
//        body:    {"public_id": "..."}
//
// Requires the `http` package (flutter pub add http).
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../core/app_config.dart';

class UploadedAsset {
  const UploadedAsset({required this.url, required this.publicId});
  final String url;
  final String publicId;
}

class CloudinaryService {
  CloudinaryService._();
  static final CloudinaryService instance = CloudinaryService._();

  Future<Map<String, String>> _headers() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Please sign in again.');
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${AppConfig.supabaseAnonKey}',
      'x-firebase-token': token,
    };
  }

  /// Uploads [bytes] into [folder] (e.g. "users/{uid}/avatar").
  Future<UploadedAsset> uploadBytes(
      Uint8List bytes, {
        required String folder,
        required String fileName,
      }) async {
    final signRes = await http.post(
      Uri.parse('${AppConfig.supabaseUrl}/functions/v1/cloudinary-sign'),
      headers: await _headers(),
      body: jsonEncode({'folder': folder}),
    );
    if (signRes.statusCode != 200) {
      throw StateError('Could not start the upload (${signRes.statusCode}).');
    }
    final s = jsonDecode(signRes.body) as Map<String, dynamic>;

    final req = http.MultipartRequest(
      'POST',
      Uri.parse(
        'https://api.cloudinary.com/v1_1/${s['cloud_name']}/image/upload',
      ),
    )
      ..fields['api_key'] = '${s['api_key']}'
      ..fields['timestamp'] = '${s['timestamp']}'
      ..fields['signature'] = '${s['signature']}'
      ..fields['folder'] = '${s['folder']}'
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: fileName),
      );

    final res = await http.Response.fromStream(await req.send());
    if (res.statusCode != 200) {
      throw StateError('Upload failed (${res.statusCode}).');
    }
    final r = jsonDecode(res.body) as Map<String, dynamic>;
    return UploadedAsset(
      url: '${r['secure_url']}',
      publicId: '${r['public_id']}',
    );
  }

  /// Deletes an old asset (call before saving a replacement, plan 4.4).
  /// Failures are ignored: an orphan image must not block the user.
  Future<void> delete(String? publicId) async {
    if (publicId == null || publicId.isEmpty) return;
    try {
      await http.post(
        Uri.parse('${AppConfig.supabaseUrl}/functions/v1/cloudinary-delete'),
        headers: await _headers(),
        body: jsonEncode({'public_id': publicId}),
      );
    } catch (_) {}
  }
}