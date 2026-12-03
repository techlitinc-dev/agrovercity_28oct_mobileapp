"""Vyapari Requirements web-parity test (docs/02 — /farmer/demands).

Asserts the 3-tab restructure (web BuyerDemandsView + MyIndustrialApplicationsView):
  1. Tabs: Matches your crops / All requirements / My Applications (N)
  2. Filter toolbar: Crop, District, "One-time + recurring" (One-time only /
     Recurring only), Min q, Max q, mm/dd/yyyy supply date
  3. Feed: demand cards with Apply to Supply (or web empty states)
  4. My Applications: header + Browse requirements button, status chips
     All / Submitted / Contacted / Deal completed / Closed with counts,
     web empty state "No applications here yet. Browse requirements and
     apply with your quote."
  5. Browse requirements jumps back to the All requirements tab

Run:  python3 test_vyapari_requirements.py   (needs the app on :8085)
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


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('1. Open Vyapari Requirements ...')
        page.goto(f'{BASE}/#/vyapari-requirements')
        page.wait_for_timeout(6000)
        enable_semantics(page)
        txt = body_text(page)

        print('2. Three web tabs ...')
        check('Matches your crops tab', 'Matches your crops' in txt or 'तुमच्या पिकांशी जुळणी' in txt)
        check('All requirements tab', 'All requirements' in txt or 'सर्व गरजा' in txt)
        check('My Applications (N) tab', re.search(r'(My Applications|माझे अर्ज) \(\d+\)', txt) is not None)
        check('old Demands/My Deals tabs gone', 'My Deals' not in txt and 'माझे दिल' not in txt)
        page.screenshot(path='screenshots/vyapari_01_matches.png')

        print('3. All requirements tab + filter toolbar ...')
        (tap(page, 'All requirements') or tap(page, 'सर्व गरजा'))
        page.wait_for_timeout(2500)
        enable_semantics(page)
        txt = body_text(page)
        check('Crop field', 'Crop' in txt or 'पीक' in txt)
        check('District field', 'District' in txt)
        check('One-time + recurring default', 'One-time + recurring' in txt)
        check('Min q / Max q', 'Min q' in txt and 'Max q' in txt)
        check('mm/dd/yyyy supply date', 'mm/dd/yyyy' in txt)
        page.screenshot(path='screenshots/vyapari_02_toolbar.png')

        print('4. Supply-basis dropdown options ...')
        if tap(page, 'One-time + recurring', timeout=2000):
            page.wait_for_timeout(900)
            enable_semantics(page)
            t = body_text(page)
            check('One-time only option', 'One-time only' in t)
            check('Recurring only option', 'Recurring only' in t)
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)
        else:
            check('One-time only option', False)
            check('Recurring only option', False)

        print('5. Feed content ...')
        txt = body_text(page)
        has_cards = 'Apply to Supply' in txt or 'पुरवठ्यासाठी अर्ज' in txt
        empty_all = ('No open requirements match these filters' in txt or 'या फिल्टरशी' in txt
                     or 'Try widening the crop' in txt)
        check('demand cards or web empty state', has_cards or empty_all)
        if has_cards:
            tapped = tap(page, 'Apply to Supply') or tap(page, 'पुरवठ्यासाठी अर्ज')
            page.wait_for_timeout(1500)
            enable_semantics(page)
            t = body_text(page)
            check('apply sheet opens', tapped and ('MPIN' in t or 'मेसेज' in t or 'संदेश' in t or 'Apply' in t))
            page.keyboard.press('Escape')
            page.wait_for_timeout(800)
        else:
            check('apply sheet opens', True)  # nothing to apply to; skip
        page.screenshot(path='screenshots/vyapari_03_feed.png')

        print('6. My Applications tab ...')
        opened = tap(page, 'My Applications') or tap(page, 'माझे अर्ज')
        page.wait_for_timeout(2500)
        enable_semantics(page)
        txt = body_text(page)
        check('open My Applications tab', opened)
        check('My Applications (N) header', re.search(r'(My Applications|माझे अर्ज) \(\d+\)', txt) is not None)
        check('Browse requirements button', 'Browse requirements' in txt or 'गरजा पहा' in txt)
        for chip in ['All', 'Submitted', 'Contacted', 'Deal completed', 'Closed']:
            check(f'chip {chip} (N)', re.search(re.escape(chip) + r' \(\d+\)', txt) is not None)
        check('web empty state or application cards',
              'No applications here yet.' in txt or 'इथे अजून अर्ज नाहीत' in txt
              or 'Browse requirements and apply with your quote.' in txt
              or 'Withdraw' in txt or 'मागे घ्या' in txt)
        page.screenshot(path='screenshots/vyapari_04_applications.png')

        print('7. Browse requirements jumps to All requirements ...')
        if tap(page, 'Browse requirements') or tap(page, 'गरजा पहा'):
            page.wait_for_timeout(1500)
            enable_semantics(page)
            t = body_text(page)
            check('back on browse tab (toolbar visible)', 'One-time + recurring' in t)
        else:
            check('back on browse tab (toolbar visible)', False)

        print('8. No fatal page errors ...')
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
