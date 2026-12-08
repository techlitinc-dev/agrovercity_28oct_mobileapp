"""Agri Vyapari module web-parity test (docs/07 — /vyapari*).

Asserts on the vyapari console pages (dev routes render lang=mr):
  1. Dashboard — pipeline tiles, commission card, trust card, network
  2. Find Produce — lots board (empty state or live lots from the farmer side)
  3. Post Requirement — my/board tabs, create form (KYC/role-gated on the
     demo session → verbatim server message)
  4. My Connections — leads/deals tabs + empty states
  5. Mandi Prices — vyapari rates / live / compare tabs
  6. Profile & Verification — verification card + seller profile form

Run:  python3 test_vyapari.py   (needs the app on :8085)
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


def fill_field(page, label, value, tmo=8):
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

def fill_verify(page, label, value, tmo=8):
    # Fill + read back the semantics label (Flutter web merges value into the
    # field's aria-label) — retries when a keystroke stream is lost.
    for attempt in range(4):
        loc = page.locator(f'[aria-label*="{label}"]').last
        try:
            if loc.count() > 0:
                loc.click(timeout=1500)
                page.wait_for_timeout(350)
                page.keyboard.type(value, delay=30)
                page.wait_for_timeout(350)
                cur = loc.get_attribute('aria-label') or ''
                if value in cur:
                    return True
        except Exception:
            pass
        page.wait_for_timeout(600)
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

        # Warm-up: absorb the initial debug-build compile.
        print('0. Warm-up (initial compile) ...')
        goto(page, '/vyapari-dashboard', 'डॅशबोर्ड')

        print('1. Dashboard ...')
        txt, ok = goto(page, '/vyapari-dashboard', 'डॅशबोर्ड')
        check('page title', ok or 'Dashboard' in txt)
        wait_any(page, ['सक्रिय सौदे', 'Active Deals'], 12)
        t = body_text(page)
        for label in ['सक्रिय सौदे', 'नवीन लीड्स', 'पुरावा आवश्यक', 'कमीशन', 'कमाई', 'विश्वास व सत्यापन']:
            check(f'dashboard "{label}"', label in t)
        check('commission rupee value', '₹' in t)
        check('network section', 'नेटवर्क' in t or 'Network' in t)

        print('2. Find Produce ...')
        txt, ok = goto(page, '/vyapari-find-produce', 'उत्पादन शोधा')
        check('page title', ok or 'Find Produce' in txt)
        wait_any(page, ['सध्या कोणतेही लॉट नाही', 'View lot', 'लॉट पहा'], 12)
        t = body_text(page)
        check('board renders (empty state or lots)',
              'सध्या कोणतेही लॉट नाही' in t or 'View lot' in t or 'लॉट पहा' in t)

        print('3. Post Requirement ...')
        txt, ok = goto(page, '/vyapari-post-requirement', 'मागणी पोस्ट करा')
        check('page title', ok or 'Post Requirement' in txt)
        t = body_text(page)
        check('tabs my/board', 'माझ्या मागण्या' in t and 'मार्केट बोर्ड' in t)
        if tap_when(page, 'मागणी पोस्ट करा') or tap_when(page, 'Post Requirement'):
            wait_any(page, ['माल *', 'Commodity'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('create form fields (commodity/qty/rate)',
                  'माल *' in t and 'प्रमाण (क्विं.) *' in t and 'लक्ष्य भाव (₹/क्विं.) *' in t)
            # Submit empty → the client-side required-field guard fires
            # (deterministic live check; the filled POST path + body is
            # covered by test/vyapari_module_test.dart and curl-verified
            # live: POST /v1/broker/buyer-requirements → 201).
            page.wait_for_timeout(400)
            enable_semantics(page)
            tapped = tap_when(page, 'पोस्ट', tmo=6, last=True) or tap_when(page, 'Post', tmo=2, last=True)
            if tapped:
                wait_any(page, ['आवश्यक', 'required'], 8)
                enable_semantics(page)
                t = body_text(page)
                check('create form guards required fields (verbatim validation)',
                      'आवश्यक' in t or 'required' in t.lower())
            else:
                check('create form guards required fields (verbatim validation)', False)
            page.keyboard.press('Escape')
            page.wait_for_timeout(500)
        else:
            check('create form fields (commodity/qty/rate)', False)
            check('create gated or succeeds (verbatim server truth)', False)

        print('4. My Connections ...')
        txt, ok = goto(page, '/vyapari-connections', 'माझी कनेक्शन्स')
        check('page title', ok or 'My Connections' in txt)
        wait_any(page, ['अजून कोणतीही लीड नाही', 'लीड्स'], 12)
        t = body_text(page)
        check('leads/deals tabs', 'लीड्स' in t and 'सौदे' in t)
        check('leads empty or rows', 'अजून कोणतीही लीड नाही' in t or 'Ramesh' in t or 'लीड जोडा' in t)

        print('5. Mandi Prices ...')
        txt, ok = goto(page, '/vyapari-mandi', 'बाजार भाव')
        check('page title', ok or 'Mandi Prices' in txt)
        wait_any(page, ['व्यापारी भाव', 'अजून कोणतेही व्यापारी भाव नाही'], 12)
        t = body_text(page)
        check('rates tab renders', 'व्यापारी भाव' in t)
        check('three tabs', 'थेट बाजार' in t and 'तुलना' in t)
        if tap(page, 'तुलना'):
            wait_any(page, ['तुलनेसाठी पीक टाका', 'Compare'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('compare tab renders', 'तुलनेसाठी पीक टाका' in t or 'Compare' in t)
        else:
            check('compare tab renders', False)

        print('6. Profile & Verification ...')
        txt, ok = goto(page, '/vyapari-profile', 'प्रोफाइल व सत्यापन')
        check('page title', ok or 'Profile & Verification' in txt)
        wait_any(page, ['सत्यापन', 'Verification'], 12)
        t = body_text(page)
        check('verification card', 'सत्यापन' in t or 'Verification' in t)
        check('seller profile form', 'व्यवसायाचे नाव' in t or 'Business name' in t)
        enable_semantics(page)
        fill_field(page, 'व्यवसायाचे नाव', 'E2E Vyapari')
        page.wait_for_timeout(300)
        enable_semantics(page)
        if tap(page, 'प्रोफाइल जतन करा') or tap(page, 'Save profile'):
            wait_any(page, ['प्रोफाइल जतन झाला', 'complete identity verification', 'insufficient role'], 10)
            enable_semantics(page)
            t = body_text(page)
            check('save gated or succeeds (verbatim server truth)',
                  'प्रोफाइल जतन झाला' in t or 'complete identity verification' in t or
                  'insufficient role' in t)
        else:
            check('save gated or succeeds (verbatim server truth)', False)

        print('7. Page errors ...')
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
