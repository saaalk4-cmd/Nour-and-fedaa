# براق

تطبيق عربي (RTL) مجاني لتعليم المسلمين من سنتين إلى 14 سنة: قرآن وصلاة وعقيدة وعربية وأخلاق، بمسار متدرّج لكل فئة عمرية. الدروس وأصواتها داخل التطبيق وتعمل بلا إنترنت، وحساب ولي الأمر والمزامنة عبر Firebase.

- الإطار: Flutter + Riverpod + go_router
- الخطة: [docs/PLAN.md](docs/PLAN.md)
- الهندسة: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- منهج البراعم (2–4): [docs/curriculum/buraem-2-4.md](docs/curriculum/buraem-2-4.md)
- الهوية والتصميم: [docs/brand/](docs/brand/)
- إعداد Firebase: [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md)
- الحالة وما بقي: [docs/ROADMAP.md](docs/ROADMAP.md)
- الخصوصية: [docs/privacy-policy-ar.md](docs/privacy-policy-ar.md) و[docs/play-data-safety.md](docs/play-data-safety.md)

## الحالة

المراحل ٠–٢ منفّذة: التسجيل والحساب (Firebase)، والرئيسيات الأربع، ومنهج سنة لكل فئة بمستويين، والمراجعة المتباعدة، ولوحة ولي الأمر، و«عالم براق». كل المحتوى المنشور معتمد من المراجع الشرعي. التفاصيل وما بقي في [docs/ROADMAP.md](docs/ROADMAP.md).

## التشغيل محليًا

```bash
flutter create --org com.buraq --project-name buraq --platforms android .   # مرة واحدة لتوليد مجلد android
flutter pub get
dart run flutter_launcher_icons
flutter run
```

## بناء APK

تلقائيًا: كل رفع إلى GitHub يشغّل `.github/workflows/build.yml`، ثم **Actions** ← آخر تشغيل ← **Artifacts** ← `buraq-apk-arm64` (أو `buraq-apk` لأي هاتف).

يدويًا: `flutter build apk --release` (و`flutter build appbundle` لملف AAB على Google Play).

## قواعد المحتوى الديني

لا يُضاف أي حديث أو آية أو قول عالم دون مصدر موثوق محفوظ مع المحتوى. نص القرآن يُستورد من مصدر مرخّص ولا يُكتب يدويًا. لا صور تجسّد الأنبياء أو الصحابة.
