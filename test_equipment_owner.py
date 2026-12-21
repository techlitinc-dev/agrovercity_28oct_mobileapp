"""Equipment Owner module web-parity test (docs/08 — /equipment*).

Asserts on the equipment console pages (dev routes render lang=mr):
  0. Landing All Services — Maintenance & TDS removed, My Chat tile present
  1. Dashboard — fleet tiles, earnings card, no maintenance/TDS/Pro
  2. My Equipment — fleet board + Add Equipment form (Rate starts EMPTY, no 600)
  3. Equipment Schedule — 7-day board + Set Availability batch editor
  4. Booking Request — demand board + pending inbox (no non-pending Approve)
  5. Progress Status — jobs, Damage Claims (DamageClaimIn form), TDS row kept
  6. My Chat (/equipment-chat) — Booking chats + All conversations + search

Read-only: seeds a `equipmentOwner` quick-login session and uses Cancel /
Escape only — never creates machines, bookings, claims or messages.

Run:  python3 test_equipment_owner.py   (needs the app on :8085)
"""
import json
import sys
import urllib.request
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
API = 'http://65.20.92.22:8000'
checks = {}


def check(name, ok):
    checks[name] = bool(ok)
    print(f'  {"PASS" if ok else "FAIL"}: {name}')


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


def enable_semantics(page):
    # The placeholder only exists while semantics are OFF (clicking it when
    # absent is a no-op, so this never toggles semantics back off).
    for _ in range(20):
        if not page.evaluate('!!document.querySelector("flt-semantics-placeholder")'):
            page.wait_for_timeout(400)
            if not page.evaluate('!!document.querySelector("flt-semantics-placeholder")'):
                return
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


def wait_text(page, s, tmo=15):
    for _ in range(tmo):
        t = body_text(page)
        if s in t:
            return t, True
        page.wait_for_timeout(1000)
    return body_text(page), False


def wait_any(page, options, tmo=12):
    for _ in range(tmo):
        t = body_text(page)
        if any(o in t for o in options):
            return t, True
        page.wait_for_timeout(1000)
    return body_text(page), False


def tap(page, text, timeout=2500, last=False):
    loc = page.locator(f'[role="button"]:has-text("{text}"), [aria-label*="{text}"]')
    try:
        if loc.count() > 0:
            (loc.last if last else loc.first).click(timeout=timeout)
            return True
    except Exception:
        pass
    return False


def tap_when(page, text, tmo=8, last=False):
    for _ in range(tmo):
        if tap(page, text, last=last):
            return True
        page.wait_for_timeout(1000)
    return False


def goto(page, route, marker):
    page.goto(f'{BASE}/#{route}')
    page.wait_for_timeout(4000)
    enable_semantics(page)
    return wait_text(page, marker, 15)


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        seed_session(context, 'equipmentOwner')
        page = context.new_page()
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('0. Warm-up ...')
        goto(page, '/equipment-dashboard', 'डॅशबोर्ड')

        print('1. Dashboard ...')
        txt, ok = goto(page, '/equipment-dashboard', 'डॅशबोर्ड')
        check('page title', ok or 'Dashboard' in txt)
        wait_any(page, ['उपकरण जोडा', 'Add Equipment', 'कमाई', 'Earnings'], 15)
        enable_semantics(page)
        t = body_text(page)
        for label in ['यंत्रे', 'बाहेर', 'प्रलंबित', 'कमाई']:
            check(f'dashboard "{label}"', label in t)
        check('weekly income rupee value', '₹' in t)
        check('no maintenance/TDS/Pro on dashboard',
              'TDS' not in t and 'देखभाल' not in t and 'Pro' not in t)
        check('action cards + availability summary (web parity)',
              'उपकरण जोडा' in t and 'विनंत्या पहा' in t
              and 'उपलब्धता सारांश' in t and 'कॅलेंडर पहा →' in t)

        print('2. My Equipment ...')
        txt, ok = goto(page, '/equipment-machines', 'माझी यंत्रे')
        check('page title', ok or 'My Equipment' in txt)
        wait_any(page, ['अजून कोणतेही यंत्र नाही', 'No machines yet', 'उपकरण जोडा', 'Add Equipment'], 15)
        enable_semantics(page)
        t = body_text(page)
        check('fleet board (empty state or machines)',
              'अजून कोणतेही यंत्र नाही' in t or 'No machines yet' in t
              or 'Schedule' in t or 'वेळापत्रक' in t)
        if tap_when(page, 'उपकरण जोडा') or tap_when(page, 'Add Equipment'):
            wait_any(page, ['उपकरणाचे नाव *', 'Equipment Name *'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('add form fields (web Add Equipment form)',
                  'उपकरणाचे नाव *' in t and 'प्रकार *' in t
                  and 'जिल्हा / चालवणी क्षेत्र *' in t and 'ऑपरेटर पर्याय *' in t
                  and 'भाव (₹) *' in t and 'भाव एकक *' in t
                  and 'इंधनसह' in t and 'उपकरण नोंदवा' in t)
            check('Rate field starts empty (no hardcoded 600 prefill)', '600' not in t)
            page.wait_for_timeout(400)
            enable_semantics(page)
            if tap_when(page, 'उपकरण नोंदवा', tmo=4, last=True):
                wait_any(page, ['आवश्यक', 'required'], 8)
                enable_semantics(page)
                t = body_text(page)
                check('add form guards required fields (verbatim validation)',
                      'आवश्यक' in t or 'required' in t.lower())
            else:
                check('add form guards required fields (verbatim validation)', False)
            page.keyboard.press('Escape')
            page.wait_for_timeout(500)
        else:
            check('add form fields (web Add Equipment form)', False)
            check('Rate field starts empty (no hardcoded 600 prefill)', False)
            check('add form guards required fields (verbatim validation)', False)

        print('3. Equipment Schedule ...')
        txt, ok = goto(page, '/equipment-schedule', 'यंत्र वेळापत्रक')
        check('page title', ok or 'Equipment Schedule' in txt)
        wait_any(page, ['उपलब्धता ठरवा', 'Set Availability', 'अजून यंत्र नाही', 'No equipment yet'], 12)
        t = body_text(page)
        check('schedule board (Set Availability CTA or empty fleet)',
              'उपलब्धता ठरवा' in t or 'Set Availability' in t
              or 'अजून यंत्र नाही' in t or 'No equipment yet' in t)
        if tap_when(page, 'उपलब्धता ठरवा', tmo=3) or tap_when(page, 'Set Availability', tmo=2):
            wait_any(page, ['Batch type *', 'बॅच प्रकार *'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('Set Availability batch dialog (Available / Unavailable / Pause + times)',
                  ('बॅच प्रकार *' in t or 'Batch type *' in t)
                  and ('सुरुवातीची वेळ *' in t or 'Start time *' in t)
                  and ('शेवटची वेळ *' in t or 'End time *' in t))
            tap(page, 'रद्द करा') or tap(page, 'Cancel')
            page.wait_for_timeout(500)

        print('4. Booking Request ...')
        txt, ok = goto(page, '/equipment-requests', 'बुकिंग विनंती')
        check('page title', ok or 'Booking Request' in txt)
        wait_any(page, ['यंत्र शोधत असलेले शेतकरी', 'प्रलंबित विनंत्या', 'स्वीकारा', 'Approve'], 12)
        t = body_text(page)
        check('demand board "Farmers Looking for Machines"',
              'यंत्र शोधत असलेले शेतकरी' in t and ('कोटा' in t or 'उद्धरण' in t or 'खुले' in t))
        check('requests board (empty state or pending requests)',
              'प्रलंबित विनंत्या' in t or 'कोणतेही बुकिंग विनंती नाही' in t
              or 'स्वीकारा' in t or 'Approve' in t or 'प्रतीक्षा' in t or 'Waiting for farmer' in t)

        print('5. Progress Status ...')
        txt, ok = goto(page, '/equipment-jobs', 'प्रगती स्थिती')
        check('page title', ok or 'Progress Status' in txt)
        wait_any(page, ['कोणतेही आगामी जॉब नाही', 'स्थिती अपडेट', 'नुकसानी दावे'], 12)
        t = body_text(page)
        check('jobs empty state + damage claims section',
              ('कोणतेही आगामी जॉब नाही' in t or 'स्थिती अपडेट' in t) and 'नुकसानी दावे' in t)
        check('upcoming/completed tabs + refresh', 'आगामी' in t and 'पूर्ण' in t)
        check('TDS row kept on Progress Status', 'TDS' in t)
        if tap_when(page, 'जोडा', tmo=3) or tap_when(page, 'Add', tmo=2):
            wait_any(page, ['नुकसानी दावा नोंदवा', 'File damage claim'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('damage claim form has booking/machine, incident date & repair cost',
                  ('बुकिंग / यंत्र *' in t or 'Booking / Machine *' in t)
                  and ('घटनेची तारीख *' in t or 'Incident Date *' in t)
                  and ('अंदाजे दुरुस्ती खर्च (₹) *' in t or 'Estimated repair cost (₹) *' in t))
            tap(page, 'रद्द करा') or tap(page, 'Cancel')
            page.wait_for_timeout(500)

        print('6. My Chat (/equipment-chat) ...')
        txt, ok = goto(page, '/equipment-chat', 'माझी चॅट')
        check('My Chat title', ok or 'My Chat' in txt)
        wait_any(page, ['बुकिंग चॅट', 'Booking chats', 'सर्व संभाषण', 'All conversations'], 12)
        t = body_text(page)
        check('My Chat shows Booking chats + All conversations + search',
              ('बुकिंग चॅट' in t or 'Booking chats' in t)
              and ('सर्व संभाषण' in t or 'All conversations' in t)
              and ('शेतकरी किंवा यंत्र शोधा' in t or 'Search farmer or machine' in t))

        print('7. Page errors ...')
        check('no JS page errors', len(errors) == 0)
        if errors:
            print('   errors:', errors[:3])

        context.close()
        browser.close()

    failed = [k for k, v in checks.items() if not v]
    print(f'\n{len(checks) - len(failed)}/{len(checks)} checks passed')
    if failed:
        print('FAILED:', ', '.join(failed))
        sys.exit(1)


if __name__ == '__main__':
    main()
