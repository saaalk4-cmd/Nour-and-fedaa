# إعداد Firebase

## الحالة (١٠ ديسمبر ٢٠٢٦)
- ✅ المشروع: `buraq-b5791`، تطبيق Android بالحزمة `com.buraq.buraq`.
- ✅ التطبيق يتهيأ بإعدادات `lib/firebase_options.dart` (بلا ملف `google-services.json` في المستودع، فهو في `.gitignore`).
- ✅ حساب ولي الأمر بالبريد وكلمة المرور عبر Firebase Auth، وFirestore منشأ وقواعده منشورة.
- ⏳ **باقي على صاحب المشروع:**
  1. Google Cloud Console > APIs & Services > Credentials: قيّد مفتاح Android على الحزمة `com.buraq.buraq` وبصمة SHA-1.
  2. بصمة SHA-1 لمفتاح الرفع في Firebase (الخطوة ٣ تحت) ليعمل الدخول بجوجل.
- **Storage غير مستخدم:** الصوت داخل التطبيق. `storage.rules` يبقى جاهزًا لو احتجناه لاحقًا (قد يتطلب خطة مدفوعة).
- ✅ الدخول بحساب جوجل في الكود (زر «الدخول بحساب جوجل» في شاشة الحساب). الزر مخفي لحد ما تتعمل الخطوات دي:
  1. ✅ (٧ ديسمبر ٢٠٢٦) Firebase Console ← Authentication ← Sign-in method ← فعّل **Google**، وانسخ **Web client ID** من «Web SDK configuration» وحطّه في `kGoogleWebClientId` في `lib/firebase_options.dart`.
  2. مفتاح توقيع ثابت: اعمل مفتاح الرفع وضيف الأسرار الأربعة في GitHub (docs/RELEASE.md). من غيره كل بناء بيتوقّع بمفتاح جديد والدخول بجوجل بيفشل.
  3. بعد أول بناء موقّع، انسخ بصمة **SHA-1** من ملخص البناء على GitHub (خطوة «Signing fingerprints») وضيفها في Firebase ← Project settings ← تطبيق Android ← Add fingerprint.
  4. بعد النشر على Google Play: ضيف كمان SHA-1 بتاع **App signing key** من Play Console ← App integrity.
- ✅ Firestore منشأ وقواعده منشورة، والمزامنة مفعّلة في الكود.
  - البنية: `parents/{uid}` (الحد اليومي والأقسام الموقوفة) و`parents/{uid}/children/{cloudId}` (ملف الطفل وتقدّمه ومستواه وشاراته ومراجعاته).
  - رمز PIN ووقت الاستخدام اليومي يبقيان على الجهاز فقط.
- ⏳ App Check: عند النشر على Google Play (يعتمد على Play Integrity، فلا يعمل مع ملفات APK المنزّلة يدويًا).
- **Remote Config غير مستخدم:** يضيف معرّف تثبيت (Firebase Installations) يُرسل لجوجل، والتطبيق يَعِد بلا معرّفات. بديله الإيقاف المؤقت بالوثيقة أدناه.

## إيقاف درس أو قصة أو قسم أو مناسبة مؤقتًا (بلا تحديث للتطبيق)
لو بلّغ ولي أمر عن خطأ (البلاغات تصل إلى `parents/{uid}/reports` وفيها `lessonId`):
1. Firebase Console ← Firestore Database ← **Start collection** باسم `content` (لو مش موجودة) ← وثيقة اسمها `flags`.
2. أضف حقلًا من نوع **array** فيه المعرّفات (نصوص):
   - `lessons_off`: معرّفات الدروس، مثل `n_akhlaq_sport`.
   - `stories_off`: معرّفات القصص، مثل `s_yunus`.
   - `sections_off`: من `quran`، `prayer`، `aqeedah`، `arabic`، `adhkar`، `akhlaq`.
   - `occasions_off`: معرّفات «مناسباتي»: `eid_fitr`، `dhul_hijjah_10`، `arafah`، `eid_adha`، `ashura`.
3. يسري عند كل طفل في أول فتح للتطبيق بعدها وهو متصل، ويبقى ساريًا بلا إنترنت. الدرس الموقوف يختفي من القوائم والحصص والمراجعة، ولو فُتح تظهر «نراجع هذا الدرس الآن». والحصة لا تقف عنده.
4. بعد التصحيح في تحديث جديد: احذف المعرّف من القائمة (أو الوثيقة كلها) فيرجع.

القراءة متاحة لأي حساب مسجّل والكتابة من اللوحة فقط (قاعدة `match /content/{document=**}` في `firestore.rules`). لو القواعد المنشورة أقدم من الموجودة في المستودع، الصقها من جديد.

---

# إعداد Firebase لتطبيق براق

هذه خطوات تحتاج حسابك على Google (لا يمكن تنفيذها آليًا). بعد إتمامها أكمل ربط الكود.

## 1) قرارات تسبق الإنشاء
- **معرّف الحزمة (applicationId):** المقترح `com.buraq.buraq` (من `--org com.buraq --project-name buraq`). **لا يتغيّر بعد النشر على Google Play**؛ إن أردت غيره (مثل `app.buraq.learn`) فقرّره قبل البدء.
- **منطقة قاعدة البيانات:** اختر الأقرب لجمهورك (مثلًا `europe-west` أو `me-central`).

## 2) إنشاء المشروع
1. console.firebase.google.com ← Add project ← الاسم «Buraq».
2. عطّل Google Analytics الآن (لتفادي جمع بيانات عن الأطفال). فعّله لاحقًا بقرار واعٍ ومتوافق مع سياسة Families.
3. Add app ← Android ← أدخل معرّف الحزمة، ثم نزّل `google-services.json`.

## 3) الخدمات المطلوبة
- **Authentication:** فعّل Google وEmail/Password (لحسابات أولياء الأمور فقط).
- **Firestore:** أنشئها في وضع الإنتاج (Production mode) مع القواعد أدناه.
- **Storage:** غير مطلوب حاليًا (الصوت داخل التطبيق).
- **Remote Config:** غير مستخدم (انظر «إيقاف درس أو قصة أو قسم مؤقتًا» أعلاه).
- **App Check:** فعّله (Play Integrity) قبل الإطلاق.

## 4) قواعد Firestore المقترحة (نقطة بداية)
```
rules_version = '2';
service cloud.firestore {
  match /databases/{db}/documents {
    // حساب ولي الأمر وبياناته فقط
    match /parents/{uid}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }
    // المحتوى التعليمي: قراءة لأي مسجّل، لا كتابة من التطبيق
    match /content/{document=**} {
      allow read: if request.auth != null;
      allow write: if false;
    }
  }
}
```

## 5) ما أحتاجه منك للمتابعة
1. ملف `google-services.json` (ضعه في `android/app/` ولا ترفعه علنًا إن كان المستودع عامًا؛ ليس سرًّا لكنه يحدد مشروعك).
2. قرارك في معرّف الحزمة.
3. بصمة SHA-1 لمفتاح التوقيع (لتسجيل الدخول بجوجل): `keytool -list -v -keystore <keystore>`.

## 6) خصوصية الأطفال
- بيانات الطفل: لقب وشهر/سنة ميلاد وتقدّم فقط، تحت حساب ولي الأمر.
- لا معرّفات إعلانية، لا موقع دقيق، لا إعلانات.
- سياسة خصوصية بالعربية قبل أي اختبار عام.

## بلاغات الأخطاء من أولياء الأمور

زر 🚩 بجانب كل درس في «تقرير الأسبوع» يرسل بلاغًا إلى `parents/{uid}/reports` (الدرس، نوع الخطأ، ملاحظة ولي الأمر، الوقت). القواعد الحالية تكفي: ولي الأمر يكتب في مساره فقط.

**للمراجع:** من Firebase Console ← Firestore ← استعلام مجموعة (Collection group) باسم `reports`، مرتّبة بـ`createdAt`. البلاغ يبقى على الهاتف إن لم يتوفر الإنترنت ويُرسل عند الفتح التالي، ويُحذف مع حذف الحساب.
