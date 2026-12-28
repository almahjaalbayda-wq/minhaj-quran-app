import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import '../data/surahs_meta.dart';
import '../services/quran_service.dart';

class SurahScreen extends StatefulWidget {
  final SurahMeta surah;
  final int? initialAyah;
  final double fontSize;
  final String defaultTafsir;
  final String defaultReciter;
  final VoidCallback onFavoritesChanged;

  const SurahScreen({
    super.key,
    required this.surah,
    this.initialAyah,
    required this.fontSize,
    required this.defaultTafsir,
    required this.defaultReciter,
    required this.onFavoritesChanged,
  });

  @override
  State<SurahScreen> createState() => _SurahScreenState();
}

class _SurahScreenState extends State<SurahScreen> {
  final AudioPlayer _player = AudioPlayer();
  List<AyahItem>? _ayahs;
  String? _error;
  bool _loading = true;
  late double _fontSize;
  late String _tafsirId;
  late String _reciterId;
  Set<String> _favKeys = {};
  bool _isPlaying = false;
  bool _audioLoading = false;
  String _nowPlayingLabel = '';

  @override
  void initState() {
    super.initState();
    _fontSize = widget.fontSize;
    _tafsirId = widget.defaultTafsir;
    _reciterId = widget.defaultReciter;
    _loadData();
    _player.playerStateStream.listen((st) {
      if (!mounted) return;
      setState(() {
        _isPlaying = st.playing;
        _audioLoading = st.processingState == ProcessingState.loading ||
            st.processingState == ProcessingState.buffering;
      });
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ayahs = await QuranService.loadSurah(widget.surah.number);
      final favs = await QuranService.getFavorites();
      if (!mounted) return;
      setState(() {
        _ayahs = ayahs;
        _favKeys = favs.map((e) => e.key).toSet();
        _loading = false;
      });
      await QuranService.setLastRead(widget.surah.number, widget.initialAyah ?? 1);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذّر تحميل السورة. تأكد من اتصالك بالإنترنت ثم أعد المحاولة.';
        _loading = false;
      });
    }
  }

  Future<void> _playSurah() async {
    try {
      if (_isPlaying && _nowPlayingLabel == 'سورة ${widget.surah.nameAr}') {
        await _player.pause();
        return;
      }
      setState(() => _nowPlayingLabel = 'سورة ${widget.surah.nameAr}');
      final url = QuranService.surahAudioUrl(_reciterId, widget.surah.number);
      await _player.setUrl(url);
      await _player.play();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر تشغيل التلاوة حالياً. تحقق من الإنترنت.')),
      );
    }
  }

  Future<void> _playAyah(AyahItem ayah) async {
    try {
      setState(() => _nowPlayingLabel = '${widget.surah.nameAr} - آية ${ayah.numberInSurah}');
      final url = QuranService.ayahAudioUrl(_reciterId, ayah.globalNumber);
      await _player.setUrl(url);
      await _player.play();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر تشغيل الآية حالياً.')),
      );
    }
  }

  String _toArabicDigits(int n) {
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return n.toString().split('').map((c) => ar[int.parse(c)]).join();
  }

  void _openTafsirSheet(AyahItem ayah) {
    String selectedTf = _tafsirId;
    final favKey = '${widget.surah.number}:${ayah.numberInSurah}';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final tfText = ayah.tafsirs[selectedTf] ?? 'التفسير غير متوفر لهذه الآية.';
            final isFav = _favKeys.contains(favKey);

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.68,
              minChildSize: 0.4,
              maxChildSize: 0.92,
              builder: (_, scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.grey.withAlpha(110),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'سورة ${widget.surah.nameAr} — آية ${_toArabicDigits(ayah.numberInSurah)}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ),
                          IconButton(
                            tooltip: 'استماع للآية',
                            icon: const Icon(Icons.volume_up_rounded),
                            onPressed: () => _playAyah(ayah),
                          ),
                          IconButton(
                            tooltip: 'المفضلة',
                            icon: Icon(
                              isFav ? Icons.favorite : Icons.favorite_border,
                              color: isFav ? Colors.redAccent : null,
                            ),
                            onPressed: () async {
                              final added = await QuranService.toggleFavorite(
                                FavAyah(
                                  surahNumber: widget.surah.number,
                                  surahNameAr: widget.surah.nameAr,
                                  ayahNumber: ayah.numberInSurah,
                                  text: ayah.text,
                                  tafsir: tfText,
                                ),
                              );
                              setState(() {
                                if (added) {
                                  _favKeys.add(favKey);
                                } else {
                                  _favKeys.remove(favKey);
                                }
                              });
                              setModalState(() {});
                              widget.onFavoritesChanged();
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: kTafsirs.map((tf) {
                            final active = tf.id == selectedTf;
                            return Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: ChoiceChip(
                                label: Text(tf.label),
                                selected: active,
                                onSelected: (_) => setModalState(() => selectedTf = tf.id),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView(
                          controller: scrollCtrl,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primary.withAlpha(20),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                ayah.text,
                                textAlign: TextAlign.justify,
                                textDirection: TextDirection.rtl,
                                style: GoogleFonts.amiri(
                                  fontSize: 22,
                                  height: 1.9,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              tfText,
                              textAlign: TextAlign.justify,
                              textDirection: selectedTf.startsWith('ar')
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                              style: const TextStyle(fontSize: 16, height: 1.8),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.copy, size: 18),
                              label: const Text('نسخ'),
                              onPressed: () {
                                final full =
                                    '﴿${ayah.text}﴾\n[${widget.surah.nameAr}: ${ayah.numberInSurah}]\n\nالتفسير:\n$tfText\n— تطبيق منهاج الهدى';
                                Clipboard.setData(ClipboardData(text: full));
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('تم نسخ الآية والتفسير')),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              icon: const Icon(Icons.share, size: 18),
                              label: const Text('مشاركة'),
                              onPressed: () {
                                final full =
                                    '﴿${ayah.text}﴾\n[${widget.surah.nameAr}: ${ayah.numberInSurah}]\n\nالتفسير:\n$tfText\n— منهاج الهدى (minhajalhuda.com)';
                                Share.share(full);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            tooltip: 'حفظ كآخر موضع قراءة',
                            icon: const Icon(Icons.bookmark_add_outlined),
                            onPressed: () async {
                              await QuranService.setLastRead(
                                widget.surah.number,
                                ayah.numberInSurah,
                              );
                              if (!mounted) return;
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'تم حفظ علامة القراءة عند آية ${ayah.numberInSurah}',
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _pickReciter() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          const ListTile(
            title: Text('اختر القارئ', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ...kReciters.map(
            (r) => ListTile(
              leading: Icon(
                r.id == _reciterId ? Icons.radio_button_checked : Icons.radio_button_off,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(r.nameAr),
              subtitle: Text(r.nameEn),
              onTap: () {
                setState(() => _reciterId = r.id);
                Navigator.pop(ctx);
                if (_isPlaying) {
                  _playSurah();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final currentReciter = kReciters.firstWhere(
      (r) => r.id == _reciterId,
      orElse: () => kReciters.first,
    );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('سورة ${widget.surah.nameAr}', style: const TextStyle(fontSize: 18)),
            Text(
              '${widget.surah.isMakki ? "مكية" : "مدنية"} · ${widget.surah.verses} آية',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تصغير الخط',
            icon: const Icon(Icons.text_decrease),
            onPressed: () => setState(() => _fontSize = (_fontSize - 2).clamp(18, 40)),
          ),
          IconButton(
            tooltip: 'تكبير الخط',
            icon: const Icon(Icons.text_increase),
            onPressed: () => setState(() => _fontSize = (_fontSize + 2).clamp(18, 40)),
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط المشغّل الصوتي
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: primary.withAlpha(22),
              border: Border(bottom: BorderSide(color: primary.withAlpha(50))),
            ),
            child: Row(
              children: [
                FilledButton.tonalIcon(
                  onPressed: _audioLoading ? null : _playSurah,
                  icon: _audioLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                  label: Text(_isPlaying ? 'إيقاف' : 'استماع'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: _pickReciter,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        children: [
                          const Icon(Icons.mic_none, size: 18),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              currentReciter.nameAr,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.wifi_off, size: 48, color: Colors.grey),
                              const SizedBox(height: 12),
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 14),
                              FilledButton.icon(
                                onPressed: _loadData,
                                icon: const Icon(Icons.refresh),
                                label: const Text('إعادة المحاولة'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                        itemCount: (_ayahs?.length ?? 0) + (widget.surah.number != 1 && widget.surah.number != 9 ? 1 : 0),
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final hasBasmala = widget.surah.number != 1 && widget.surah.number != 9;
                          if (hasBasmala && i == 0) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Text(
                                'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.amiri(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: primary,
                                ),
                              ),
                            );
                          }
                          final ayah = _ayahs![hasBasmala ? i - 1 : i];
                          final isFav = _favKeys.contains('${widget.surah.number}:${ayah.numberInSurah}');
                          final shortTf = ayah.tafsirs[_tafsirId] ?? '';

                          return InkWell(
                            onTap: () => _openTafsirSheet(ayah),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    '${ayah.text}  ﴿${_toArabicDigits(ayah.numberInSurah)}﴾',
                                    textAlign: TextAlign.justify,
                                    textDirection: TextDirection.rtl,
                                    style: GoogleFonts.amiri(
                                      fontSize: _fontSize,
                                      height: 2.0,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (shortTf.isNotEmpty)
                                    Text(
                                      shortTf,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        height: 1.55,
                                        color: Theme.of(context).textTheme.bodySmall?.color,
                                      ),
                                    ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () => _openTafsirSheet(ayah),
                                        icon: const Icon(Icons.menu_book_outlined, size: 16),
                                        label: const Text('التفسير', style: TextStyle(fontSize: 12.5)),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.play_circle_outline, size: 20),
                                        onPressed: () => _playAyah(ayah),
                                      ),
                                      if (isFav)
                                        const Icon(Icons.favorite, size: 17, color: Colors.redAccent),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
