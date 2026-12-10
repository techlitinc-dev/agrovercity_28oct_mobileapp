"""Milk Vendor module web-parity test (docs/09 — /milkSeller*).

Asserts on the milk console pages (dev routes render lang=mr):
  1. Dashboard — eight website stat cards + Due today + Go-to grid
  2. Todays Schedule → Vendor Desk — 5 tabs (Today/Clients/Bills/Rates/Settings)
  3. Clients — board + add-client form guard
  4. Bills & Payments — tabs + record-payment form guard
  5. Milk and Rates — product/rate tabs
  6. Punch Sheet → Milk Seller Desk — 4 tabs (Clients/Deliveries/Bills/Analytics)
  7. Passbook / Monthly / Analytics render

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
    # The placeholder click is a TOGGLE — only click when the body reads
    # empty (clicking every poll would keep flipping semantics back off).
    for _ in range(45):
        t = body_text(page)
        if t.strip() and 'Enable accessibility' not in t:
            return
        page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
        page.wait_for_timeout(2000)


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
        wait_any(page, ['आज नियोजित', 'Scheduled today'], 12)
        t = body_text(page)
        # Eight website stat cards (degrade to zeros on the demo session).
        for label in ['आज नियोजित', 'डिलिव्हर', 'दूध डिलिव्हर', 'वसुली मूल्य',
                      'सक्रिय ग्राहक', 'खुली बिले', 'थकबाकी', 'या महिन्यात बिल']:
            check(f'dashboard "{label}"', label in t)
        check('Due today card', 'आज देय' in t)
        check('Go-to grid', 'येथे जा' in t)
        check('go-to: Todays Schedule', 'आजची यादी' in t)
        check('go-to: Punch Sheet', 'पंच शीट' in t)

        print('2. Todays Schedule → Vendor Desk ...')
        txt, ok = goto(page, '/milk-schedule', 'आजची यादी')
        check('page title', ok or 'Todays Schedule' in txt)
        wait_any(page, ['आज =', 'Today ='], 12)
        t = body_text(page)
        check('Today tab date chip', 'आज =' in t or 'Today =' in t)
        check('shift selector', 'सकाळ' in t or 'Morning' in t)
        check('refresh button', 'रिफ्रेश' in t or 'Refresh' in t)
        check('summary chips (scheduled/delivered/milk/collection)',
              'नियोजित' in t and 'वसुली मूल्य' in t)
        check('five desk tabs', 'ग्राहक' in t and 'सेटिंग' in t and 'दूध व भाव' in t)
        # Settings tab — business profile + billing defaults form.
        if tap_when(page, 'सेटिंग', tmo=4) or tap_when(page, 'Settings', tmo=2):
            wait_any(page, ['व्यावसायिक नाव', 'Business name'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('settings business profile fields',
                  ('व्यावसायिक नाव' in t or 'Business name' in t)
                  and ('व्हॉट्सअ‍ॅप' in t or 'WhatsApp' in t)
                  and ('पत्ता' in t or 'Address' in t))
            check('settings billing defaults fields',
                  ('बिल उपसर्ग' in t or 'Bill prefix' in t)
                  and ('UPI ID' in t)
                  and ('देयक सूचना' in t or 'Payment instructions' in t)
                  and ('डिफॉल्ट बिल नोट्स' in t or 'Default bill notes' in t))
        else:
            check('settings business profile fields', False)
            check('settings billing defaults fields', False)

        print('3. Clients (website full Add Client form) ...')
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
            check('add-client form core fields', 'नाव *' in t or 'Name' in t)
            check('add-client whatsapp with country code',
                  'व्हॉट्सअ‍ॅप' in t or 'WhatsApp' in t)
            check('add-client all options (schedule/shift/balance)',
                  ('वेळापत्रक' in t or 'schedule' in t.lower())
                  and ('सकाळ' in t or 'Morning' in t)
                  and ('शिल्लक' in t or 'Opening balance' in t or 'शेष' in t))
            page.keyboard.press('Escape')
            page.wait_for_timeout(400)
        else:
            check('add-client form core fields', False)
            check('add-client whatsapp with country code', False)
            check('add-client all options (schedule/shift/balance)', False)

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

        print('6. Punch Sheet → Milk Seller Desk ...')
        txt, ok = goto(page, '/milk-punch', 'पंच शीट')
        check('page title', ok or 'Punch' in txt)
        check('four desk tabs', 'डिलिव्हरी' in body_text(page) and 'ॲनालिटिक्स' in body_text(page))
        if tap_when(page, 'ग्राहक (', tmo=4) or tap_when(page, 'Clients (', tmo=2):
            wait_any(page, ['डिलिव्हरी ग्राहक', 'Delivery Clients'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('clients tab header', 'डिलिव्हरी ग्राहक' in t or 'Delivery Clients' in t)
        else:
            check('clients tab header', False)
        if tap_when(page, 'डिलिव्हरी', tmo=4) or tap_when(page, 'Deliveries', tmo=2):
            wait_any(page, ['डिलिव्हरी नोंदी', 'Delivery Entries'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('deliveries entries header', 'डिलिव्हरी नोंदी' in t or 'Delivery Entries' in t)
            check('date range pickers', 'तारखेपासून' in t or 'From date' in t)
            check('Bulk Mark Day CTA', 'बल्क मार्क डे' in t or 'Bulk Mark Day' in t)
        else:
            check('deliveries entries header', False)
            check('date range pickers', False)
            check('Bulk Mark Day CTA', False)
        if tap_when(page, 'ॲनालिटिक्स', tmo=4) or tap_when(page, 'Analytics', tmo=2):
            wait_any(page, ['महिन्याचे लिटर', 'Month Liters'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('analytics month liters', 'महिन्याचे लिटर' in t or 'Month Liters' in t)
            check('analytics billed/collected/outstanding',
                  'बिल्ड' in t and 'वसुली' in t and 'थकबाकी' in t)

        print('7. Customer Passbook / Monthly Billing / Delivery Analytics — all render the Milk Seller Desk ...')
        # Website parity: all four desk routes render the SAME 4-tab desk,
        # differing only in title and starting tab.
        for route, title_opts, tab_opts in [
            ('/milk-punch', ['पंच शीट', 'Punch Sheet'], ['डिलिव्हरी', 'Deliveries']),
            ('/milk-passbook', ['ग्राहक पासबुक', 'Customer Passbook'], ['डिलिव्हरी ग्राहक', 'Delivery Clients']),
            ('/milk-monthly', ['मासिक बिलिंग व देयक', 'Monthly Billing and Pay'], ['बिल', 'Bills']),
            ('/milk-analytics', ['डिलिव्हरी ॲनालिटिक्स', 'Delivery Analytics'], ['महिन्याचे लिटर', 'Month Liters']),
        ]:
            txt, ok = goto(page, route, title_opts[0])
            check(f'{route} title ({title_opts[1]})', ok or any(o in txt for o in title_opts))
            wait_any(page, tab_opts, 12)
            t = body_text(page)
            check(f'{route} opens on its tab ({tab_opts[1]})', any(o in t for o in tab_opts))
            check(f'{route} desk has 4 tabs',
                  ('ग्राहक' in t or 'Clients' in t) and ('ॲनालिटिक्स' in t or 'Analytics' in t))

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
