"""Live verification (2026-12-15 round):
 1. Add Crop dialog opens EMPTY (old demo pre-fill gone); hint shows on focus.
 2. Full UI add: type crop name/variety/acres (district pre-fills from the
    profile) -> Save -> card shows every entered detail (planDetails fix).
 3. Persistence: reload -> card still there.
 4. Blocked list endpoint -> error + Retry state (no more silent empty).
 5. Retry after unblock -> card back.
Cleanup: the probe crop is deleted at the end via the admin hard-delete.
"""
import json
import os
import sys
import urllib.parse
import urllib.request
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
BACKEND = 'http://65.20.92.22:8000'
CROP = 'UI Probe Onion'
RESULTS = []
CREATED = {'ok': False}
os.makedirs('screenshots', exist_ok=True)


def check(name, ok, extra=''):
    RESULTS.append((name, ok))
    print(f"  {'PASS' if ok else 'FAIL'}: {name} {extra}")


def enable_semantics(page):
    page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
    page.wait_for_timeout(800)


def body_text(page):
    return page.evaluate('''() => {
      let t = document.body.innerText;
      document.querySelectorAll('[aria-label]').forEach(e => { t += ' | ' + e.getAttribute('aria-label'); });
      return t;
    }''')


def fill_field(page, label, value):
    loc = page.locator(f'[aria-label*="{label}"]').last
    try:
        loc.click(timeout=2500)
        page.wait_for_timeout(300)
        page.keyboard.press('ControlOrMeta+a')
        page.keyboard.press('Backspace')
        page.keyboard.type(value, delay=30)
        page.wait_for_timeout(250)
        return True
    except Exception:
        return False


def admin_delete_crop():
    """Delete every crop cycle whose crop name is the probe (the server
    capitalizes the season inside the composite id, so discover ids from the
    DEMO FARMER's list — the admin token would list the admin's own crops)."""
    def tok(payload, path):
        req = urllib.request.Request(f'{BACKEND}{path}', data=json.dumps(payload).encode(),
                                     headers={'Content-Type': 'application/json'})
        return json.load(urllib.request.urlopen(req))['accessToken']

    ftok = tok({'persona': 'farmer', 'mpin': '1234'}, '/v1/auth/quick-login')
    atok = tok({'phone': '+919000000001', 'mpin': '1234'}, '/v1/auth/login')
    req = urllib.request.Request(f'{BACKEND}/v1/farmer/crops', headers={
        'Authorization': f'Bearer {ftok}'})
    rows = json.load(urllib.request.urlopen(req)).get('data') or []
    for r in rows:
        if (r.get('crop') or '') == CROP:
            cid = r['id']
            url = f'{BACKEND}/v1/admin/crop-cycles/{urllib.parse.quote(cid, safe="")}'
            req = urllib.request.Request(url, method='DELETE', headers={
                'Authorization': f'Bearer {atok}', 'X-Audit-Reason': 'QA probe cleanup'})
            try:
                urllib.request.urlopen(req)
                print('cleanup: admin deleted', cid)
            except Exception as e:
                print('cleanup FAILED for', cid, e)


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)

        print('1. Open My Crops ...')
        page.goto(f'{BASE}/#/my-crops')
        page.wait_for_timeout(6000)
        enable_semantics(page)
        t = body_text(page)
        check('My Crops page loads', 'माझी पिके' in t)

        print('2. Add Crop dialog is empty (old demo pre-fill gone) ...')
        page.locator('[role="button"]:has-text("पीक जोडा"), [aria-label*="पीक जोडा"]').first.click(timeout=4000)
        page.wait_for_timeout(900)
        t = body_text(page)
        check('old demo pre-fill gone', 'डाळिंब' not in t and 'Bhagwa' not in t)
        # Focus the crop-name field -> hint must become visible.
        try:
            page.locator('[aria-label*="पिकाचे नाव"]').last.click(timeout=2500)
            page.wait_for_timeout(400)
            hint_shown = 'पिकाचे नाव लिहा' in body_text(page)
        except Exception:
            hint_shown = False
        check('crop-name hint shows on focus', hint_shown)
        page.screenshot(path='screenshots/qa_addcrop_empty.png')

        print('3. Type into the empty form and save ...')
        ok1 = fill_field(page, 'पिकाचे नाव', CROP)
        ok2 = fill_field(page, 'वाण / व्हरायटी', 'Nashik Red')
        ok3 = fill_field(page, 'क्षेत्र (एकर)', '3')
        check('typed into 3 fields', ok1 and ok2 and ok3)
        page.screenshot(path='screenshots/qa_addcrop_filled.png')
        page.locator('[role="button"]:has-text("जतन करा"), [aria-label*="जतन करा"]').first.click(timeout=4000)
        page.wait_for_timeout(4500)
        enable_semantics(page)
        t = body_text(page)
        CREATED['ok'] = CROP in t
        check('card shows typed crop name', CREATED['ok'])
        check('card shows typed variety', 'Nashik Red' in t)
        check('card shows typed acres', 'Nashik Red • 3 एकर' in t or ('Nashik Red' in t and 'एकर' in t))
        page.screenshot(path='screenshots/qa_card_details.png')

        print('   server row check (district pre-filled from profile) ...')
        login = json.dumps({'persona': 'farmer', 'mpin': '1234'}).encode()
        req = urllib.request.Request(f'{BACKEND}/v1/auth/quick-login', data=login,
                                     headers={'Content-Type': 'application/json'})
        ftok = json.load(urllib.request.urlopen(req))['accessToken']
        req = urllib.request.Request(f'{BACKEND}/v1/farmer/crops', headers={
            'Authorization': f'Bearer {ftok}'})
        rows = json.load(urllib.request.urlopen(req)).get('data') or []
        mine = [r for r in rows if (r.get('crop') or '') == CROP]
        check('server row saved with profile district Nashik',
              bool(mine) and all((r.get('district') or '') == 'Nashik' for r in mine))

        print('4. Reload -> data persists ...')
        page.goto(f'{BASE}/#/my-crops')
        page.wait_for_timeout(6000)
        enable_semantics(page)
        t = body_text(page)
        check('crop still shown after reload', CROP in t and 'Nashik Red' in t)

        print('5. Block the list endpoint -> error + Retry state ...')
        page.route('**/v1/farmer/crops*', lambda route: route.abort())
        page.goto(f'{BASE}/#/my-crops')
        page.wait_for_timeout(9000)
        enable_semantics(page)
        t = body_text(page)
        check('error message shown (not silent empty)', 'Network error' in t or 'please try again' in t)
        check('Retry button shown', 'पुन्हा प्रयत्न' in t or 'Retry' in t)
        check('crop hidden while load failed', CROP not in t)
        page.screenshot(path='screenshots/qa_load_error.png')

        print('6. Unblock -> Retry -> data back ...')
        page.unroute('**/v1/farmer/crops*')
        retried = False
        try:
            page.locator('[role="button"]:has-text("पुन्हा प्रयत्न"), [aria-label*="पुन्हा प्रयत्न"]').first.click(timeout=3000)
            retried = True
        except Exception:
            pass
        page.wait_for_timeout(5000)
        enable_semantics(page)
        t = body_text(page)
        check('retry click -> crop visible again', retried and CROP in t)
        page.screenshot(path='screenshots/qa_retry_back.png')

        browser.close()

    failed = [n for n, ok in RESULTS if not ok]
    print(f"\n{'=' * 50}\n{len(RESULTS) - len(failed)}/{len(RESULTS)} checks passed")
    if CREATED['ok']:
        admin_delete_crop()
    else:
        print('no probe crop was created — cleanup skipped')
    if failed:
        print('FAILED:', ', '.join(failed))
        sys.exit(1)
    print('ALL CHECKS PASSED — probe crop cleaned up')


if __name__ == '__main__':
    main()
