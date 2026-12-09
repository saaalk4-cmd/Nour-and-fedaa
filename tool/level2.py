"""أدوات مشتركة لمولّدات المستويات الثانية (أطفال 2، ناشئة 2، مراهقون 2).

كل مستوى: 7 وحدات × 10 حصص × درسان.
- الدرس الأول قرآن بالمرجع فقط: سورة الوحدة الجديدة، ومعها في الحصص الزوجية سورة من اللي فات بالدور.
  الوحدة السابعة مراجعة السور الجديدة كلها.
- الدرس الثاني: عربي في الحصص 1 و3 و5 و7، و«خانة الإيمان» في 2 و4 و6 و8، ومراجعة في 9 و10.
- خانة الإيمان (<p>_sNNN_f): الدرس الديني الجديد لو المراجع الشرعي وافق عليه (في APPROVED)،
  وإلا مراجعة لأسئلة من دروس متوافق عليها قبل كده. المسودات نفسها في content/drafts/<key>/
  برّه التطبيق خالص. لما المسودة تتوافق، الخانة تاخد محتواها بنفس المعرّف، فالطفل اللي خلّص
  الحصة ما بيرجعش لها.
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audio_tts import attach  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LESSONS = os.path.join(ROOT, 'assets/content/lessons')
COURSE = 'course'
DRAFT_TAG = ' مسودة بانتظار المراجع الشرعي.'
SHEET8 = 'روجع شرعيًا ووُوفق عليه (ورقة المراجعة 8، 9 ديسمبر 2026، بتأكيد صاحب المشروع).'
QNOTE = ('تلاوة بالمرجع فقط: النص من مشروع تنزيل عبر AlQuran Cloud، والتلاوة للشيخ محمد أيوب (مجمع الملك فهد) '
         'أونلاين، بترخيص مؤكَّد بقرار صاحب المشروع (27 نوفمبر 2026). لعبة الترتيب تأخذ الآيات من المصحف نفسه. بلا نص مؤلَّف.')


def ch(q, opts, ans, prompt=None):
    assert len(set(opts)) == len(opts), opts
    assert 0 <= ans < len(opts), (q, ans)
    s = {'type': 'choose', 'question': q, 'options': opts, 'answer': ans}
    if prompt: s['prompt'] = prompt
    return s


def place(correct, others, k):
    opts = list(others[:2])
    pos = k % (len(opts) + 1)
    opts.insert(pos, correct)
    return opts, pos


def qs(items, k0):
    """items: (سؤال، صح، [غلط، غلط], prompt?)"""
    out = []
    for j, it in enumerate(items):
        opts, pos = place(it[1], it[2], k0 + j)
        out.append(ch(it[0], opts, pos, it[3] if len(it) > 3 else None))
    return out


def hadith(h):
    return {'type': 'hadith', 'hadith': h}


def read(text):
    return {'type': 'read', 'prompt': text}


def order(question, items):
    return {'type': 'order', 'question': question, 'items': items}


class Level:
    def __init__(self, key, band, prefix, tool):
        self.key, self.band, self.prefix, self.tool = key, band, prefix, tool
        self.drafts_dir = os.path.join(ROOT, 'content/drafts', key)
        self.ar_note = f'محتوى تعليمي لغوي. بلا محتوى ديني. يولّده tool/{tool}.'

    def lesson(self, id_, title, icon, source, note, steps, verified=True):
        return {'id': id_, 'title': title, 'icon': icon, 'section': COURSE, 'band': self.band,
                'source_type': source, 'source_note': note, 'content_verified': verified,
                'steps': steps + [{'type': 'reward', 'stars': 3}]}

    def ar(self, id_, title, steps, icon='📖'):
        return self.lesson(id_, title, icon, 'educational', self.ar_note, steps)

    def draft(self, id_, title, icon, source, note, steps):
        return self.lesson(id_, title, icon, source, note + DRAFT_TAG, steps, verified=False)

    # ---------- البناء ----------
    def build(self, units, new_names, earlier, arabic, drafts, approved, order_count=5):
        """units: (عنوان، رقم السورة الجديدة أو 0 للمراجعة، 4 مسودات أو None، دروس مراجعة متوافق عليها)"""
        self.arabic = {d['id']: d for d in arabic}
        self.drafts = {d['id']: d for d in drafts}
        self.approved = approved
        assert all(a in self.drafts for a in approved), approved
        track = [[d['id'] for d in arabic[u * 4:(u + 1) * 4]] for u in range(7)]
        os.makedirs(self.drafts_dir, exist_ok=True)
        for d in drafts:
            self._write(d, self.drafts_dir)
        for d in arabic:
            attach(d, self.key)
            self._write(d)
        rev = [0]
        in_review = 0  # كام خانة إيمان اتملت في وحدة المراجعة

        def next_review():
            r = earlier[rev[0] % len(earlier)]
            rev[0] += 1
            return r

        new = [u[1] for u in units if u[1]]
        new = list(dict.fromkeys(new))
        sessions, n, slot = [], 0, 0
        for ui, (utitle, surah, unit_drafts, pool) in enumerate(units):
            arr = track[ui]
            unit_faith = []
            for k in range(1, 11):
                n += 1
                sid = f'{self.prefix}_s{n:03d}'
                if surah == 0:
                    cur = new[(k - 1) % len(new)]
                    steps = [{'type': 'surah', 'surah': cur, 'repeat_each': 1},
                             {'type': 'surah', 'surah': next_review(), 'repeat_each': 1}]
                    title = f'مراجعة: {new_names[cur]}'
                else:
                    steps = [{'type': 'surah', 'surah': surah, 'repeat_each': 1 if k in (1, 9, 10) else 2}]
                    if k % 2 == 0:
                        steps.append({'type': 'surah', 'surah': next_review(), 'repeat_each': 1})
                    if k >= 7:
                        steps.append({'type': 'order', 'surah': surah, 'count': order_count,
                                      'question': 'رتّب الآيات كما حفظتها'})
                    title = f'سورة {new_names[surah]}'
                q = self.lesson(f'{sid}_q', title, '📖', 'quran', QNOTE, steps)
                self._write(q)
                if k in (1, 3, 5, 7):
                    b = arr[(k - 1) // 2]
                elif k in (2, 4, 6, 8):
                    draft_id = unit_drafts[k // 2 - 1] if unit_drafts else None
                    if draft_id is None:
                        # وحدة المراجعة: كل درس اتوافق عليه مرة واحدة بالدور، ولو
                        # المعتمد أقل من الخانات، الباقي مراجعة لأسئلة متوافق عليها.
                        ok = [x for u in units for x in (u[2] or []) if x in approved]
                        draft_id = ok[in_review] if in_review < len(ok) else None
                        in_review += 1
                    f = self._faith_slot(sid, draft_id, pool, slot)
                    slot += 1
                    attach(f, self.key)
                    self._write(f)
                    unit_faith.append(f['id'])
                    b = f['id']
                else:
                    rid = f'{sid}_t'
                    src = unit_faith + arr[:2] if k == 9 else [arr[2], arr[3]] + unit_faith[:2]
                    self._write(self._review(rid, 'مراجعة الوحدة' if k == 9 else f'احتفال وحدة «{utitle}»',
                                             '🔁' if k == 9 else '🎉', src))
                    b = rid
                sessions.append({'n': n, 'unit': ui + 1, 'unit_title': utitle, 'lessons': [q['id'], b]})
        with open(os.path.join(ROOT, f'assets/content/sessions/{self.key}.json'), 'w') as f:
            f.write(json.dumps({'band': self.band, 'level': self.key, 'sessions': sessions},
                               ensure_ascii=False, indent=1) + '\n')
        print(self.key, len(sessions), 'sessions;', len(drafts), 'drafts;', len(approved), 'approved')
        import lesson_index  # noqa: E402
        rows = lesson_index.build()
        lesson_index.OUT.write_text(json.dumps({"lessons": rows}, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")

    def _load(self, id_):
        if id_ in self.drafts: return self.drafts[id_]
        if id_ in self.arabic: return self.arabic[id_]
        with open(os.path.join(LESSONS, id_ + '.json')) as f:
            return json.load(f)

    def _review(self, id_, title, icon, source_ids, offset=1):
        """مراجعة: سؤال من كل درس، منسوخ كما هو من درس متوافق عليه."""
        steps = []
        for j, sid in enumerate(source_ids):
            d = self._load(sid)
            assert d['content_verified'], sid
            cs = [s for s in d['steps'] if s['type'] == 'choose']
            steps.append(cs[(j + offset) % len(cs)])
        srcs = {self._load(s)['source_type'] for s in source_ids}
        src = 'sahih_sunnah' if 'sahih_sunnah' in srcs else ('quran' if 'quran' in srcs else 'educational')
        note = 'مراجعة: أسئلة مأخوذة كما هي من دروس متوافق عليها: ' + '، '.join(source_ids) + '.'
        d = self.lesson(id_, title, icon, src, note, steps)
        lic = next((self._load(s).get('audio_license') for s in source_ids
                    if self._load(s).get('audio_license')), None)
        if lic and any('audio' in st for st in steps): d['audio_license'] = lic
        return d

    def _faith_slot(self, sid, draft_id, pool, i):
        rid = f'{sid}_f'
        if draft_id in self.approved:
            d = dict(self.drafts[draft_id], id=rid, content_verified=True)
            d['source_note'] = d['source_note'].replace(DRAFT_TAG, '')
            # APPROVED ممكن يكون قاموس {المعرّف: ملاحظة الاعتماد}؛ الملاحظة الفاضية تسيب المصدر زي ما هو.
            note = self.approved.get(draft_id) if isinstance(self.approved, dict) else None
            if note:
                base = d['source_note'].rstrip()
                d['source_note'] = (base if base.endswith('.') else base + '.') + ' ' + note
            return d
        srcs = [pool[(i + j) % len(pool)] for j in range(3)]
        return self._review(rid, 'أتذكّر ما تعلّمت', '🔁', srcs, offset=i)

    @staticmethod
    def _write(d, folder=LESSONS):
        with open(os.path.join(folder, d['id'] + '.json'), 'w') as f:
            f.write(json.dumps(d, ensure_ascii=False, indent=2) + '\n')
