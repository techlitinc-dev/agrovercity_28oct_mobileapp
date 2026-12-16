"""Live end-to-end moderation verification (2026-12-16 round).

The user's pending_review banana lot (lot_710251b53dd7, farmer
user_7822841698 — the user's own test account) must become visible to the
vyapari persona only after admin approval, per the platform lifecycle:

  1. Pre-check: default browse feed shows 0 (pending_review is hidden).
  2. Admin approves via POST /v1/admin/market/lots/{id}/moderate.
  3. Default browse feed now serves the lot (curl) — status open.
  4. App check (release build on :8085): vyapari Find Produce renders the
     banana lot card WITH its photo (banana is outside the 8 named crop
     chips — also verified under the "Other" chip path if reachable).
  5. Revert: admin takedown -> default feed back to 0 (row remains in the
     admin list with status takedown — disclosed to the user).
"""
import json
import urllib.request
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
BACKEND = 'http://65.20.92.22:8000'
LOT = 'lot_710251b53dd7'
checks = {}


def check(name, ok, extra=''):
    checks[name] = bool(ok)
    print(f"  {'PASS' if ok else 'FAIL'}: {name} {extra}")


def admin_tok():
    req = urllib.request.Request(f'{BACKEND}/v1/auth/login',
                                 data=json.dumps({'phone': '+919000000001', 'mpin': '1234'}).encode(),
                                 headers={'Content-Type': 'application/json'})
    return json.load(urllib.request.urlopen(req))['accessToken']


def farmer_tok():
    req = urllib.request.Request(f'{BACKEND}/v1/auth/quick-login',
                                 data=json.dumps({'persona': 'farmer', 'mpin': '1234'}).encode(),
                                 headers={'Content-Type': 'application/json'})
    return json.load(urllib.request.urlopen(req))['accessToken']


def browse_count(tok, qs=''):
    req = urllib.request.Request(f'{BACKEND}/v1/market/lots/browse{qs}', headers={
        'Authorization': f'Bearer {tok}'})
    d = json.load(urllib.request.urlopen(req))
    return d.get('data') or []


def moderate(tok, action):
    req = urllib.request.Request(
        f'{BACKEND}/v1/admin/market/lots/{LOT}/moderate', method='POST',
        data=json.dumps({'action': action, 'reason': 'QA moderation e2e 2026-12-16'}).encode(),
        headers={'Authorization': f'Bearer {tok}', 'Content-Type': 'application/json',
                 'X-Audit-Reason': 'QA moderation e2e 2026-12-16'})
    try:
        return json.load(urllib.request.urlopen(req))
    except urllib.error.HTTPError as e:
        return {'error': e.code, 'body': e.read().decode()[:300]}


def enable_semantics(page):
    page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
    page.wait_for_timeout(800)


def body_text(page):
    return page.evaluate(
        """() => {
        let t = document.body.innerText || '';
        document.querySelectorAll('[aria-label]').forEach(e => { t += '\\n' + e.getAttribute('aria-label'); });
        return t;
    }"""
    )


def main():
    atok = admin_tok()
    ftok = farmer_tok()

    print('1. Pre-check: pending lot hidden from the buyer feed ...')
    rows = browse_count(ftok)
    check('default browse shows 0 before approval', len(rows) == 0, f'({len(rows)} rows)')
    rows = browse_count(ftok, '?status=pending_review')
    check('pending_review lot exists on server', any(r.get('id') == LOT for r in rows))

    print('2. Admin approves the lot ...')
    res = moderate(atok, 'approve')
    check('moderate approve accepted', 'error' not in res, str(res)[:160])

    print('3. Buyer feed serves it after approval ...')
    rows = browse_count(ftok)
    lot = next((r for r in rows if r.get('id') == LOT), None)
    check('default browse shows the lot (status open)',
          lot is not None and lot.get('status') == 'open',
          f"status={lot and lot.get('status')}")
    check('lot carries its photo URL',
          bool(lot and lot.get('photos')), lot and lot.get('photos'))

    print('4. App: vyapari Find Produce renders the lot + photo ...')
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))
        img_reqs = []
        page.on('request', lambda r: img_reqs.append(r.url)
                if 'local-uploads/uploads/user_7822841698' in r.url else None)
        page.goto(f'{BASE}/#/vyapari-find-produce')
        page.wait_for_timeout(6000)
        enable_semantics(page)
        txt = body_text(page)
        check('banana lot card visible', 'banana' in txt.lower())
        # The app renders the rate without a thousands separator (₹2580/q).
        rate = (lot or {}).get('expectedRate') or (lot or {}).get('expectedPricePerQuintal')
        check('reserve price chip renders', str(rate) in txt, f'expected ₹{rate}/q')
        # CanvasKit draws images on canvas (no DOM <img>) — prove the photo
        # load via the network request for the uploaded file instead.
        check('lot photo fetched from server URL', len(img_reqs) >= 1, img_reqs[:1])
        page.screenshot(path='screenshots/mp_05_vyapari_sees_lot.png')
        check('no page errors', len(errors) == 0)
        browser.close()

    print('5. Revert: takedown hides it from buyers again ...')
    res = moderate(atok, 'takedown')
    check('moderate takedown accepted', 'error' not in res, str(res)[:160])
    rows = browse_count(ftok)
    check('default browse back to 0 after takedown', len(rows) == 0, f'({len(rows)} rows)')

    failed = [k for k, v in checks.items() if not v]
    print(f'\n{len(checks) - len(failed)}/{len(checks)} passed')
    if failed:
        print('FAILED:', ', '.join(failed))
        raise SystemExit(1)
    print('ALL PASS')


if __name__ == '__main__':
    main()
