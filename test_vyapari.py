"""Vyapari module web-parity test (docs/07 — /vyapari*).

Asserts on the vyapari console pages (dev routes render lang=mr):
  1. Dashboard — New Applications / Active Requirements stat cards +
     Recent Connections list (web /seller SellerHome parity; broker widgets
     removed 2026-12-14)
  2. Find Produce — crop chips (All + 8 crops + Other) & District / state
     filter (web /seller/lots parity)
  3. Post Requirement — my requirements list + the full "Post a Requirement"
     web form (KYC/role-gated on the demo session → verbatim server message)
  4. My Connections — leads/deals tabs + empty states
  5. Mandi Prices — vyapari rates / live / compare tabs
  (Profile & Verification removed 2026-12-10 — dropped from the web
  "Vyapari Trade" menu; the page, dev route and seller-profile API went
  with it.)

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
        wait_any(page, ['नवीन अर्ज', 'New Applications'], 12)
        t = body_text(page)
        for label in ['नवीन अर्ज', 'सक्रिय मागण्या', 'अलीकडचे संपर्क']:
            check(f'dashboard "{label}"', label in t)
        check('view-all link', 'सर्व पहा' in t or 'View All' in t)
        # Broker widgets from the old dashboard are gone (docs/07).
        for gone in ['सक्रिय सौदे', 'कमीशन', 'विश्वास व सत्यापन']:
            check(f'old widget removed "{gone}"', gone not in t)

        print('2. Find Produce ...')
        txt, ok = goto(page, '/vyapari-find-produce', 'उत्पादन शोधा')
        check('page title', ok or 'Find Produce' in txt)
        wait_any(page, ['सर्व', 'All'], 12)
        t = body_text(page)
        for chip in ['सर्व', 'Soybean', 'Onion', 'Wheat', 'Cotton', 'Maize', 'Tomato',
                     'Turmeric', 'Chilli', 'इतर']:
            check(f'crop chip "{chip}"', chip in t)
        check('district/state filter', 'जिल्हा / राज्य' in t or 'District / state' in t)
        check('board renders (empty state or lots)',
              'कोणतेही उत्पादन लॉट सापडले नाही' in t or 'View lot' in t or 'लॉट पहा' in t)

        print('3. Post Requirement ...')
        txt, ok = goto(page, '/vyapari-post-requirement', 'मागणी पोस्ट करा')
        check('page title', ok or 'Post Requirement' in txt)
        t = body_text(page)
        check('my requirements list or empty state',
              'उघड्या मागण्या' in t or 'कोणतीही मागणी पोस्ट नाही' in t)
        check('board tab removed', 'मार्केट बोर्ड' not in t)
        if tap_when(page, 'मागणी पोस्ट करा') or tap_when(page, 'Post Requirement'):
            wait_any(page, ['पीक *', 'Crop'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('form helper line',
                  'शेतकरी हे पाहतात' in t or 'delivery area' in t)
            for label in ['पीक *', 'प्रमाण (क्विं.) *', 'कमाल भाव (₹/क्विं.)', 'डिलिव्हरी / पिकअप भाग *',
                          'गुणवत्ता टीप / संदेश']:
                check(f'form field "{label}"', label in t)
            check('direct-settle footer', 'अ‍ॅडव्हान्स' in t or 'escrow' in t.lower())
            # Submit empty → the client-side required-field guard fires
            # (deterministic live check; the filled POST path + body is
            # covered by test/vyapari_module_test.dart against POST /v1/demands).
            page.wait_for_timeout(400)
            enable_semantics(page)
            tapped = tap_when(page, 'मागणी पोस्ट करा', tmo=6, last=True) or tap_when(page, 'Post Requirement', tmo=2, last=True)
            if tapped:
                wait_any(page, ['आवश्यक', 'required'], 8)
                enable_semantics(page)
                t = body_text(page)
                check('form guards required fields (verbatim validation)',
                      'आवश्यक' in t or 'required' in t.lower())
            else:
                check('form guards required fields (verbatim validation)', False)
            page.keyboard.press('Escape')
            page.wait_for_timeout(500)
        else:
            check('form helper line', False)
            for label in ['पीक *', 'प्रमाण (क्विं.) *', 'कमाल भाव (₹/क्विं.)', 'डिलिव्हरी / पिकअप भाग *',
                          'गुणवत्ता टीप / संदेश']:
                check(f'form field "{label}"', False)
            check('direct-settle footer', False)
            check('form guards required fields (verbatim validation)', False)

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
