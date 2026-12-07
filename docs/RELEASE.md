# بناء نسخة Google Play (AAB)

كل تشغيل لـ«Build APK and AAB» على GitHub Actions يُخرج ملفين:
- `buraq-apk`: للتجربة على الهاتف.
- ملف AAB لـGoogle Play، واسمه يقول حالته:
  - `buraq-aab-play`: موقّع بمفتاح الرفع، يُرفع إلى Play Console.
  - `buraq-aab-debug-signed`: لا توجد أسرار المفتاح بعد، فيُبنى بمفتاح التصحيح. **لا يُرفع إلى Play.**

رقم الإصدار (versionCode) هو رقم التشغيل على GitHub، فيزيد تلقائيًا مع كل بناء. اسم الإصدار من `pubspec.yaml` (حاليًا 0.1.0).

## مرة واحدة من غير كمبيوتر (الطريقة المستخدمة)

1. على GitHub من المتصفح: Settings ← Secrets and variables ← Actions ← New repository secret.
   الاسم `ANDROID_SIGNING_PASSWORD`، والقيمة كلمة سر قوية **٢٠ حرف أو أكتر** (احفظها في مدير كلمات المرور).
2. Actions ← «Build APK and AAB» ← Run workflow ← علّم «make_signing_key» ← Run.
   البناء ده بيعمل المفتاح ويحفظه **مشفّرًا** في `android-signing/upload.jks.enc`، ويكتب بصمة SHA-1 في ملخص التشغيل.
3. كل بناء بعد كده بيفك التشفير بكلمة السر ويوقّع النسخ بالمفتاح ده.

المستودع عام، فالملف المشفّر ظاهر للكل؛ حمايته كلمة السر الطويلة (AES-256 مع PBKDF2). لو ضاعت كلمة السر بعد النشر على Play، اطلب استبدال مفتاح الرفع من Play Console.

## مرة واحدة: مفتاح الرفع (upload key) على كمبيوتر (بديل)

يُنشأ على جهازك أنت، ولا يُرسل في أي محادثة.

```bash
keytool -genkeypair -v -keystore buraq-upload.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias upload
```

احفظ الملف وكلمتي المرور في مكان آمن (مدير كلمات مرور مثلًا). مع **Play App Signing** (الافتراضي في الحسابات الجديدة) تحفظ Google مفتاح التوقيع النهائي، ولو ضاع مفتاح الرفع يمكن طلب استبداله من Play Console.

## مرة واحدة: الأسرار على GitHub

في المستودع: Settings ← Secrets and variables ← Actions ← New repository secret:

| الاسم | القيمة |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | ناتج `base64 -w0 buraq-upload.jks` (على ماك: `base64 -i buraq-upload.jks`) |
| `ANDROID_KEYSTORE_PASSWORD` | كلمة مرور الملف |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | كلمة مرور المفتاح |

الأسرار لا تظهر في سجلات البناء، والملف يُحذف من جهاز البناء في آخر خطوة.

## كل إصدار

1. Actions ← «Build APK and AAB» ← Run workflow (على الفرع المطلوب).
2. بعد النجاح: حمّل `buraq-aab-play` من أسفل صفحة التشغيل.
3. Play Console ← الاختبار المغلق ← إصدار جديد ← ارفع `app-release.aab`.

## قبل أول رفع
- Firebase: أضف بصمة SHA-1 لمفتاح الرفع **ولمفتاح Play App Signing** (تجده في Play Console ← App integrity) إلى تطبيق Android في Firebase إن احتجنا الدخول بجوجل لاحقًا.
- قيّد مفتاح Firebase API على اسم الحزمة `com.buraq.buraq` وبصمتي SHA-1.
- الصوت مولّد بالخطة المجانية في ElevenLabs؛ التطبيق مجاني بلا إعلانات (استخدام غير تجاري) مع نسبة الصوت لـElevenLabs في قسم الوالدين. تلزم ترقية الخطة قبل أي ميزة مدفوعة.

السكربت `tool/ci/enable_release_signing.py` هو الذي يحوّل توقيع نسخة release من مفتاح التصحيح إلى مفتاح الرفع داخل ملف Gradle المولَّد، ويتوقف بخطأ صريح إن تغيّر شكل الملف، فلا تخرج نسخة موقّعة بمفتاح التصحيح بالخطأ.
