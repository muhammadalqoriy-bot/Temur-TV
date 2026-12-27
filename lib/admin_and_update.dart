import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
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
              final target = Uri.parse(apkUrl);
              await launchUrl(target, mode: LaunchMode.externalApplication);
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

  Map get headers => {
        'apikey': kSupabaseKey,
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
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
        'email': email.trim(),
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

  static Future fetchMedia() async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/media_items?select=*&order=id.desc');
    final res = await http.get(uri, headers: {'apikey': kSupabaseKey});
    if (res.statusCode != 200) return [];
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data is List) return data;
    return [];
  }

  static Future fetchConfig() async {
    final uri = Uri.parse('$kSupabaseUrl/rest/v1/app_config?id=eq.1&select=*');
    final res = await http.get(uri, headers: {'apikey': kSupabaseKey});
    if (res.statusCode != 200) return {};
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data is List && data.isNotEmpty) return data.first as Map;
    return {};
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

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State {
  AdminSession? _session;
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _busy = false;
  String _error = '';
  int _tab = 0;
  List _items = [];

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
    final cfg = await AdminApi.fetchConfig();
    if (!mounted) return;
    setState(() {
      _items = list;
      _verCtrl.text = (cfg['latest_version'] ?? kAppVersion).toString();
      _urlCtrl.text = (cfg['apk_url'] ?? '').toString();
      _logCtrl.text = (cfg['changelog'] ?? '').toString();
    });
  }

  Future _openEditor({Map? existing, bool forceLive = false}) async {
    final titleCtrl = TextEditingController(
        text: (existing?['title'] ?? '').toString());
    final catCtrl = TextEditingController(
        text: (existing?['category'] ?? (forceLive ? 'TV' : 'Filmlar')).toString());
    final yearCtrl = TextEditingController(
        text: (existing?['year'] ?? '2026').toString());
    final rateCtrl = TextEditingController(
        text: (existing?['rating'] ?? '8.5').toString());
    final qualCtrl = TextEditingController(
        text: (existing?['quality'] ?? (forceLive ? 'LIVE' : 'FHD')).toString());
    final descCtrl = TextEditingController(
        text: (existing?['description'] ?? '').toString());
    final streamCtrl = TextEditingController(
        text: (existing?['stream_url'] ?? '').toString());
    final posterCtrl = TextEditingController(
        text: (existing?['poster_url'] ?? '').toString());
    bool isLive = existing != null ? existing['is_live'] == true : forceLive;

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
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                _field(titleCtrl, 'Nomi'),
                _field(catCtrl, 'To‘plam / Janr (category)'),
                _field(streamCtrl, 'Video havolasi (R2 / m3u8 / mp4)'),
                _field(posterCtrl, 'Poster rasmi havolasi'),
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
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('$e')),
                        );
                      }
                    }
                  },
                  child: const Text('Saqlash', style: TextStyle(fontWeight: FontWeight.w700)),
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
              const Icon(Icons.admin_panel_settings_rounded, color: _red, size: 58),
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
                      : const Text('Kirish', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final movies = _items.where((e) => e is Map && e['is_live'] != true).toList();
    final tvList = _items.where((e) => e is Map && e['is_live'] == true).toList();

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Admin Panel'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _reload),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => setState(() => _session = null),
          ),
        ],
      ),
      floatingActionButton: _tab < 2
          ? FloatingActionButton.extended(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              onPressed: () => _openEditor(forceLive: _tab == 1),
              icon: const Icon(Icons.add_rounded),
              label: Text(_tab == 0 ? 'Kino qo‘shish' : 'TV qo‘shish'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        backgroundColor: _surface,
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.movie_rounded), label: 'Kinolar'),
          NavigationDestination(icon: Icon(Icons.tv_rounded), label: 'TV'),
          NavigationDestination(icon: Icon(Icons.system_update_rounded), label: 'Yangilash'),
        ],
      ),
      body: _tab == 2
          ? ListView(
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
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Yangilanish saqlandi!')),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('$e')),
                        );
                      }
                    }
                  },
                  child: const Text('Saqlash'),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
              itemCount: _tab == 0 ? movies.length : tvList.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final m = (_tab == 0 ? movies[i] : tvList[i]) as Map;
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
                          onPressed: () => _openEditor(existing: m),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_rounded, color: _red),
                          onPressed: () async {
                            try {
                              await AdminApi.deleteMedia(_session!, m['id']);
                              await _reload();
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('$e')),
                                );
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
