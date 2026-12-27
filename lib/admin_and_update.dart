import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

const String kAppVersion = '1.0.0';
const String kSupabaseUrl = 'https://txnopujjrihrxptstolo.supabase.co';
const String kSupabaseKey =
    'sb_publishable__iTh91eOVkFwS5J5j3k3kw_btpRE-ec';

const Color _bg = Color(0xFF000000);
const Color _surface = Color(0xFF141417);
const Color _card = Color(0xFF1C1C21);
const Color _red = Color(0xFFE50914);
const Color _border = Color(0xFF26262C);

const List _adminCountries = [
  ['uz', "O'zbekiston"],
  ['ru', 'Rossiya'],
  ['tr', 'Turkiya'],
  ['kz', "Qozog'iston"],
  ['tj', 'Tojikiston'],
  ['kg', "Qirg'iziston"],
  ['az', 'Ozarbayjon'],
  ['us', 'AQSH'],
  ['uk', 'Buyuk Britaniya'],
  ['de', 'Germaniya'],
  ['kr', 'Koreya'],
  ['jp', 'Yaponiya'],
  ['fr', 'Fransiya'],
  ['ae', 'BAA'],
  ['in', 'Hindiston'],
  ['sa', 'Saudiya Arabistoni'],
  ['cn', 'Xitoy'],
  ['br', 'Braziliya'],
  ['it', 'Italiya'],
  ['es', 'Ispaniya'],
];

bool _isNewerVersion(String remote, String local) {
  final r = remote.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final l = local.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final len = r.length > l.length ? r.length : l.length;
  for (int i = 0; i < len; i++) {
    final rv = i < r.length ? r[i] : 0;
    final lv = i < l.length ? l[i] : 0;
    if (rv > lv) return true;
    if (rv < lv) return false;
  }
  return false;
}

Future checkForAppUpdate(BuildContext context) async {
  try {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/app_config?id=eq.1&select=*');
    final res = await http.get(
      uri,
      headers: {
        'apikey': kSupabaseKey,
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return;
    final list = jsonDecode(utf8.decode(res.bodyBytes));
    if (list is! List || list.isEmpty) return;
    final cfg = list.first as Map;
    final latest = (cfg['latest_version'] ?? '').toString().trim();
    final apkUrl = (cfg['apk_url'] ?? '').toString().trim();
    final changelog = (cfg['changelog'] ?? '').toString().trim();

    if (latest.isEmpty || apkUrl.isEmpty) return;
    if (!_isNewerVersion(latest, kAppVersion)) return;
    if (!context.mounted) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.system_update_rounded, color: _red),
            const SizedBox(width: 8),
            Expanded(child: Text('Yangi versiya: v$latest')),
          ],
        ),
        content: Text(
          changelog.isNotEmpty
              ? changelog
              : 'Temur TV ning yangi versiyasi tayyor. Yuklab olib ustidan yangilang.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Keyinroq', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await launchUrl(
                Uri.parse(apkUrl),
                mode: LaunchMode.externalApplication,
              );
            },
            child: const Text('Yangilash'),
          ),
        ],
      ),
    );
  } catch (_) {}
}

class AdminSession {
  final String token;
  final String email;
  final String userId;

  AdminSession({
    required this.token,
    required this.email,
    required this.userId,
  });
}

class AdminApi {
  static Future login(String email, String password) async {
    final uri = Uri.parse('$kSupabaseUrl/auth/v1/token?grant_type=password');
    final res = await http.post(
      uri,
      headers: {
        'apikey': kSupabaseKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email.trim().toLowerCase(),
        'password': password,
      }),
    );
    if (res.statusCode != 200) {
      throw Exception('Email yoki parol noto‘g‘ri.');
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map;
    final token = (data['access_token'] ?? '').toString();
    final user = (data['user'] ?? {}) as Map;
    final uid = (user['id'] ?? '').toString();
    final uEmail = (user['email'] ?? email).toString();
    return AdminSession(token: token, email: uEmail, userId: uid);
  }

  static Future uploadFile(AdminSession s, XFile file, String folder) async {
    final bytes = await file.readAsBytes();
    if (bytes.length > 50 * 1024 * 1024) {
      throw Exception('Fayl 50 MB dan katta (Supabase Free cheklovi).');
    }
    final rawName = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_$rawName';
    final path = '$folder/$fileName';
    String mime = 'application/octet-stream';
    final lower = rawName.toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) mime = 'image/jpeg';
    if (lower.endsWith('.png')) mime = 'image/png';
    if (lower.endsWith('.webp')) mime = 'image/webp';
    if (lower.endsWith('.mp4')) mime = 'video/mp4';
    if (lower.endsWith('.mkv')) mime = 'video/x-matroska';
    if (lower.endsWith('.mov')) mime = 'video/quicktime';

    final uri = Uri.parse('$kSupabaseUrl/storage/v1/object/media/$path');
    final res = await http.post(
      uri,
      headers: {
        'apikey': kSupabaseKey,
        'Authorization': 'Bearer ${s.token}',
        'Content-Type': mime,
        'x-upsert': 'true',
      },
      body: bytes,
    );
    if (res.statusCode >= 300) {
      throw Exception('Yuklanmadi: ${res.body}');
    }
    return '$kSupabaseUrl/storage/v1/object/public/media/$path';
  }

  static Future fetchMedia() async {
    final res = await http.get(
      Uri.parse('$kSupabaseUrl/rest/v1/media_items?select=*&order=id.desc'),
      headers: {'apikey': kSupabaseKey},
    );
    if (res.statusCode != 200) return [];
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return data is List ? data : [];
  }

  static Future saveMedia(AdminSession s, Map body, {dynamic id}) async {
    final headers = {
      'apikey': kSupabaseKey,
      'Authorization': 'Bearer ${s.token}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (id == null) {
      final res = await http.post(
        Uri.parse('$kSupabaseUrl/rest/v1/media_items'),
        headers: headers,
        body: jsonEncode(body),
      );
      if (res.statusCode >= 300) throw Exception('Saqlanmadi: ${res.body}');
    } else {
      final res = await http.patch(
        Uri.parse('$kSupabaseUrl/rest/v1/media_items?id=eq.$id'),
        headers: headers,
        body: jsonEncode(body),
      );
      if (res.statusCode >= 300) throw Exception('Yangilanmadi: ${res.body}');
    }
  }

  static Future deleteMedia(AdminSession s, dynamic id) async {
    final headers = {
      'apikey': kSupabaseKey,
      'Authorization': 'Bearer ${s.token}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final res = await http.delete(
      Uri.parse('$kSupabaseUrl/rest/v1/media_items?id=eq.$id'),
      headers: headers,
    );
    if (res.statusCode >= 300) throw Exception('O‘chirilmadi: ${res.body}');
  }

  static Future fetchCollections() async {
    final res = await http.get(
      Uri.parse('$kSupabaseUrl/rest/v1/collections?select=*&order=id.desc'),
      headers: {'apikey': kSupabaseKey},
    );
    if (res.statusCode != 200) return [];
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return data is List ? data : [];
  }

  static Future saveCollection(AdminSession s, Map body, {dynamic id}) async {
    final headers = {
      'apikey': kSupabaseKey,
      'Authorization': 'Bearer ${s.token}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (id == null) {
      final res = await http.post(
        Uri.parse('$kSupabaseUrl/rest/v1/collections'),
        headers: headers,
        body: jsonEncode(body),
      );
      if (res.statusCode >= 300) throw Exception('Saqlanmadi: ${res.body}');
    } else {
      final res = await http.patch(
        Uri.parse('$kSupabaseUrl/rest/v1/collections?id=eq.$id'),
        headers: headers,
        body: jsonEncode(body),
      );
      if (res.statusCode >= 300) throw Exception('Yangilanmadi: ${res.body}');
    }
  }

  static Future deleteCollection(AdminSession s, dynamic id) async {
    final headers = {
      'apikey': kSupabaseKey,
      'Authorization': 'Bearer ${s.token}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final res = await http.delete(
      Uri.parse('$kSupabaseUrl/rest/v1/collections?id=eq.$id'),
      headers: headers,
    );
    if (res.statusCode >= 300) throw Exception('O‘chirilmadi: ${res.body}');
  }

  static Future fetchHiddenChannels() async {
    final res = await http.get(
      Uri.parse('$kSupabaseUrl/rest/v1/hidden_channels?select=channel_key'),
      headers: {'apikey': kSupabaseKey},
    );
    if (res.statusCode != 200) return [];
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data is! List) return [];
    return data.map((e) => (e['channel_key'] ?? '').toString()).toList();
  }

  static Future setChannelHidden(
      AdminSession s, String key, bool hidden) async {
    final headers = {
      'apikey': kSupabaseKey,
      'Authorization': 'Bearer ${s.token}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (hidden) {
      await http.post(
        Uri.parse('$kSupabaseUrl/rest/v1/hidden_channels'),
        headers: headers,
        body: jsonEncode({'channel_key': key}),
      );
    } else {
      await http.delete(
        Uri.parse(
            '$kSupabaseUrl/rest/v1/hidden_channels?channel_key=eq.${Uri.encodeComponent(key)}'),
        headers: headers,
      );
    }
  }

  static Future fetchIptvCountry(String code) async {
    try {
      final res = await http
          .get(Uri.parse('https://iptv-org.github.io/iptv/countries/$code.m3u'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return [];
      final text = utf8.decode(res.bodyBytes, allowMalformed: true);
      final lines = text.split('\n');
      final list = [];
      String name = '';
      for (final raw in lines) {
        final line = raw.trim();
        if (line.startsWith('#EXTINF:')) {
          final i = line.lastIndexOf(',');
          name = i != -1 ? line.substring(i + 1).trim() : 'TV Kanal';
        } else if (line.isNotEmpty && !line.startsWith('#')) {
          list.add({
            'key': '$code::$name',
            'name': name,
            'url': line,
          });
          name = '';
        }
      }
      return list;
    } catch (_) {
      return [];
    }
  }

  static Future fetchConfig() async {
    final res = await http.get(
      Uri.parse('$kSupabaseUrl/rest/v1/app_config?id=eq.1&select=*'),
      headers: {'apikey': kSupabaseKey},
    );
    if (res.statusCode != 200) return {};
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data is List && data.isNotEmpty) return data.first as Map;
    return {};
  }

  static Future saveConfig(AdminSession s, Map body) async {
    final headers = {
      'apikey': kSupabaseKey,
      'Authorization': 'Bearer ${s.token}',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final res = await http.patch(
      Uri.parse('$kSupabaseUrl/rest/v1/app_config?id=eq.1'),
      headers: headers,
      body: jsonEncode(body),
    );
    if (res.statusCode >= 300) throw Exception('Saqlanmadi: ${res.body}');
  }
}

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State {
  AdminSession? _session;
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _picker = ImagePicker();

  bool _busy = false;
  String _error = '';
  int _tab = 0;
  int _tvMode = 0; // 0 = O'z kanallarim, 1 = Barcha davlatlar

  List _items = [];
  List _collections = [];
  List _hiddenKeys = [];
  List _countryChannels = [];
  String _selectedCountry = 'uz';
  String _tvQuery = '';
  bool _tvLoading = false;

  final _verCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _logCtrl = TextEditingController();

  Future _doLogin() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final s = await AdminApi.login(_emailCtrl.text, _passCtrl.text);
      _session = s;
      await _reload();
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future _reload() async {
    final list = await AdminApi.fetchMedia();
    final cols = await AdminApi.fetchCollections();
    final hidden = await AdminApi.fetchHiddenChannels();
    final cfg = await AdminApi.fetchConfig();
    if (!mounted) return;
    setState(() {
      _items = list;
      _collections = cols;
      _hiddenKeys = hidden;
      _verCtrl.text = (cfg['latest_version'] ?? kAppVersion).toString();
      _urlCtrl.text = (cfg['apk_url'] ?? '').toString();
      _logCtrl.text = (cfg['changelog'] ?? '').toString();
    });
  }

  Future _loadCountry(String code) async {
    setState(() {
      _selectedCountry = code;
      _tvLoading = true;
    });
    final list = await AdminApi.fetchIptvCountry(code);
    final hidden = await AdminApi.fetchHiddenChannels();
    if (!mounted) return;
    setState(() {
      _countryChannels = list;
      _hiddenKeys = hidden;
      _tvLoading = false;
    });
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future _openMediaEditor({Map? existing, bool forceLive = false}) async {
    final titleCtrl =
        TextEditingController(text: (existing?['title'] ?? '').toString());
    final catCtrl = TextEditingController(
        text: (existing?['category'] ?? (forceLive ? 'TV' : 'Filmlar'))
            .toString());
    final yearCtrl =
        TextEditingController(text: (existing?['year'] ?? '2026').toString());
    final rateCtrl =
        TextEditingController(text: (existing?['rating'] ?? '8.5').toString());
    final qualCtrl = TextEditingController(
        text: (existing?['quality'] ?? (forceLive ? 'LIVE' : 'FHD'))
            .toString());
    final descCtrl = TextEditingController(
        text: (existing?['description'] ?? '').toString());
    final streamCtrl = TextEditingController(
        text: (existing?['stream_url'] ?? '').toString());
    final posterCtrl = TextEditingController(
        text: (existing?['poster_url'] ?? '').toString());
    bool isLive = existing != null ? existing['is_live'] == true : forceLive;
    bool uploadingPoster = false;
    bool uploadingVideo = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 18, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'Yangi qo‘shish' : 'Tahrirlash',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                _field(titleCtrl, 'Nomi'),
                _field(catCtrl, 'To‘plam / Janr (category)'),
                Row(
                  children: [
                    Expanded(child: _field(posterCtrl, 'Poster havolasi')),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: _card),
                        icon: uploadingPoster
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: _red),
                              )
                            : const Icon(Icons.image_rounded,
                                color: Colors.white),
                        onPressed: uploadingPoster
                            ? null
                            : () async {
                                final f = await _picker.pickImage(
                                    source: ImageSource.gallery);
                                if (f == null) return;
                                setS(() => uploadingPoster = true);
                                try {
                                  final url = await AdminApi.uploadFile(
                                      _session!, f, 'posters');
                                  posterCtrl.text = url;
                                  _toast('Poster yuklandi!');
                                } catch (e) {
                                  _toast('$e');
                                } finally {
                                  setS(() => uploadingPoster = false);
                                }
                              },
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                        child: _field(streamCtrl, 'Video havolasi (R2 / mp4)')),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: _card),
                        icon: uploadingVideo
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: _red),
                              )
                            : const Icon(Icons.video_library_rounded,
                                color: Colors.white),
                        onPressed: uploadingVideo
                            ? null
                            : () async {
                                final f = await _picker.pickVideo(
                                    source: ImageSource.gallery);
                                if (f == null) return;
                                setS(() => uploadingVideo = true);
                                try {
                                  final url = await AdminApi.uploadFile(
                                      _session!, f, 'videos');
                                  streamCtrl.text = url;
                                  _toast('Video yuklandi!');
                                } catch (e) {
                                  _toast('$e');
                                } finally {
                                  setS(() => uploadingVideo = false);
                                }
                              },
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(child: _field(yearCtrl, 'Yil')),
                    const SizedBox(width: 8),
                    Expanded(child: _field(qualCtrl, 'Sifat')),
                    const SizedBox(width: 8),
                    Expanded(child: _field(rateCtrl, 'Reyting')),
                  ],
                ),
                _field(descCtrl, 'Tavsif'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Jonli TV kanalmi?'),
                  value: isLive,
                  activeColor: _red,
                  onChanged: (v) => setS(() => isLive = v),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty ||
                        streamCtrl.text.trim().isEmpty) {
                      _toast('Nomi va video havolasi shart!');
                      return;
                    }
                    try {
                      await AdminApi.saveMedia(
                        _session!,
                        {
                          'title': titleCtrl.text.trim(),
                          'category': catCtrl.text.trim(),
                          'year': yearCtrl.text.trim(),
                          'rating': rateCtrl.text.trim(),
                          'quality': qualCtrl.text.trim(),
                          'description': descCtrl.text.trim(),
                          'stream_url': streamCtrl.text.trim(),
                          'poster_url': posterCtrl.text.trim(),
                          'is_live': isLive,
                        },
                        id: existing?['id'],
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      await _reload();
                    } catch (e) {
                      _toast('$e');
                    }
                  },
                  child: const Text('Saqlash',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future _openCollectionEditor({Map? existing}) async {
    final titleCtrl =
        TextEditingController(text: (existing?['title'] ?? '').toString());
    final descCtrl = TextEditingController(
        text: (existing?['description'] ?? '').toString());
    bool featured = existing?['is_featured'] == true;
    final rawIds = existing?['movie_ids'];
    final selected = rawIds is List
        ? rawIds.map((e) => e.toString()).toList()
        : [];
    final movies =
        _items.where((e) => e is Map && e['is_live'] != true).toList();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.8,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'Yangi to‘plam' : 'To‘plamni tahrirlash',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                _field(titleCtrl, 'To‘plam nomi'),
                _field(descCtrl, 'Tavsif'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Asosiy bannerda chiqsinmi?'),
                  value: featured,
                  activeColor: _red,
                  onChanged: (v) => setS(() => featured = v),
                ),
                const Text('Kinolarni tanlang:',
                    style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 6),
                Expanded(
                  child: ListView.builder(
                    itemCount: movies.length,
                    itemBuilder: (_, i) {
                      final m = movies[i] as Map;
                      final id = m['id'].toString();
                      final checked = selected.contains(id);
                      return CheckboxListTile(
                        value: checked,
                        activeColor: _red,
                        title: Text((m['title'] ?? '').toString()),
                        subtitle: Text((m['category'] ?? '').toString(),
                            style: const TextStyle(fontSize: 12)),
                        onChanged: (v) {
                          setS(() {
                            if (v == true) {
                              if (!selected.contains(id)) selected.add(id);
                            } else {
                              selected.remove(id);
                            }
                          });
                        },
                      );
                    },
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    try {
                      await AdminApi.saveCollection(
                        _session!,
                        {
                          'title': titleCtrl.text.trim(),
                          'description': descCtrl.text.trim(),
                          'is_featured': featured,
                          'movie_ids': selected,
                        },
                        id: existing?['id'],
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      await _reload();
                    } catch (e) {
                      _toast('$e');
                    }
                  },
                  child: const Text('Saqlash',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: _card,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_session == null) {
      return Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(title: const Text('Admin Kirish')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.admin_panel_settings_rounded,
                  color: _red, size: 58),
              const SizedBox(height: 18),
              _field(_emailCtrl, 'Admin email'),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Parol',
                    filled: true,
                    fillColor: _card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              if (_error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(_error, style: const TextStyle(color: _red)),
                ),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _red,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _busy ? null : _doLogin,
                  child: _busy
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Kirish',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final movies =
        _items.where((e) => e is Map && e['is_live'] != true).toList();
    final tvList =
        _items.where((e) => e is Map && e['is_live'] == true).toList();

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Admin Panel'),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh_rounded), onPressed: _reload),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => setState(() => _session = null),
          ),
        ],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              onPressed: () => _openMediaEditor(forceLive: false),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Kino qo‘shish'),
            )
          : _tab == 1
              ? FloatingActionButton.extended(
                  backgroundColor: _red,
                  foregroundColor: Colors.white,
                  onPressed: () => _openCollectionEditor(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('To‘plam qo‘shish'),
                )
              : (_tab == 2 && _tvMode == 0)
                  ? FloatingActionButton.extended(
                      backgroundColor: _red,
                      foregroundColor: Colors.white,
                      onPressed: () => _openMediaEditor(forceLive: true),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('TV qo‘shish'),
                    )
                  : null,
      bottomNavigationBar: NavigationBar(
        backgroundColor: _surface,
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 2 && _tvMode == 1 && _countryChannels.isEmpty) {
            _loadCountry(_selectedCountry);
          }
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.movie_rounded), label: 'Kinolar'),
          NavigationDestination(
              icon: Icon(Icons.layers_rounded), label: 'To‘plam'),
          NavigationDestination(icon: Icon(Icons.tv_rounded), label: 'TV'),
          NavigationDestination(
              icon: Icon(Icons.system_update_rounded), label: 'Yangilash'),
        ],
      ),
      body: _tab == 0
          ? _buildMediaList(movies)
          : _tab == 1
              ? _buildCollectionsList()
              : _tab == 2
                  ? _buildTvManager(tvList)
                  : _buildUpdateTab(),
    );
  }

  Widget _buildMediaList(List list) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final m = list[i] as Map;
        return Container(
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: ListTile(
            title: Text(
              (m['title'] ?? '').toString(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${m['category'] ?? ''} · ${m['quality'] ?? ''}',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_rounded, color: Colors.white70),
                  onPressed: () => _openMediaEditor(existing: m),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_rounded, color: _red),
                  onPressed: () async {
                    try {
                      await AdminApi.deleteMedia(_session!, m['id']);
                      await _reload();
                    } catch (e) {
                      _toast('$e');
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCollectionsList() {
    if (_collections.isEmpty) {
      return const Center(
        child: Text('Hali to‘plam yaratilmagan',
            style: TextStyle(color: Colors.white54)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
      itemCount: _collections.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final c = _collections[i] as Map;
        final ids = c['movie_ids'] is List ? (c['movie_ids'] as List).length : 0;
        return Container(
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: ListTile(
            title: Text(
              (c['title'] ?? '').toString(),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '$ids ta kino${c['is_featured'] == true ? ' · Asosiy' : ''}',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_rounded, color: Colors.white70),
                  onPressed: () => _openCollectionEditor(existing: c),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_rounded, color: _red),
                  onPressed: () async {
                    try {
                      await AdminApi.deleteCollection(_session!, c['id']);
                      await _reload();
                    } catch (e) {
                      _toast('$e');
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTvManager(List ownTv) {
    final q = _tvQuery.trim().toLowerCase();
    final filtered = _countryChannels.where((e) {
      if (q.isEmpty) return true;
      return (e['name'] ?? '').toString().toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text("O'z kanallarim"),
                  selected: _tvMode == 0,
                  selectedColor: _red,
                  onSelected: (_) => setState(() => _tvMode = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: const Text('Barcha davlatlar'),
                  selected: _tvMode == 1,
                  selectedColor: _red,
                  onSelected: (_) {
                    setState(() => _tvMode = 1);
                    if (_countryChannels.isEmpty) _loadCountry(_selectedCountry);
                  },
                ),
              ),
            ],
          ),
        ),
        if (_tvMode == 0)
          Expanded(child: _buildMediaList(ownTv))
        else ...[
          SizedBox(
            height: 42,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              scrollDirection: Axis.horizontal,
              itemCount: _adminCountries.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final c = _adminCountries[i] as List;
                final active = _selectedCountry == c[0];
                return ChoiceChip(
                  label: Text('${c[1]}'),
                  selected: active,
                  selectedColor: _red,
                  onSelected: (_) => _loadCountry(c[0].toString()),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: TextField(
              onChanged: (v) => setState(() => _tvQuery = v),
              decoration: InputDecoration(
                hintText: 'Kanal qidirish...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: _card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: _tvLoading
                ? const Center(child: CircularProgressIndicator(color: _red))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final ch = filtered[i] as Map;
                      final key = (ch['key'] ?? '').toString();
                      final isHidden = _hiddenKeys.contains(key);
                      return SwitchListTile(
                        title: Text(
                          (ch['name'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          isHidden ? 'Yashirilgan' : 'Ko‘rinib turibdi',
                          style: TextStyle(
                            fontSize: 12,
                            color: isHidden ? _red : Colors.greenAccent,
                          ),
                        ),
                        value: !isHidden,
                        activeColor: Colors.green,
                        onChanged: (visible) async {
                          await AdminApi.setChannelHidden(
                              _session!, key, !visible);
                          setState(() {
                            if (visible) {
                              _hiddenKeys.remove(key);
                            } else {
                              if (!_hiddenKeys.contains(key)) {
                                _hiddenKeys.add(key);
                              }
                            }
                          });
                        },
                      );
                    },
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buildUpdateTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Barcha foydalanuvchilarga yangilanish yuborish',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        _field(_verCtrl, 'Oxirgi versiya (masalan: 1.0.1)'),
        _field(_urlCtrl, 'Temur-TV.apk havolasi'),
        _field(_logCtrl, 'Nimalar yangilandi'),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _red,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: () async {
            try {
              await AdminApi.saveConfig(_session!, {
                'latest_version': _verCtrl.text.trim(),
                'apk_url': _urlCtrl.text.trim(),
                'changelog': _logCtrl.text.trim(),
              });
              _toast('Yangilanish saqlandi!');
            } catch (e) {
              _toast('$e');
            }
          },
          child: const Text('Saqlash'),
        ),
      ],
    );
  }
}
