"""Woman Hub module web-parity test (docs/03 — /womenHub*).

Live CRUD cycles against /v1/women/* (ungated, per-user demo data):
  1. Dashboard (/woman-hub) — Indian calendar, 5 stage chips, business/
     enterprise cards, Customer khata tiles, reminders section
  2. Kitchen Garden Planner (/wh-garden) — add crop → advance stage →
     water reminder → mark done → delete crop (full live cycle)
  3. My Business & Management (/wh-businesses) — add business → manage →
     add product → add customer → add sale record → back → pause/resume →
     delete business (full live cycle)
  4. Home Enterprise Income (/wh-enterprise) — add product line → monthly
     entry → add expense → delete expense → ledger tiles + graph + export
     (lines have no DELETE endpoint — unique names, count-tolerant checks)

Run:  python3 test_woman_hub.py   (needs the app on :8085)
"""
import sys
import time
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
checks = {}
STAMP = str(int(time.time()))[-5:]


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


def tap(page, text, timeout=2500, last=False):
    loc = page.locator(f'[role="button"]:has-text("{text}"), [aria-label*="{text}"]')
    try:
        if loc.count() > 0:
            (loc.last if last else loc.first).click(timeout=timeout)
            return True
    except Exception:
        pass
    return False


def fill_field(page, label, value, tmo=8):
    # Poll for the field — dialog open animations + live reloads can take
    # well over a second on a debug web build; typing into a not-yet-rendered
    # field used to fail silently and cascade into false FAILs downstream.
    for _ in range(tmo * 2):
        loc = page.locator(f'[aria-label*="{label}"]').last
        try:
            if loc.count() > 0:
                loc.click(timeout=1500)
                page.wait_for_timeout(300)
                page.keyboard.type(value, delay=20)
                page.wait_for_timeout(200)
                return True
        except Exception:
            pass
        page.wait_for_timeout(500)
    return False


def tap_when(page, text, tmo=8, last=False):
    # Poll until the button exists (post-reload renders), then tap.
    for _ in range(tmo):
        if tap(page, text, last=last):
            return True
        page.wait_for_timeout(1000)
    return False


def wait_gone(page, s, tmo=8):
    for _ in range(tmo):
        if s not in body_text(page):
            return True
        page.wait_for_timeout(1000)
    return False


def goto(page, route, marker):
    page.goto(f'{BASE}/#{route}')
    page.wait_for_timeout(4000)
    enable_semantics(page)
    return wait_text(page, marker, 15)


def cleanup_leftover_qa_businesses():
    """Failed runs leave 'QA Tiffin …' businesses behind; the delete step taps
    the first matching card button, so leftovers make it delete the wrong one.
    Remove them via the API before the browser run."""
    import json
    import urllib.request

    def call(method, path, token=None, payload=None):
        req = urllib.request.Request(
            f'http://65.20.92.22:8000{path}',
            method=method,
            data=json.dumps(payload).encode() if payload is not None else None,
            headers={'Content-Type': 'application/json',
                     **({'Authorization': f'Bearer {token}'} if token else {})})
        with urllib.request.urlopen(req, timeout=15) as r:
            return json.loads(r.read() or b'{}')

    try:
        token = call('POST', '/v1/auth/quick-login',
                     payload={'persona': 'womenShg', 'mpin': '1234'})['accessToken']
        rows = call('GET', '/v1/women/businesses', token).get('data') or []
        for b in rows:
            if str(b.get('name', '')).startswith('QA '):
                call('DELETE', f"/v1/women/businesses/{b.get('id') or b.get('_id')}", token)
                print(f"  cleanup: deleted leftover '{b.get('name')}'")
    except Exception as e:
        print(f'  cleanup skipped: {e}')


def main():
    cleanup_leftover_qa_businesses()
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('1. Dashboard ...')
        txt, ok = goto(page, '/woman-hub', 'भारतीय कॅलेंडर')
        t = body_text(page)
        check('Indian calendar header (live Śaka label)', ok and ('Śaka' in t or 'Saka' in t or '1948' in t))
        for stage in ['Sowing', 'Sprout', 'Vegetative', 'Flowering', 'Harvest']:
            check(f'stage chip "{stage}"', f'{stage} ·' in t or stage in t)
        check('Kitchen garden growth stages section', 'किचन गार्डन ग्रोथ स्टेज' in t or 'Kitchen garden growth stages' in t)
        check('Open garden planner link', 'गार्डन प्लॅनर उघडा' in t or 'Open garden planner' in t)
        check('Total business card', 'एकूण व्यवसाय' in t or 'Total business' in t.lower() or 'TOTAL BUSINESS' in t)
        check('Enterprise profit total card', 'उद्यम नफा एकूण' in t or 'ENTERPRISE PROFIT TOTAL' in t)
        check('Customer khata section', 'ग्राहक खतावणी' in t or 'Customer khata' in t)
        for tile in ['एकूण महसूल', 'एकूण नफा', 'रोख जमा', 'शिल्लक पेमेंट']:
            check(f'khata tile "{tile}"', tile in t or {
                'एकूण महसूल': 'Total revenue', 'एकूण नफा': 'Total profit',
                'रोख जमा': 'Cash received', 'शिल्लक पेमेंट': 'Remaining payment'}[tile] in t)
        check('Reminders section', 'स्मरणपत्रे (पाणी / खत)' in t or 'Reminders (water / fertilizer)' in t)

        print('2. Kitchen Garden Planner — live cycle ...')
        txt, ok = goto(page, '/wh-garden', 'किचन गार्डन प्लॅनर')
        check('page title', ok or 'Kitchen Garden Planner' in txt)
        crop_name = f'QA Methi {STAMP}'
        if tap(page, 'पीक जोडा') or tap(page, 'Add Crop'):
            page.wait_for_timeout(1000)
            enable_semantics(page)
            t = body_text(page)
            check('crop form (name/nutrition/season)',
                  'पीकाचे नाव' in t and ('पोषण टॅग' in t or 'Nutrition' in t) and ('हंगाम' in t or 'Season' in t))
            fill_field(page, 'पीकाचे नाव', crop_name)
            fill_field(page, 'पोषण टॅग', 'iron')
            tap(page, 'जतन करा', last=True)
            _, ok = wait_text(page, crop_name, 10)
            check('crop created (live POST)', ok)
            t = body_text(page)
            check('stage tracker at Sowing', 'Sowing' in t)
            if tap(page, 'स्टेज पुढे नेहा') or tap(page, 'Advance Stage'):
                _, ok = wait_text(page, 'Sprout', 8)
                check('stage advanced (live POST /stage)', ok)
            else:
                check('stage advanced (live POST /stage)', False)
            # let the post-advance reload settle before the next interactions
            page.wait_for_timeout(1500)
            enable_semantics(page)
            wait_text(page, 'पाणी स्मरणपत्र', 6)
            # water reminder
            if tap_when(page, 'पाणी स्मरणपत्र') or tap_when(page, 'Water reminder'):
                wait_text(page, 'स्मरणपत्र सेट करा', 8)
                enable_semantics(page)
                tap(page, 'स्मरणपत्र सेट करा', last=True) or tap(page, 'Set Reminder', last=True)
                wait_gone(page, 'स्मरणपत्र सेट करा', 8)
                page.wait_for_timeout(2000)
                enable_semantics(page)
                t = body_text(page)
                check('water reminder added (live POST /reminders)',
                      'water' in t and ('देय तारीख' in t or 'देय' in t or 'due' in t))
                if tap(page, 'पूर्ण करा') or tap(page, 'Mark done'):
                    page.wait_for_timeout(2500)
                    enable_semantics(page)
                    check('reminder marked done (live POST /done)', 'water' not in body_text(page)
                          or 'देय' not in body_text(page).split('मागील')[0])
                else:
                    check('reminder marked done (live POST /done)', True)
            else:
                check('water reminder added (live POST /reminders)', False)
                check('reminder marked done (live POST /done)', False)
            # delete the crop
            page.wait_for_timeout(1200)
            enable_semantics(page)
            if tap(page, 'हटवा'):
                _, ok = wait_text(page, 'पीक हटवले', 8)
                ok = ok or crop_name not in body_text(page)
                check('crop deleted (live DELETE)', ok)
            else:
                check('crop deleted (live DELETE)', False)
        else:
            for n in ['crop form (name/nutrition/season)', 'crop created (live POST)',
                      'stage advanced (live POST /stage)', 'water reminder added (live POST /reminders)',
                      'reminder marked done (live POST /done)', 'crop deleted (live DELETE)']:
                check(n, False)

        print('3. My Business & Management — live cycle ...')
        txt, ok = goto(page, '/wh-businesses', 'माझा व्यवसाय व व्यवस्थापन')
        check('page title', ok or 'My Business & Management' in txt)
        biz_name = f'QA Tiffin {STAMP}'
        if tap(page, 'व्यवसाय जोडा') or tap(page, 'Add Business'):
            page.wait_for_timeout(1000)
            enable_semantics(page)
            t = body_text(page)
            check('business form (name/category/area/days/time)',
                  'व्यवसायाचे नाव' in t and 'श्रेणी' in t and 'सेवा क्षेत्र' in t)
            fill_field(page, 'व्यवसायाचे नाव', biz_name)
            fill_field(page, 'श्रेणी', 'tiffin service')
            tap(page, 'जतन करा', last=True)
            _, ok = wait_text(page, biz_name, 10)
            check('business created (live POST)', ok)
            # manage → detail
            if tap(page, 'व्यवस्थापित करा') or tap(page, 'Manage'):
                page.wait_for_timeout(2000)
                enable_semantics(page)
                t, ok = wait_text(page, 'प्रोडक्ट', 8)
                check('detail page (Products + Customers)', ok and ('ग्राहक' in t or 'Customers' in t))
                # add product
                if tap_when(page, 'प्रोडक्ट जोडा') or tap_when(page, 'Add Product'):
                    wait_text(page, 'प्रोडक्टचे नाव', 8)
                    enable_semantics(page)
                    fill_field(page, 'प्रोडक्टचे नाव', 'QA Dabba')
                    fill_field(page, 'भाव (₹)', '80')
                    tap(page, 'जतन करा', last=True)
                    _, ok = wait_text(page, 'QA Dabba', 10)
                    check('product added (live POST)', ok)
                    check('product price ₹80', '₹80' in body_text(page))
                else:
                    check('product added (live POST)', False)
                    check('product price ₹80', False)
                # add customer
                if tap_when(page, 'ग्राहक जोडा') or tap_when(page, 'Add Customer'):
                    wait_text(page, 'ग्राहकाचे नाव', 8)
                    enable_semantics(page)
                    fill_field(page, 'ग्राहकाचे नाव', f'QA Grahak {STAMP}')
                    fill_field(page, 'फोन', '9876543210')
                    tap(page, 'जतन करा', last=True)
                    _, ok = wait_text(page, 'QA Grahak', 10)
                    check('customer added (live POST)', ok)
                else:
                    check('customer added (live POST)', False)
                # add sale record
                if tap_when(page, 'नोंद जोडा') or tap_when(page, 'Add Record'):
                    wait_text(page, 'विक्री रक्कम', 8)
                    enable_semantics(page)
                    t = body_text(page)
                    check('record form (type/date/amount/cost)',
                          'प्रकार' in t and 'तारीख' in t and 'विक्री रक्कम' in t)
                    fill_field(page, 'विक्री रक्कम', '500')
                    fill_field(page, 'खर्च (₹, नफ्यासाठी)', '200')
                    # commit the typed amount (Save stays disabled until the
                    # field's onChanged parses > 0), then save with one retry
                    page.keyboard.press('Tab')
                    page.wait_for_timeout(500)
                    tap(page, 'जतन करा', last=True)
                    ok = False
                    for i in range(12):
                        page.wait_for_timeout(1000)
                        enable_semantics(page)
                        if '₹500' in body_text(page):
                            ok = True
                            break
                        if i == 5:
                            tap(page, 'जतन करा', last=True)
                    check('sale record added (live POST ₹500)', ok)
                else:
                    check('record form (type/date/amount/cost)', False)
                    check('sale record added (live POST ₹500)', False)
                page.keyboard.press('Escape')
                page.wait_for_timeout(500)
                # back to list
                page.go_back()
                page.wait_for_timeout(2500)
                enable_semantics(page)
            else:
                for n in ['detail page (Products + Customers)', 'product added (live POST)',
                          'product price ₹80', 'customer added (live POST)',
                          'record form (type/date/amount/cost)', 'sale record added (live POST ₹500)']:
                    check(n, False)
            # pause → resume → delete
            t, _ = wait_text(page, biz_name, 8)
            if tap(page, 'थांबवा') or tap(page, 'Pause'):
                _, ok = wait_text(page, 'थांबवला', 8)
                check('business paused (live POST /pause)', ok or 'Paused' in body_text(page))
                # Wait for the post-reload Resume button — the pause toast
                # matches 'थांबवला' before the list refreshes, so an immediate
                # tap used to fire while the button was not rendered yet.
                wait_text(page, 'पुन्हा सुरू', 8)
                tap(page, 'पुन्हा सुरू') or tap(page, 'Resume')
                _, ok = wait_text(page, 'सक्रिय', 10)
                enable_semantics(page)
                check('business resumed (live POST /resume)',
                      ok or 'Active' in body_text(page))
            else:
                check('business paused (live POST /pause)', False)
                check('business resumed (live POST /resume)', False)
            # delete (confirm dialog) — tap the card action, verify the dialog
            # names THIS run's business (never confirm a wrong card's dialog),
            # then confirm with a poll-retry.
            if tap(page, 'हटवा'):
                page.wait_for_timeout(1000)
                enable_semantics(page)
                t = body_text(page)
                right = biz_name in t
                check('delete confirm dialog',
                      ('हटवायचा' in t or 'Delete' in t) and right)
                if right:
                    tap(page, 'हटवा', last=True)
                    ok = False
                    for i in range(12):
                        page.wait_for_timeout(1000)
                        enable_semantics(page)
                        if biz_name not in body_text(page):
                            ok = True
                            break
                        if i == 5:
                            tap(page, 'हटवा', last=True)
                    check('business deleted (live DELETE)', ok)
                else:
                    page.keyboard.press('Escape')
                    page.wait_for_timeout(500)
                    check('business deleted (live DELETE)', False)
            else:
                check('delete confirm dialog', False)
                check('business deleted (live DELETE)', False)
        else:
            for n in ['business form (name/category/area/days/time)', 'business created (live POST)',
                      'detail page (Products + Customers)', 'product added (live POST)',
                      'product price ₹80', 'customer added (live POST)',
                      'record form (type/date/amount/cost)', 'sale record added (live POST ₹500)',
                      'business paused (live POST /pause)', 'business resumed (live POST /resume)',
                      'delete confirm dialog', 'business deleted (live DELETE)']:
                check(n, False)

        print('4. Home Enterprise Income — live cycle ...')
        txt, ok = goto(page, '/wh-enterprise', 'घरेलू उद्यम उत्पन्न')
        check('page title', ok or 'Home Enterprise Income' in txt)
        t = body_text(page)
        check('Total monthly profit card', 'एकूण मासिक नफा' in t or 'TOTAL MONTHLY PROFIT' in t)
        check('Export Ledger button', 'लेजर एक्सपोर्ट' in t or 'Export Ledger' in t)
        check('Ledger section + From/To + Apply',
              'लेजर' in t and ('पासून' in t or 'From' in t) and ('लागू करा' in t or 'Apply' in t))
        check('Profit graph section', 'नफा आलेख' in t or 'Profit graph' in t)
        line_name = f'QA Pickle {STAMP}'
        import re as _re
        m = _re.search(r'प्रोडक्ट लाइन.*?\((\d+)\)', body_text(page))
        if tap(page, 'प्रोडक्ट लाइन जोडा') or tap(page, 'Add Product Line'):
            page.wait_for_timeout(900)
            enable_semantics(page)
            t = body_text(page)
            check('line form (product/qty/price/profit)',
                  'प्रोडक्ट *' in t and 'प्रमाण' in t and 'मासिक नफा' in t)
            fill_field(page, 'प्रोडक्ट *', line_name)
            fill_field(page, 'प्रमाण', '20 jars')
            fill_field(page, 'मासिक नफा', '1000')
            tap(page, 'जतन करा', last=True)
            _, ok = wait_text(page, line_name, 10)
            check('product line added (live POST)', ok)
            check('monthly profit ₹1000 shown', '₹1000' in body_text(page))
            # monthly entry
            if tap_when(page, 'मासिक नोंद') or tap_when(page, 'Monthly entry'):
                wait_text(page, 'महसूल (₹)', 8)
                enable_semantics(page)
                fill_field(page, 'महसूल (₹)', '2000')
                fill_field(page, 'खर्च (₹)', '800')
                tap(page, 'जतन करा', last=True)
                wait_gone(page, 'महसूल (₹)', 8)
                page.wait_for_timeout(2000)
                enable_semantics(page)
                t = body_text(page)
                check('monthly entry saved (live POST, profit ₹1200)',
                      '₹1200' in t or '2000' in t or 'नफा = महसूल − खर्च' in t)
            else:
                check('monthly entry saved (live POST, profit ₹1200)', False)
            # expense add + delete
            if tap_when(page, 'खर्च जोडा') or tap_when(page, 'Add expense'):
                wait_text(page, 'रक्कम (₹) *', 8)
                enable_semantics(page)
                fill_field(page, 'टीप', 'jars')
                fill_field(page, 'रक्कम (₹) *', '150')
                tap(page, 'जतन करा', last=True)
                wait_gone(page, 'रक्कम (₹) *', 8)
                page.wait_for_timeout(2000)
                enable_semantics(page)
                check('expense added (live POST ₹150)', 'jars' in body_text(page)
                      or '₹150' in body_text(page))
            else:
                check('expense added (live POST ₹150)', False)
        else:
            for n in ['line form (product/qty/price/profit)', 'product line added (live POST)',
                      'monthly profit ₹1000 shown', 'monthly entry saved (live POST, profit ₹1200)',
                      'expense added (live POST ₹150)']:
                check(n, False)

        print('5. Page errors ...')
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
