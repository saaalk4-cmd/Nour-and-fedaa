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

## الهواتف التي تُجرَّب عليها كل نسخة

اختبارات `flutter test` تعمل على جهاز البناء بإضافات بديلة، فلا ترى ما يفعله الهاتف. فيشغّل البناء هواتف أندرويد (محاكي):

- **open:** ملف التحميل نفسه (`buraq-apk`) يُثبَّت على أندرويد ٧ و١٦ ويُفتح، ولا يجوز أن يتوقف.
- **phone:** رحلة أسرة جديدة (`integration_test/first_day_test.dart`) على أندرويد ٧ (شاشة صغيرة وبلا خدمات Google) و١٤ و١٦، وبالإضافات الحقيقية: التسجيل، وصوت الدرس، وفتح كل شاشة، والتلاوة من الإنترنت ثم بلا إنترنت، ومغادرة التطبيق، وشاشة لا تنطفئ أثناء السماع، وتسجيل «سمّعني»، وتذكير ولي الأمر في موعده، ثم إعادة تشغيل الهاتف. الحساب محلي، فلا يُنشأ شيء في Firebase. والنسخة نهائية مصغَّرة كنسخة التحميل، إلا على ١٦: نسخة قياس (profile)، لأن محرك الرسم الذي تستعمله الهواتف الحديثة (Vulkan) لا يُطلب على المحاكي إلا فيها.

لقطات الشاشة في أسفل صفحة التشغيل (`phone-…` و`open-…`) سبعة أيام. وفي سجل الخطوة سطر `BURAQ` لكل ما حدث، وآخره `BURAQ the walk: passed`.

لتجربة الهواتف وحدها بلا بناء النسخ: Run workflow ← علّم «phone_only». ولهواتف غير المعتادة اكتبها في «phones»، مثل `[{"api": 26, "size": "720x1280", "dpi": 320}]`.

ما لا يقدر عليه الاختبار من داخل التطبيق (الإذن، وقطع الإنترنت، وزر الرجوع، وانطفاء الشاشة، وتقديم الساعة) يطلبه من `tool/ci/phone_hands.py`، وتشغيل المحاكي في `tool/ci/phone.sh`.

## قبل أول رفع
- Firebase: أضف بصمة SHA-1 لمفتاح الرفع **ولمفتاح Play App Signing** (تجده في Play Console ← App integrity) إلى تطبيق Android في Firebase إن احتجنا الدخول بجوجل لاحقًا.
- قيّد مفتاح Firebase API على اسم الحزمة `com.buraq.buraq` وبصمتي SHA-1.
- «ركن الاستماع» يعمل بخدمة أمامية (foreground service) من نوع mediaPlayback، ويطلب Play إعلانها: Play Console ← App content ← Foreground service permissions ← Media playback، مع وصف قصير وفيديو قصير من الهاتف يبدأ فيه الاستماع ثم تُطفأ الشاشة ويكمل الصوت.
- الصوت مولّد بالخطة المجانية في ElevenLabs؛ التطبيق مجاني بلا إعلانات (استخدام غير تجاري) مع نسبة الصوت لـElevenLabs في قسم الوالدين. تلزم ترقية الخطة قبل أي ميزة مدفوعة.

السكربت `tool/ci/enable_release_signing.py` هو الذي يحوّل توقيع نسخة release من مفتاح التصحيح إلى مفتاح الرفع داخل ملف Gradle المولَّد، ويتوقف بخطأ صريح إن تغيّر شكل الملف، فلا تخرج نسخة موقّعة بمفتاح التصحيح بالخطأ.
