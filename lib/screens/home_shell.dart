import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/surahs_meta.dart';
import '../services/quran_service.dart';
import 'surah_screen.dart';

class HomeShell extends StatefulWidget {
  final bool isDark;
  final double fontSize;
  final String defaultTafsir;
  final String defaultReciter;
  final ValueChanged<bool> onThemeChanged;
  final ValueChanged<double> onFontSizeChanged;
  final ValueChanged<String> onTafsirChanged;
  final ValueChanged<String> onReciterChanged;

  const HomeShell({
    super.key,
    required this.isDark,
    required this.fontSize,
    required this.defaultTafsir,
    required this.defaultReciter,
    required this.onThemeChanged,
    required this.onFontSizeChanged,
    required this.onTafsirChanged,
    required this.onReciterChanged,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  String _surahFilter = '';
  String _revelationFilter = 'all'; // all | makki | madani
  Map<String, int>? _lastRead;
  Set<int> _cachedSurahs = {};
  List<FavAyah> _favs = [];

  final TextEditingController _searchCtrl = TextEditingController();
  List<SearchHit> _searchHits = [];
  bool _searching = false;
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    _refreshMeta();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshMeta() async {
    final lr = await QuranService.getLastRead();
    final cs = await QuranService.cachedSurahNumbers();
    final fv = await QuranService.getFavorites();
    if (!mounted) return;
    setState(() {
      _lastRead = lr;
      _cachedSurahs = cs;
      _favs = fv;
    });
  }

  void _openSurah(SurahMeta s, {int? ayah}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SurahScreen(
          surah: s,
          initialAyah: ayah,
          fontSize: widget.fontSize,
          defaultTafsir: widget.defaultTafsir,
          defaultReciter: widget.defaultReciter,
          onFavoritesChanged: _refreshMeta,
        ),
      ),
    );
    _refreshMeta();
  }

  Future<void> _runSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 2) return;
    setState(() {
      _searching = true;
      _hasSearched = true;
    });
    try {
      final hits = await QuranService.searchQuran(q);
      if (!mounted) return;
      setState(() {
        _searchHits = hits;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searchHits = [];
        _searching = false;
      });
    }
  }

  Widget _buildSurahsTab() {
    final primary = Theme.of(context).colorScheme.primary;
    final list = kSurahs.where((s) {
      if (_revelationFilter == 'makki' && !s.isMakki) return false;
      if (_revelationFilter == 'madani' && s.isMakki) return false;
      if (_surahFilter.isNotEmpty) {
        final q = _surahFilter.toLowerCase();
        return s.nameAr.contains(q) ||
            s.nameEn.toLowerCase().contains(q) ||
            s.number.toString() == q;
      }
      return true;
    }).toList();

    SurahMeta? lastSurah;
    if (_lastRead != null) {
      final idx = (_lastRead!['surah'] ?? 1) - 1;
      if (idx >= 0 && idx < kSurahs.length) lastSurah = kSurahs[idx];
    }

    return Column(
      children: [
        if (lastSurah != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: InkWell(
              onTap: () => _openSurah(lastSurah!, ayah: _lastRead?['ayah']),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F4D3A), Color(0xFF176B50)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.bookmark_rounded, color: Color(0xFFC9A24A), size: 30),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'متابعة القراءة',
                            style: TextStyle(color: Color(0xFFEBD39A), fontSize: 12),
                          ),
                          Text(
                            'سورة ${lastSurah.nameAr} — آية ${_lastRead?['ayah'] ?? 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 16),
                  ],
                ),
              ),
            ),
          ),

        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'ابحث باسم السورة أو رقمها...',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: (v) => setState(() => _surahFilter = v.trim()),
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('الكل (114)'),
                selected: _revelationFilter == 'all',
                onSelected: (_) => setState(() => _revelationFilter = 'all'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('مكية'),
                selected: _revelationFilter == 'makki',
                onSelected: (_) => setState(() => _revelationFilter = 'makki'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('مدنية'),
                selected: _revelationFilter == 'madani',
                onSelected: (_) => setState(() => _revelationFilter = 'madani'),
              ),
            ],
          ),
        ),

        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final s = list[i];
              final isOffline = _cachedSurahs.contains(s.number);
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                leading: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: primary.withAlpha(24),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFC9A24A).withAlpha(140)),
                  ),
                  child: Text(
                    '${s.number}',
                    style: TextStyle(fontWeight: FontWeight.bold, color: primary),
                  ),
                ),
                title: Text(
                  'سورة ${s.nameAr}',
                  style: GoogleFonts.amiri(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                subtitle: Text('${s.nameEn} · ${s.isMakki ? "مكية" : "مدنية"} · ${s.verses} آية'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isOffline)
                      const Tooltip(
                        message: 'محفوظة للقراءة بدون إنترنت',
                        child: Icon(Icons.offline_pin, color: Color(0xFF0F6B4E), size: 18),
                      ),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => _openSurah(s),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearchTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _runSearch(),
                  decoration: InputDecoration(
                    hintText: 'ابحث عن كلمة في آيات القرآن الكريم...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _searching ? null : _runSearch,
                child: const Text('بحث'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _searching
              ? const Center(child: CircularProgressIndicator())
              : !_hasSearched
                  ? const Center(
                      child: Text(
                        'اكتب كلمة للبحث الفوري في آيات القرآن الكريم',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : _searchHits.isEmpty
                      ? const Center(child: Text('لم يتم العثور على نتائج مطابقة.'))
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                          itemCount: _searchHits.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final h = _searchHits[i];
                            return ListTile(
                              title: Text(
                                h.text,
                                style: GoogleFonts.amiri(fontSize: 19, height: 1.8),
                              ),
                              subtitle: Text('${h.surahNameAr} — آية ${h.ayahNumber}'),
                              onTap: () {
                                final idx = h.surahNumber - 1;
                                if (idx >= 0 && idx < kSurahs.length) {
                                  _openSurah(kSurahs[idx], ayah: h.ayahNumber);
                                }
                              },
                            );
                          },
                        ),
        ),
      ],
    );
  }

  Widget _buildFavoritesTab() {
    if (_favs.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'لا توجد آيات محفوظة في المفضلة بعد.\nاضغط على أي آية أثناء القراءة لإضافتها هنا.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, height: 1.7),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _favs.length,
      itemBuilder: (_, i) {
        final f = _favs[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '﴿${f.text}﴾',
                  style: GoogleFonts.amiri(fontSize: 20, height: 1.9),
                ),
                const SizedBox(height: 6),
                Text(
                  'سورة ${f.surahNameAr} — آية ${f.ayahNumber}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                if (f.tafsir.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(f.tafsir, maxLines: 3, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.share, size: 17),
                      label: const Text('مشاركة'),
                      onPressed: () => Share.share(
                        '﴿${f.text}﴾\n[${f.surahNameAr}: ${f.ayahNumber}]\n\n${f.tafsir}\n— منهاج الهدى',
                      ),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline, size: 17, color: Colors.redAccent),
                      label: const Text('إزالة', style: TextStyle(color: Colors.redAccent)),
                      onPressed: () async {
                        await QuranService.toggleFavorite(f);
                        _refreshMeta();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SwitchListTile(
          title: const Text('الوضع الليلي'),
          subtitle: const Text('مريح للعين أثناء القراءة ليلاً'),
          value: widget.isDark,
          onChanged: widget.onThemeChanged,
        ),
        const Divider(),
        ListTile(
          title: const Text('حجم خط الآيات'),
          subtitle: Slider(
            min: 18,
            max: 38,
            divisions: 10,
            value: widget.fontSize,
            label: widget.fontSize.round().toString(),
            onChanged: widget.onFontSizeChanged,
          ),
        ),
        const Divider(),
        ListTile(
          title: const Text('التفسير الافتراضي'),
          trailing: DropdownButton<String>(
            value: widget.defaultTafsir,
            underline: const SizedBox.shrink(),
            items: kTafsirs
                .map((t) => DropdownMenuItem(value: t.id, child: Text(t.label)))
                .toList(),
            onChanged: (v) {
              if (v != null) widget.onTafsirChanged(v);
            },
          ),
        ),
        ListTile(
          title: const Text('القارئ الافتراضي'),
          trailing: DropdownButton<String>(
            value: widget.defaultReciter,
            underline: const SizedBox.shrink(),
            items: kReciters
                .map((r) => DropdownMenuItem(value: r.id, child: Text(r.nameAr)))
                .toList(),
            onChanged: (v) {
              if (v != null) widget.onReciterChanged(v);
            },
          ),
        ),
        const Divider(),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'تطبيق القرآن الكريم والتفاسير — منهاج الهدى',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 6),
                const Text(
                  'تطبيق مستقل ومجاني لقراءة القرآن الكريم بالرسم العثماني مع التفاسير الموثقة والتلاوة الصوتية، تابع لمنصة منهاج الهدى.',
                  style: TextStyle(height: 1.6),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.public, size: 18),
                      label: const Text('زيارة موقع منهاج الهدى'),
                      onPressed: () => launchUrl(
                        Uri.parse('https://minhajalhuda.com'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                      label: const Text('سياسة الخصوصية'),
                      onPressed: () => launchUrl(
                        Uri.parse('https://minhajalhuda.com/privacy'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'القرآن الكريم — منهاج الهدى',
      'البحث في القرآن',
      'الآيات المفضلة',
      'الإعدادات',
    ];
    final pages = [
      _buildSurahsTab(),
      _buildSearchTab(),
      _buildFavoritesTab(),
      _buildSettingsTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [
          IconButton(
            tooltip: widget.isDark ? 'الوضع النهاري' : 'الوضع الليلي',
            icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: () => widget.onThemeChanged(!widget.isDark),
          ),
        ],
      ),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'السور',
          ),
          NavigationDestination(
            icon: Icon(Icons.search),
            label: 'البحث',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(Icons.favorite),
            label: 'المفضلة',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'الإعدادات',
          ),
        ],
      ),
    );
  }
}
