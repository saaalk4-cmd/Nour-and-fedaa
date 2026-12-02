#!/usr/bin/env python3
"""يقارن نص حديث منسوخًا من sunnah.com بالنسخة المحفوظة في التطبيق.

التشغيل: python3 tool/check_hadith.py bukhari_6114 < pasted.txt
- يطبع «مطابق بالتشكيل» أو «مطابق بالحروف فقط» أو أول موضع اختلاف.
- يقارن قول النبي ﷺ (ما بين « ») بعد توحيد ترتيب التشكيل (NFC) وعلامات التنصيص.
"""
import json, os, re, sys, unicodedata as u

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HAR = set(chr(c) for c in range(0x064B, 0x0653)) | {'ٰ', 'ـ'}

def clean(t):
    t = u.normalize('NFC', t).replace('‏', '').replace('‎', '')
    t = re.sub(r'["“”]', '"', t)
    return re.sub(r'\s+', ' ', t).strip()

def bare(t):
    t = ''.join(c for c in clean(t) if c not in HAR)
    t = re.sub(r'[^ء-ي ]', ' ', t)
    return re.sub(r'\s+', ' ', t).strip()

def main():
    hid = sys.argv[1]
    d = json.load(open(os.path.join(ROOT, 'assets/content/hadith', hid + '.json'), encoding='utf-8'))
    pasted = clean(sys.stdin.read())
    pasted_q = pasted.replace('"', '')
    quotes = re.findall(r'«([^»]*)»', d['matn']) or [d['matn']]
    full = True
    for q in quotes:
        q = clean(q)
        if q in pasted_q:
            continue
        full = False
        if bare(q) in bare(pasted):
            print(f'{hid}: الحروف مطابقة، والتشكيل مختلف في: {q[:60]}…')
        else:
            a, b = bare(q), bare(pasted)
            i = next((k for k in range(min(len(a), len(b))) if a[k] != b[k]), 0)
            print(f'{hid}: اختلاف في الكلمات. نصنا: «{q}»')
            sys.exit(1)
    if full:
        print(f'{hid}: مطابق بالتشكيل')

if __name__ == '__main__':
    main()
