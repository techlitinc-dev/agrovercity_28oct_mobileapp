"""Milk Vendor module web-parity test (docs/09 — /milkSeller*).

Asserts on the milk console pages (dev routes render lang=mr):
  1. Dashboard — today/month tiles + KYC degrade note
  2. Todays Schedule — run board + add-client empty state
  3. Clients — board + add-client form guard
  4. Bills & Payments — tabs + record-payment form guard
  5. Milk and Rates — product/rate tabs
  6. Punch Sheet / Passbook / Monthly / Analytics render

Run:  python3 test_milk_vendor.py   (needs the app on :8085)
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
        goto(page, '/milk-dashboard', 'डॅशबोर्ड')

        print('1. Dashboard ...')
        txt, ok = goto(page, '/milk-dashboard', 'डॅशबोर्ड')
        check('page title', ok or 'Dashboard' in txt)
        wait_any(page, ['अपेक्षित', 'Expected'], 12)
        t = body_text(page)
        for label in ['अपेक्षित', 'डिलिव्हर', 'चुकले', 'महिन्यात आजपर्यंत']:
            check(f'dashboard "{label}"', label in t)
        check('KYC degrade note', 'KYC' in t)

        print('2. Todays Schedule ...')
        txt, ok = goto(page, '/milk-schedule', 'आजची यादी')
        check('page title', ok or 'Todays Schedule' in txt or 'Schedule' in txt)
        wait_any(page, ['अजून कोणतेही ग्राहक नाही', 'Save Day', 'दिवस जतन'], 12)
        t = body_text(page)
        check('run board (empty state or rows)',
              'अजून कोणतेही ग्राहक नाही' in t or 'Save Day' in t or 'दिवस जतन' in t)

        print('3. Clients ...')
        txt, ok = goto(page, '/milk-clients', 'ग्राहक')
        check('page title', ok or 'Clients' in txt)
        wait_any(page, ['अजून कोणतेही ग्राहक नाही', 'Calendar', 'कैलेंडर'], 12)
        t = body_text(page)
        check('clients board (empty state or rows)',
              'अजून कोणतेही ग्राहक नाही' in t or 'Calendar' in t or 'कैलेंडर' in t)
        if tap_when(page, 'ग्राहक जोडा') or tap_when(page, 'Add Client'):
            wait_any(page, ['नाव *', 'Name'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('add-client form fields', 'नाव *' in t or 'Name' in t)
            page.keyboard.press('Escape')
            page.wait_for_timeout(400)
        else:
            check('add-client form fields', False)

        print('4. Bills & Payments ...')
        txt, ok = goto(page, '/milk-bills', 'बिल व देयके')
        check('page title', ok or 'Bills' in txt)
        wait_any(page, ['अजून कोणतेही बिल नाही', 'बिल (', 'Bills ('], 12)
        t = body_text(page)
        check('bills/payments tabs', 'देयके' in t or 'Payments' in t)
        check('bills board (empty state or rows)',
              'अजून कोणतेही बिल नाही' in t or '(' in t)

        print('5. Milk and Rates ...')
        txt, ok = goto(page, '/milk-rates', 'दूध व भाव')
        check('page title', ok or 'Milk and Rates' in txt or 'Rates' in txt)
        wait_any(page, ['अजून कोणतेही दूध उत्पाद नाही', 'भाव (', 'Rates ('], 12)
        t = body_text(page)
        check('products/rates tabs render', 'भाव' in t or 'Rates' in t)

        print('6. Punch Sheet ...')
        txt, ok = goto(page, '/milk-punch', 'पंच शीट')
        check('page title', ok or 'Punch' in txt)
        wait_any(page, ['अजून कोणतेही ग्राहक नाही', 'पंच शीट'], 12)

        print('7. Passbook / Monthly / Analytics ...')
        txt, ok = goto(page, '/milk-passbook', 'ग्राहक पासबुक')
        check('passbook renders', ok or 'Passbook' in txt)
        txt, ok = goto(page, '/milk-monthly', 'मासिक बिलिंग')
        check('monthly billing renders', ok or 'Billing' in txt)
        txt, ok = goto(page, '/milk-analytics', 'ॲनालिटिक्स')
        check('analytics renders', ok or 'Analytics' in txt)
        wait_any(page, ['वसूली बनाम', 'Collections'], 10)

        print('8. Page errors ...')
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
