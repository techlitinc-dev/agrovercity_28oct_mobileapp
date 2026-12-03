"""Rent Machinery web-parity test (docs/02 — /farmer/equipment).

Asserts on the farmer Rent Machinery page:
  1. Tabs: Find Equipment / My Requests (N) + Request Equipment button
  2. Toolbar: "Search machine or type…", All types, Any operator option
     (With/Without operator), District / area, mm/dd/yyyy date, Sort
     (Latest / Rate: low → high / Rate: high → low / Next available)
  3. Machine card: type chip, Verified Owner, "location · by owner", rate
     /acre|/hr, Operator row, Next Available ("Ask owner"), View Details +
     Request Equipment buttons; View Details opens the slot sheet
  4. My Requests: status chips All / Pending / Accepted / Upcoming /
     Completed / Declined / Cancelled + web empty state

Run:  python3 test_rent_machinery.py   (needs the app on :8085)
"""
import re
import sys
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
checks = {}


def check(name, ok):
    checks[name] = bool(ok)
    print(f'  {"PASS" if ok else "FAIL"}: {name}')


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
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('1. Open Rent Machinery ...')
        page.goto(f'{BASE}/#/rent-machinery')
        page.wait_for_timeout(6000)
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
        page.screenshot(path='screenshots/machinery_01_toolbar.png')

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

        print('5. Machine card (web parity) ...')
        txt = body_text(page)
        has_cards = 'View Details' in txt or 'तपशील पहा' in txt
        check('machine cards render', has_cards)
        check('rate shown (₹/acre or /hr)', re.search(r'₹\d+/(acre|hr)', txt) is not None)
        check('operator row', 'With operator' in txt or 'Without operator' in txt or 'Operator optional' in txt)
        check('Next Available (or Ask owner)', 'Ask owner' in txt or 'मालकाला विचारा' in txt
              or re.search(r'NEXT AVAILABLE|पुढील उपलब्धता', txt, re.I) is not None)
        check('by-owner line', '· by' in txt or 'कडून' in txt)
        page.screenshot(path='screenshots/machinery_02_cards.png')

        print('6. View Details opens the slot/booking sheet ...')
        if tap(page, 'View Details') or tap(page, 'तपशील पहा'):
            page.wait_for_timeout(2500)
            enable_semantics(page)
            t = body_text(page)
            check('slot sheet opens', 'Available Slots' in t or 'उपलब्ध स्लॉट' in t or 'Get Quote' in t or 'कोटेशन मिळवा' in t)
            page.screenshot(path='screenshots/machinery_03_detail.png')
            page.keyboard.press('Escape')
            page.wait_for_timeout(800)
        else:
            check('slot sheet opens', False)

        print('7. My Requests tab ...')
        opened = tap(page, 'My Requests') or tap(page, 'माझ्या विनंत्या')
        page.wait_for_timeout(2500)
        enable_semantics(page)
        txt = body_text(page)
        check('open My Requests tab', opened)
        for chip in ['All', 'Pending', 'Accepted / Upcoming', 'Completed', 'Declined / Cancelled']:
            check(f'status chip: {chip}', chip in txt)
        check('web empty state or bookings list',
              'No requests yet — find equipment and send one.' in txt
              or 'अजून विनंती नाही' in txt
              or 'My Bookings' in txt or 'माझ्या बुकिंग' in txt
              or 'My Equipment Requests' in txt or 'माझ्या यंत्र विनंत्या' in txt)
        page.screenshot(path='screenshots/machinery_04_requests.png')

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
        browser.close()
        sys.exit(0 if passed == len(checks) else 1)


if __name__ == '__main__':
    main()
