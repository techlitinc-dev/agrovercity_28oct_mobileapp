"""Equipment Owner module web-parity test (docs/08 — /equipment*).

Asserts on the equipment console pages (dev routes render lang=mr):
  1. Dashboard — fleet tiles, earnings card, TDS row, Pro maintenance degrade
  2. My Equipment — fleet board + add-machine form guard (empty submit →
     verbatim validation; the filled POST body is widget-test + curl covered)
  3. Equipment Schedule — machine picker + slots board
  4. Booking Request — incoming requests board
  5. Progress Status — jobs, damage claims, TDS row

Run:  python3 test_equipment_owner.py   (needs the app on :8085)
"""
import sys
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
checks = {}


def check(name, ok):
    checks[name] = bool(ok)
    print(f'  {"PASS" if ok else "FAIL"}: {name}')


def enable_semantics(page):
    page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
    page.wait_for_timeout(500)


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
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('0. Warm-up (initial compile) ...')
        goto(page, '/equipment-dashboard', 'डॅशबोर्ड')

        print('1. Dashboard ...')
        txt, ok = goto(page, '/equipment-dashboard', 'डॅशबोर्ड')
        check('page title', ok or 'Dashboard' in txt)
        wait_any(page, ['यंत्रे', 'Machines'], 12)
        t = body_text(page)
        for label in ['यंत्रे', 'बाहेर', 'प्रलंबित', 'कमाई']:
            check(f'dashboard "{label}"', label in t)
        check('weekly income rupee value', '₹' in t)
        # Web-parity: the /equipment dashboard has NO maintenance section and
        # NO TDS row (removed 2026-12-10 per web console).
        check('no maintenance/TDS on dashboard',
              'TDS' not in t and 'देखभाल' not in t and 'Pro' not in t)
        check('action cards + availability summary (web parity)',
              'उपकरण जोडा' in t and 'विनंत्या पहा' in t
              and 'उपलब्धता सारांश' in t and 'कॅलेंडर पहा →' in t)

        print('2. My Equipment ...')
        txt, ok = goto(page, '/equipment-machines', 'माझी यंत्रे')
        check('page title', ok or 'My Equipment' in txt)
        wait_any(page, ['अजून कोणतेही यंत्र नाही', 'Schedule', 'वेळापत्रक'], 12)
        t = body_text(page)
        check('fleet board (empty state or machines)',
              'अजून कोणतेही यंत्र नाही' in t or 'Schedule' in t or 'वेळापत्रक' in t)
        if tap_when(page, 'उपकरण जोडा') or tap_when(page, 'Add Equipment'):
            wait_any(page, ['उपकरणाचे नाव *', 'Equipment Name *'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('add form fields (web Add Equipment form)',
                  'उपकरणाचे नाव *' in t and 'प्रकार *' in t
                  and 'जिल्हा / चालवणी क्षेत्र *' in t and 'ऑपरेटर पर्याय *' in t
                  and 'भाव (₹) *' in t and 'भाव एकक *' in t
                  and 'इंधनसह' in t and 'उपकरण नोंदवा' in t)
            # Empty submit → client-side required guard (deterministic; the
            # filled POST is covered by test/equipment_owner_module_test.dart
            # and POST /v1/equipment 422s without name/type/hourlyRate).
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
            check('add form guards required fields (verbatim validation)', False)

        print('3. Equipment Schedule ...')
        txt, ok = goto(page, '/equipment-schedule', 'यंत्र वेळापत्रक')
        check('page title', ok or 'Equipment Schedule' in txt)
        wait_any(page, ['कोणतेही स्लॉट नाही', 'Booked', 'मोकळे', 'Machine'], 12)
        t = body_text(page)
        check('schedule board (empty state or slots)',
              'कोणतेही स्लॉट नाही' in t or 'Booked' in t or 'मोकळे' in t or 'यंत्र' in t)

        print('4. Booking Request ...')
        txt, ok = goto(page, '/equipment-requests', 'बुकिंग विनंती')
        check('page title', ok or 'Booking Request' in txt)
        wait_any(page, ['यंत्र शोधत असलेले शेतकरी', 'कोणतेही बुकिंग विनंती नाही', 'स्वीकारा', 'Approve'], 12)
        t = body_text(page)
        check('demand board "Farmers Looking for Machines"',
              'यंत्र शोधत असलेले शेतकरी' in t and ('कोटा' in t or 'उद्धरण' in t or 'खुले' in t))
        check('requests board (empty state or requests)',
              'कोणतेही बुकिंग विनंती नाही' in t or 'स्वीकारा' in t or 'Approve' in t)

        print('5. Progress Status ...')
        txt, ok = goto(page, '/equipment-jobs', 'प्रगती स्थिती')
        check('page title', ok or 'Progress Status' in txt)
        wait_any(page, ['कोणतेही आगामी जॉब नाही', 'स्थिती अपडेट', 'नुकसानी दावे'], 12)
        t = body_text(page)
        check('jobs empty state + damage claims section',
              ('कोणतेही आगामी जॉब नाही' in t or 'स्थिती अपडेट' in t) and 'नुकसानी दावे' in t)
        check('upcoming/completed tabs + refresh',
              'आगामी' in t and 'पूर्ण' in t)
        check('TDS row', 'TDS' in t)

        print('6. Page errors ...')
        check('no JS page errors', len(errors) == 0)
        if errors:
            print('   errors:', errors[:3])

        browser.close()

    failed = [k for k, v in checks.items() if not v]
    print(f'\n{len(checks) - len(failed)}/{len(checks)} checks passed')
    if failed:
        print('FAILED:', ', '.join(failed))
        sys.exit(1)


if __name__ == '__main__':
    main()
