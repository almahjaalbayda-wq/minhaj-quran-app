import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AyahItem {
  final int numberInSurah;
  final int globalNumber;
  final String text;
  final Map<String, String> tafsirs;

  AyahItem({
    required this.numberInSurah,
    required this.globalNumber,
    required this.text,
    required this.tafsirs,
  });

  Map<String, dynamic> toJson() => {
        'n': numberInSurah,
        'g': globalNumber,
        't': text,
        'tf': tafsirs,
      };

  factory AyahItem.fromJson(Map<String, dynamic> j) => AyahItem(
        numberInSurah: (j['n'] as num).toInt(),
        globalNumber: (j['g'] as num).toInt(),
        text: (j['t'] ?? '').toString(),
        tafsirs: Map<String, String>.from(j['tf'] ?? const {}),
      );
}

class SearchHit {
  final int surahNumber;
  final String surahNameAr;
  final int ayahNumber;
  final String text;

  SearchHit({
    required this.surahNumber,
    required this.surahNameAr,
    required this.ayahNumber,
    required this.text,
  });
}

class FavAyah {
  final int surahNumber;
  final String surahNameAr;
  final int ayahNumber;
  final String text;
  final String tafsir;

  FavAyah({
    required this.surahNumber,
    required this.surahNameAr,
    required this.ayahNumber,
    required this.text,
    required this.tafsir,
  });

  String get key => '$surahNumber:$ayahNumber';

  Map<String, dynamic> toJson() => {
        's': surahNumber,
        'sn': surahNameAr,
        'a': ayahNumber,
        't': text,
        'tf': tafsir,
      };

  factory FavAyah.fromJson(Map<String, dynamic> j) => FavAyah(
        surahNumber: (j['s'] as num).toInt(),
        surahNameAr: (j['sn'] ?? '').toString(),
        ayahNumber: (j['a'] as num).toInt(),
        text: (j['t'] ?? '').toString(),
        tafsir: (j['tf'] ?? '').toString(),
      );
}

class QuranService {
  static const _editions = 'quran-uthmani,ar.muyassar,ar.jalalayn,en.sahih,fr.hamidullah';

  static Future<List<AyahItem>> loadSurah(int surahNumber) async {
    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'surah_v1_$surahNumber';
    final cached = prefs.getString(cacheKey);
    if (cached != null && cached.isNotEmpty) {
      try {
        final list = jsonDecode(cached) as List<dynamic>;
        return list
            .map((e) => AyahItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {}
    }

    final uri = Uri.parse(
      'https://api.alquran.cloud/v1/surah/$surahNumber/editions/$_editions',
    );
    final resp = await http.get(uri).timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final dataList = decoded['data'] as List<dynamic>? ?? [];
    if (dataList.isEmpty) {
      throw Exception('Empty data');
    }

    final uthmaniAyahs = (dataList[0]['ayahs'] as List<dynamic>);
    final editionMaps = <String, List<dynamic>>{};
    for (var i = 1; i < dataList.length; i++) {
      final ed = dataList[i] as Map<String, dynamic>;
      final id = (ed['edition']?['identifier'] ?? '').toString();
      if (id.isNotEmpty) {
        editionMaps[id] = (ed['ayahs'] as List<dynamic>? ?? []);
      }
    }

    final items = <AyahItem>[];
    for (var idx = 0; idx < uthmaniAyahs.length; idx++) {
      final a = uthmaniAyahs[idx] as Map<String, dynamic>;
      final tf = <String, String>{};
      editionMaps.forEach((id, ayahs) {
        if (idx < ayahs.length) {
          tf[id] = (ayahs[idx]['text'] ?? '').toString();
        }
      });
      items.add(AyahItem(
        numberInSurah: (a['numberInSurah'] as num).toInt(),
        globalNumber: (a['number'] as num).toInt(),
        text: (a['text'] ?? '').toString(),
        tafsirs: tf,
      ));
    }

    await prefs.setString(
      cacheKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
    return items;
  }

  static Future<bool> isSurahCached(int surahNumber) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey('surah_v1_$surahNumber');
  }

  static Future<Set<int>> cachedSurahNumbers() async {
    final prefs = await SharedPreferences.getInstance();
    final out = <int>{};
    for (final k in prefs.getKeys()) {
      if (k.startsWith('surah_v1_')) {
        final n = int.tryParse(k.substring('surah_v1_'.length));
        if (n != null) out.add(n);
      }
    }
    return out;
  }

  static Future<List<SearchHit>> searchQuran(String query) async {
    final q = query.trim();
    if (q.length < 2) return [];
    final uri = Uri.parse(
      'https://api.alquran.cloud/v1/search/${Uri.encodeComponent(q)}/all/quran-simple-clean',
    );
    final resp = await http.get(uri).timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) return [];
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final matches = (decoded['data']?['matches'] as List<dynamic>?) ?? [];
    return matches.take(80).map((m) {
      final map = m as Map<String, dynamic>;
      final s = map['surah'] as Map<String, dynamic>? ?? {};
      return SearchHit(
        surahNumber: (s['number'] as num?)?.toInt() ?? 1,
        surahNameAr: (s['name'] ?? '').toString(),
        ayahNumber: (map['numberInSurah'] as num?)?.toInt() ?? 1,
        text: (map['text'] ?? '').toString(),
      );
    }).toList();
  }

  static String surahAudioUrl(String reciterId, int surahNumber) {
    return 'https://cdn.islamic.network/quran/audio-surah/128/$reciterId/$surahNumber.mp3';
  }

  static String ayahAudioUrl(String reciterId, int globalAyahNumber) {
    return 'https://cdn.islamic.network/quran/audio/128/$reciterId/$globalAyahNumber.mp3';
  }

  static Future<Map<String, int>?> getLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getInt('last_surah');
    final a = prefs.getInt('last_ayah');
    if (s == null || a == null) return null;
    return {'surah': s, 'ayah': a};
  }

  static Future<void> setLastRead(int surah, int ayah) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_surah', surah);
    await prefs.setInt('last_ayah', ayah);
  }

  static Future<List<FavAyah>> getFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('fav_ayahs_v1');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => FavAyah.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> toggleFavorite(FavAyah fav) async {
    final prefs = await SharedPreferences.getInstance();
    final list = await getFavorites();
    final idx = list.indexWhere((e) => e.key == fav.key);
    bool added;
    if (idx >= 0) {
      list.removeAt(idx);
      added = false;
    } else {
      list.insert(0, fav);
      added = true;
    }
    await prefs.setString(
      'fav_ayahs_v1',
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
    return added;
  }
}
