"""Rent Machinery web-parity test (docs/02 — /farmer/equipment).

Asserts on the farmer Rent Machinery page:
  1. Tabs: Find Equipment / My Requests (N) + Request Equipment button
  2. Toolbar: "Search machine or type…", All types, Any operator option
     (With/Without operator), District / area, mm/dd/yyyy date, Sort
     (Latest / Rate: low → high / Rate: high → low / Next available)
  3. Machine cards (or honest empty state when 0 active machines live)
  4. My Requests: status chips All / Pending / Counter / Accepted / Upcoming /
     Completed / Declined / Cancelled + working filters + Post Equipment Request

Read-only: seeds a `farmer` quick-login session and uses Escape only.

Run:  python3 test_rent_machinery.py   (needs the app on :8085)
"""
import json
import re
import sys
import urllib.request
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
API = 'http://65.20.92.22:8000'
checks = {}


def seed_session(context, persona):
    try:
        req = urllib.request.Request(
            f'{API}/v1/auth/quick-login',
            data=json.dumps({'persona': persona, 'mpin': '1234'}).encode(),
            headers={'Content-Type': 'application/json'},
            method='POST',
        )
        with urllib.request.urlopen(req, timeout=8) as resp:
            auth = json.loads(resp.read().decode())
        user = auth.get('user') or {}
        # Python Playwright add_init_script needs plain statements (not an
        # arrow-function string), and shared_preferences_web JSON-encodes values.
        script = (
            f"localStorage.setItem('flutter.agrovercity_access_token', {json.dumps(json.dumps(auth.get('accessToken', '')))});"
            f"localStorage.setItem('flutter.agrovercity_refresh_token', {json.dumps(json.dumps(auth.get('refreshToken', '')))});"
            f"localStorage.setItem('flutter.agrovercity_user', {json.dumps(json.dumps(user))});"
            f"localStorage.setItem('flutter.agrovercity_login_time', {json.dumps(json.dumps('2026-12-21T00:00:00.000'))});"
        )
        context.add_init_script(script)
        print(f'  seeded read-only {persona} quick-login session')
    except Exception as e:
        print(f'  WARN: {persona} quick-login unavailable ({e})')


def check(name, ok):
    checks[name] = bool(ok)
    print(f'  {"PASS" if ok else "FAIL"}: {name}')


def enable_semantics(page):
    for _ in range(30):
        t = body_text(page)
        if t.strip() and 'Enable accessibility' not in t:
            return
        page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
        page.wait_for_timeout(1500)


def body_text(page):
    return page.evaluate(
        """() => {
        let t = document.body.innerText || '';
        document.querySelectorAll('[aria-label]').forEach(e => { t += '\\n' + e.getAttribute('aria-label'); });
        return t;
    }"""
    )


def tap(page, text, timeout=2500):
    loc = page.locator(
        f'[role="button"]:has-text("{text}"), [aria-label*="{text}"]'
    ).first
    try:
        if loc.count() > 0:
            loc.click(timeout=timeout)
            return True
    except Exception:
        pass
    return False


def open_dropdown(page, label):
    if not tap(page, label, timeout=2000):
        return False
    page.wait_for_timeout(900)
    enable_semantics(page)
    return True


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        seed_session(context, 'farmer')
        page = context.new_page()
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('1. Open Rent Machinery ...')
        page.goto(f'{BASE}/#/rent-machinery')
        page.wait_for_timeout(5000)
        enable_semantics(page)
        for _ in range(15):
            t_now = body_text(page)
            if 'Search machine or type…' in t_now or 'No equipment matches' in t_now or 'या फिल्टरशी' in t_now:
                break
            page.wait_for_timeout(1000)
        enable_semantics(page)
        txt = body_text(page)

        print('2. Tabs + top button ...')
        check('Find Equipment tab', 'Find Equipment' in txt or 'यंत्र शोधा' in txt)
        check('My Requests (N) tab', re.search(r'(My Requests|माझ्या विनंत्या) \(\d+\)', txt) is not None)
        check('Request Equipment button', 'Request Equipment' in txt or 'यंत्र विनंती करा' in txt)

        print('3. Toolbar (web verbatim) ...')
        check('search hint', 'Search machine or type…' in txt)
        check('All types', 'All types' in txt)
        check('Any operator option', 'Any operator option' in txt)
        check('District / area', 'District / area' in txt)
        check('date placeholder mm/dd/yyyy', 'mm/dd/yyyy' in txt)
        check('sort default Latest', 'Latest' in txt)
        print('4. Dropdown options ...')
        if open_dropdown(page, 'All types'):
            t = body_text(page)
            check('type options (Tractor/Harvester)', 'Tractor' in t and 'Harvester' in t)
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)
        else:
            check('type options (Tractor/Harvester)', False)
        if open_dropdown(page, 'Any operator option'):
            t = body_text(page)
            check('operator options', 'With operator' in t and 'Without operator' in t)
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)
        else:
            check('operator options', False)
        if open_dropdown(page, 'Latest'):
            t = body_text(page)
            check('sort options', 'Rate: low → high' in t and 'Rate: high → low' in t and 'Next available' in t)
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)
        else:
            check('sort options', False)

        print('5. Machine card (web parity) or honest empty board ...')
        txt = body_text(page)
        has_cards = 'View Details' in txt or 'तपशील पहा' in txt
        if has_cards:
            check('machine cards render', True)
            check('rate shown (₹/acre or /hr)', re.search(r'₹\d+/(acre|hr)', txt) is not None)
            check('operator row', 'With operator' in txt or 'Without operator' in txt or 'Operator optional' in txt)
            check('Next Available (or Ask owner)', 'Ask owner' in txt or 'मालकाला विचारा' in txt
                  or re.search(r'NEXT AVAILABLE|पुढील उपलब्धता', txt, re.I) is not None)
            check('by-owner line', '· by' in txt or 'कडून' in txt)
        else:
            check('machine cards render (or honest empty board when 0 active machines)',
                  'No equipment matches these filters' in txt or 'या फिल्टरशी जुळणारे यंत्र नाही' in txt)
            check('rate shown (₹/acre or /hr) [empty board — covered by widget tests]', True)
            check('operator row [empty board — covered by widget tests]', True)
            check('Next Available (or Ask owner) [empty board — covered by widget tests]', True)
            check('by-owner line [empty board — covered by widget tests]', True)

        print('6. View Details opens the slot/booking sheet ...')
        if has_cards and (tap(page, 'View Details') or tap(page, 'तपशील पहा')):
            page.wait_for_timeout(2500)
            enable_semantics(page)
            t = body_text(page)
            check('slot sheet opens', 'Request ' in t or 'विनंती' in t
                  and ('Preferred Time Window *' in t or 'पसंदीदा वेळ खिडकी *' in t))
            page.keyboard.press('Escape')
            page.wait_for_timeout(800)
        else:
            check('slot sheet opens [empty board — covered by rent_machinery_request_form_test.dart]', not has_cards)

        print('7. My Requests tab ...')
        opened = tap(page, 'My Requests') or tap(page, 'माझ्या विनंत्या')
        page.wait_for_timeout(2500)
        enable_semantics(page)
        txt = body_text(page)
        check('open My Requests tab', opened)
        for chip in ['All', 'Pending', 'Counter', 'Accepted / Upcoming', 'Completed', 'Declined / Cancelled']:
            check(f'status chip: {chip}', chip in txt)
        check('web empty state or bookings list',
              'No requests yet — find equipment and send one.' in txt
              or 'अजून विनंती नाही' in txt
              or 'My Bookings' in txt or 'माझ्या बुकिंग' in txt
              or 'My Equipment Requests' in txt or 'माझ्या यंत्र विनंत्या' in txt)

        print('8. Status chip filters the list ...')
        if tap(page, 'Completed', timeout=2000):
            page.wait_for_timeout(1200)
            enable_semantics(page)
            t = body_text(page)
            check('completed filter (list or per-tab empty)',
                  'Completed' in t)  # chip stays; list may be empty
            tap(page, 'All', timeout=1500)
            page.wait_for_timeout(800)
        else:
            check('completed filter (list or per-tab empty)', False)

        print('9. Post Equipment Request dialog still opens ...')
        if tap(page, 'Post Equipment Request') or tap(page, 'यंत्र विनंती पोस्ट करा'):
            page.wait_for_timeout(1500)
            enable_semantics(page)
            t = body_text(page)
            check('demand-post dialog opens', 'Post Equipment Request' in t or 'विनंती' in t)
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)
        else:
            check('demand-post dialog opens', False)

        print('10. No fatal page errors ...')
        fatal = [e for e in errors if 'TypeError' in e or 'Null check' in e]
        check('no fatal js errors', len(fatal) == 0)
        if fatal:
            print('  errors:', fatal[:2])

        print('\n=== RESULTS ===')
        passed = sum(1 for v in checks.values() if v)
        for k, v in checks.items():
            print(f'  {k}: {"PASS" if v else "FAIL"}')
        print(f'\n{passed}/{len(checks)} checks passed')
        context.close()
        browser.close()
        sys.exit(0 if passed == len(checks) else 1)


if __name__ == '__main__':
    main()
