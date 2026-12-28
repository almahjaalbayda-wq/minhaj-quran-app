# تطبيق القرآن الكريم والتفاسير — منهاج الهدى

تطبيق أندرويد مستقل مبني بـ Flutter لـ **منهاج الهدى** (`com.minhajalhuda.minhaj_quran`).

## كيفية استخراج ملف APK و AAB تلقائياً عبر GitHub (بدون Android Studio)
1. أنشئ مستودعاً جديداً (Repository) في GitHub.
2. ارفع جميع ملفات هذا المجلد (بما فيها المجلد المخفي `.github/workflows/build_android.yml`).
3. افتح تبويب **Actions** في المستودع، وانتظر ~4 دقائق حتى تتحول العلامة إلى خضراء ✅.
4. اضغط على اسم التشغيل المكتمل، ثم من قسم **Artifacts** بالأسفل حمّل:
   - `minhaj-quran-apk` (لتجربة التطبيق مباشرة على هاتفك).
   - `minhaj-quran-aab` (للرفع على Google Play Console).
