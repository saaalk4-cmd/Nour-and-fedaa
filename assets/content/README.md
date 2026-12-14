# محتوى التطبيق

ملفات JSON للدروس تُضاف هنا في المراحل القادمة (قرآن، أذكار، سيرة...).
كل عنصر ديني يجب أن يحمل `source_type` والمصدر. راجع docs/ARCHITECTURE.md.

## الدروس (`lessons/*.json`)

```json
{
  "id": "معرّف فريد",
  "title": "عنوان الدرس",
  "subtitle": "اختياري (مثل اسم السورة)",
  "band": "buraem | atfal | nashia | murahiqun",
  "source_type": "quran | sahih_sunnah | seerah | scholars | educational",
  "source_note": "المصدر أو ملاحظة عنه",
  "content_verified": false,
  "steps": [{"type": "listen"}, {"type": "repeat", "times": 3}, {"type": "reward", "stars": 3}]
}
```

- `content_verified` يبقى `false` حتى يراجع المراجع الشرعي المحتوى.
- نص القرآن لا يُكتب يدويًا: يُستورد من مصدر مرخّص مع فحص عدد الآيات.

## مناسباتي (`occasions/occasions.json`)

قائمة مناسبات بتقويم أم القرى، تظهر كل واحدة في أيامها فقط:

```json
{
  "id": "eid_fitr",
  "title": "عيد الفطر",
  "emoji": "🎉",
  "kind": "eid | days | day",
  "hijri": {"month": 10, "from": 1, "to": 3},
  "bands": ["atfal", "nashia", "murahiqun"],
  "intro": "تعريف قصير بلا نص قرآني",
  "hadith": ["bukhari_953"],
  "deeds": [{"emoji": "🌴", "text": "عمل يعلّم عليه الطفل"}],
  "story": "معرّف قصة معتمدة (اختياري)",
  "source_type": "sahih_sunnah",
  "source_note": "المصدر",
  "content_verified": false
}
```

- `kind`: `eid` أيام عيد («أول أيام العيد»…)، و`days` أيام متتالية («اليوم 3 من ذي الحجة»)، و`day` يوم واحد (وما قبله في المدى «غدًا إن شاء الله»).
- الأحاديث بمعرّفات ملفات `hadith/`، ولا تتداخل مواعيد المناسبات.
