"""يضيف خطوات الألعاب (تتبّع حرف، توصيل، ذاكرة، ترتيب آيات) قبل خطوة المكافأة.

آمن للتكرار: لا يضيف لعبة موجودة. لا يكتب نصًا قرآنيًا: خطوة ترتيب الآيات
تحمل رقم السورة وعدد الآيات فقط، والنص يُجلب من المصدر الموثّق وقت العرض.
"""
import glob
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'content', 'lessons')

# سور قصيرة آياتها أقل من أربع.
SHORT = {103: 3, 108: 3, 110: 3}


def insert_before_reward(d, step):
    if any(s['type'] == step['type'] for s in d['steps']):
        return False
    i = next((k for k, s in enumerate(d['steps']) if s['type'] == 'reward'), len(d['steps']))
    d['steps'].insert(i, step)
    return True


def save(path, d):
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(d, f, ensure_ascii=False, indent=2)
        f.write('\n')


def letters():
    n = 0
    for path in sorted(glob.glob(os.path.join(ROOT, 'a_arabic_letters_*.json'))):
        d = json.load(open(path, encoding='utf-8'))
        pairs = [[s['prompt'], s['options'][s['answer']]]
                 for s in d['steps'] if s['type'] == 'choose' and s.get('prompt')]
        if len(pairs) < 2:
            continue
        changed = insert_before_reward(d, {
            'type': 'trace', 'question': 'مرّ بإصبعك على الحرف', 'prompt': pairs[0][0]})
        changed |= insert_before_reward(d, {
            'type': 'match', 'question': 'وصّل كل حرف بصورة كلمة تبدأ به', 'pairs': pairs})
        changed |= insert_before_reward(d, {
            'type': 'memory', 'question': 'اقلب بطاقتين متشابهتين', 'cards': [p[1] for p in pairs]})
        if changed:
            save(path, d)
            n += 1
    return n


def quran():
    n = 0
    for path in sorted(glob.glob(os.path.join(ROOT, 'q_*.json'))):
        d = json.load(open(path, encoding='utf-8'))
        surah = next(s['surah'] for s in d['steps'] if s['type'] == 'surah')
        count = SHORT.get(surah, 4 if d['band'] == 'atfal' else 5)
        if insert_before_reward(d, {'type': 'order', 'surah': surah, 'count': count,
                                    'question': 'رتّب الآيات كما حفظتها'}):
            save(path, d)
            n += 1
    return n


if __name__ == '__main__':
    print('letters', letters(), 'quran', quran(), file=sys.stderr)
