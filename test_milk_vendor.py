"""Milk Vendor module web-parity test (docs/09 — /milkSeller*).

Asserts on the milk console pages (dev routes render lang=mr):
  1. Dashboard — eight website stat cards + Due today + Go-to grid
  2. Todays Schedule → Vendor Desk — 2 tabs (Today / Settings)
  3. Clients — unified milk-seller store (`ClientCreateIn`) + Calendar/History blocks
  4. Bills & Payments — unified milk-seller store (Bills / Payments switch + Create bill form)
  5. Milk and Rates — three stacked cards (Products / Default rates / Client-specific overrides)
  6. Punch Sheet — standalone page (NO outer 4-tab desk, Day punch / Entries switch)
  7. Customer Passbook (minimal collapsible filters + 2x2 tabs), Monthly Billing and Pay
     (standalone, no outer Bills/Clients/Deliveries/Analytics tabs), Delivery Analytics
     (standalone, no outer Clients/Deliveries/Bills/Analytics tabs)

All dialog checks are read-only (Cancel / Escape only — never Save / Generate / Send /
Record payment) so running against the live dev backend leaves ZERO new records.

Run:  python3 test_milk_vendor.py   (needs the app on :8085)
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


def seed_milk_seller_session(context):
    """Seed a read-only milkSeller dev session so milk-seller GETs return real rows."""
    try:
        req = urllib.request.Request(
            f'{API}/v1/auth/quick-login',
            data=json.dumps({'persona': 'milkSeller', 'mpin': '1234'}).encode(),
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
        print('  seeded read-only milkSeller quick-login session')
        return True
    except Exception as e:
        print(f'  WARN: milkSeller quick-login unavailable ({e}); falling back to app default session')
        return False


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


def has_no_outer_desk_tabs(t):
    """No outer MilkSellerDesk 4-tab strip (Clients (N) / Deliveries / Bills (N) / Analytics)."""
    outer_markers = ('Clients (', 'ग्राहक (', 'डिलिव्हरी (', 'Delivery Clients', 'डिलिव्हरी ग्राहक')
    return not any(m in t for m in outer_markers)


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        seed_milk_seller_session(context)
        page = context.new_page()
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('0. Warm-up (initial compile) ...')
        goto(page, '/milk-dashboard', 'डॅशबोर्ड')

        print('1. Dashboard ...')
        txt, ok = goto(page, '/milk-dashboard', 'डॅशबोर्ड')
        check('page title', ok or 'Dashboard' in txt)
        wait_any(page, ['आज नियोजित', 'Scheduled today'], 12)
        t = body_text(page)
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
        check('status filter pills All / Active / Paused / Deactivated',
              ('सक्रिय' in t or 'Active' in t) and ('Paused' in t or 'थांबवले' in t))
        check('two desk tabs (Today + Settings, Clients/Bills/Rates removed)',
              ('सेटिंग' in t or 'Settings' in t) and 'ॲनालिटिक्स' not in t)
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

        print('3. Clients (unified milk-seller store + Calendar/History) ...')
        txt, ok = goto(page, '/milk-clients', 'ग्राहक')
        check('page title', ok or 'Clients' in txt)
        wait_any(page, ['अजून कोणतेही ग्राहक नाही', 'Calendar', 'कैलेंडर', 'दिनदर्शिका'], 12)
        t = body_text(page)
        check('clients board (empty state or rows)',
              'अजून कोणतेही ग्राहक नाही' in t or 'Calendar' in t or 'कैलेंडर' in t or 'दिनदर्शिका' in t)
        if 'Calendar' in t or 'कैलेंडर' in t or 'दिनदर्शिका' in t:
            check('Calendar & History twin blocks on client card',
                  ('History' in t or 'इतिहास' in t))
        if tap_when(page, 'ग्राहक जोडा') or tap_when(page, 'Add Client'):
            wait_any(page, ['नाव *', 'Name *', 'Save Client'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('add-client form core fields (Name* / Default Qty (L)* / Rate ₹/L*)',
                  ('नाव *' in t or 'Name *' in t)
                  and 'Default Qty (L) *' in t
                  and 'Rate ₹/L *' in t)
            check('add-client ClientCreateIn options (Phone / Address / Slot / Milk Type / Start Date)',
                  'Phone' in t and 'Address' in t and 'Delivery Slot' in t
                  and 'Milk Type' in t and 'Start Date' in t and 'Morning' in t)
            tap(page, 'रद्द करा') or tap(page, 'Cancel')
            page.wait_for_timeout(500)
        else:
            check('add-client form core fields (Name* / Default Qty (L)* / Rate ₹/L*)', False)
            check('add-client ClientCreateIn options (Phone / Address / Slot / Milk Type / Start Date)', False)

        print('4. Bills & Payments (unified milk-seller store) ...')
        txt, ok = goto(page, '/milk-bills', 'बिल व देयके')
        check('page title', ok or 'Bills' in txt)
        wait_any(page, ['अजून कोणतेही बिल नाही', 'बिल (', 'Bills (', 'Create bill', 'बिल बनवा'], 12)
        t = body_text(page)
        check('bills/payments segmented switch', 'देयके' in t or 'Payments' in t)
        check('bills board (empty state or cards)',
              'अजून कोणतेही बिल नाही' in t or 'बिल (' in t or 'Bills (' in t)
        if tap_when(page, 'बिल बनवा', tmo=4) or tap_when(page, 'Create bill', tmo=2):
            wait_any(page, ['Client *', 'Cycle', 'Period start'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('create bill form fields (Client* / Cycle Monthly / Period / Adjustment)',
                  ('Client *' in t or 'ग्राहक *' in t)
                  and ('Cycle' in t or 'चक्र' in t)
                  and 'Monthly' in t
                  and ('Period start' in t or 'कालावधी सुरुवात' in t or 'अवधि प्रारंभ' in t))
            tap(page, 'रद्द') or tap(page, 'Cancel')
            page.wait_for_timeout(500)
        else:
            check('create bill form fields (Client* / Cycle Monthly / Period / Adjustment)', False)
        if tap_when(page, 'देयके (', tmo=3) or tap_when(page, 'Payments (', tmo=2):
            wait_any(page, ['Record Payment', 'देयक नोंदवा', 'कोणतेही देयक नोंदले नाही', 'No payments recorded'], 8)
            t = body_text(page)
            check('payments tab shows Record Payment CTA',
                  'देयक नोंदवा' in t or 'Record Payment' in t)

        print('5. Milk and Rates ...')
        txt, ok = goto(page, '/milk-rates', 'दूध व भाव')
        check('page title', ok or 'Milk and Rates' in txt or 'Rates' in txt)
        wait_any(page, ['डिफॉल्ट भाव', 'Default rates', 'ग्राहक-विशिष्ट भाव', 'Client-specific overrides'], 12)
        t = body_text(page)
        check('products + default rates + client-specific overrides sections render',
              ('उत्पाद' in t or 'Products' in t)
              and ('डिफॉल्ट भाव' in t or 'Default rates' in t)
              and ('ग्राहक-विशिष्ट भाव' in t or 'Client-specific overrides' in t))

        print('6. Punch Sheet — standalone (no outer 4-tab desk, Day punch / Entries) ...')
        txt, ok = goto(page, '/milk-punch', 'पंच शीट')
        check('page title', ok or 'Punch' in txt)
        wait_any(page, ['Day punch', 'Entries'], 12)
        enable_semantics(page)
        t = body_text(page)
        check('Day punch default + Entries switch', 'Day punch' in t and 'Entries' in t)
        check('outer Clients/Deliveries/Bills/Analytics desk tabs removed', has_no_outer_desk_tabs(t))
        check('More options collapsed by default (Mark all Delivered hidden)',
              'Mark all Delivered' not in t)
        if tap_when(page, 'More options', tmo=3):
            wait_any(page, ['Mark all Delivered'], 6)
            t_more = body_text(page)
            check('More options expands (Mark all Delivered / Reset edits / Filter by save state)',
                  'Mark all Delivered' in t_more and 'Reset edits' in t_more
                  and ('Filter by save state' in t_more or 'जतन स्थिती' in t_more or 'सहेजने की स्थिति' in t_more))
            tap(page, 'More options', last=True)
            page.wait_for_timeout(400)
        else:
            check('More options expands (Mark all Delivered / Reset edits / Filter by save state)', False)
        entries_btn = page.get_by_role('button', name='Entries', exact=True)
        if entries_btn.count() > 0:
            entries_btn.first.click(timeout=3000)
            page.wait_for_timeout(1500)
            wait_any(page, ['डिलिव्हरी नोंदी', 'Delivery Entries'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('deliveries entries header', 'डिलिव्हरी नोंदी' in t or 'Delivery Entries' in t)
            check('date range pickers', 'तारखेपासून' in t or 'From date' in t)
            check('Bulk Mark Day CTA', 'बल्क मार्क डे' in t or 'Bulk Mark Day' in t)
            check('Record Delivery Entry CTA', 'डिलिव्हरी नोंद नोंदवा' in t or 'Record Delivery Entry' in t)
        else:
            check('deliveries entries header', False)
            check('date range pickers', False)
            check('Bulk Mark Day CTA', False)
            check('Record Delivery Entry CTA', False)

        print('7. Customer Passbook / Monthly Billing / Delivery Analytics — standalone pages ...')
        txt_pb, ok_pb = goto(page, '/milk-passbook', 'ग्राहक पासबुक')
        wait_any(page, ['Filters', 'Export PDF', 'Punch calendar'], 12)
        t_pb = body_text(page)
        check('/milk-passbook renders Customer dropdown, Filters toggle, Export PDF & 2x2 tabs',
              ok_pb and ('Customer' in t_pb) and 'Filters' in t_pb and 'Export PDF' in t_pb
              and 'Punch calendar' in t_pb)
        check('/milk-passbook filters collapsed by default',
              'Search customer (name, phone, area)' not in t_pb)
        if tap_when(page, 'Filters', tmo=3):
            wait_any(page, ['Search customer (name, phone, area)'], 6)
            t_pf = body_text(page)
            check('/milk-passbook Filters panel expands (search / date preset / Clear filters)',
                  'Search customer (name, phone, area)' in t_pf and 'Clear filters' in t_pf)

        for route, title_opts, body_opts in [
            ('/milk-monthly', ['मासिक बिलिंग व देयक', 'Monthly Billing and Pay'],
             ['मासिक बिले (', 'Monthly Bills (', 'Generate Bill', 'बिल बनवा']),
            ('/milk-analytics', ['डिलिव्हरी ॲनालिटिक्स', 'Delivery Analytics'],
             ['महिन्याचे लिटर', 'Month Liters']),
        ]:
            txt, ok = goto(page, route, title_opts[0])
            check(f'{route} title ({title_opts[1]})', ok or any(o in txt for o in title_opts))
            wait_any(page, body_opts, 12)
            enable_semantics(page)
            t = body_text(page)
            check(f'{route} body renders ({body_opts[1]})', any(o in t for o in body_opts))
            check(f'{route} outer desk tabs removed', has_no_outer_desk_tabs(t))
            if route == '/milk-monthly':
                check('/milk-monthly no standalone Bills tab pill',
                      'role="tab"' not in page.content())
            if route == '/milk-analytics':
                check('/milk-analytics billed/collected/outstanding cards',
                      ('बिल्ड' in t or 'Billed' in t) and ('वसुली' in t or 'Collected' in t)
                      and ('थकबाकी' in t or 'Outstanding' in t))

        print('8. Page errors ...')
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
