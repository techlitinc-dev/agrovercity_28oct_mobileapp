"""Farm Landlord module web-parity test (docs/05 — /landlord*).

Asserts on the landlord console pages (dev routes render lang=mr):
  1. Dashboard — land summary tiles, profit dashboard card, dues degrade
  2. Post Land Request — listings board, new-listing form, live rent
     price-suggestion; create is KYC-gated server-side (demo landlord)
     → verbatim KYC message (same server truth as the farmer side, docs/02)
  3. Land Verification — listing picker (empty state on demo account),
     live 7/12 record search with real records
  4. Requirement Requests — tabs + verbatim empty states
  5. My Connections — leads by-status chips + empty state

Run:  python3 test_farm_landlord.py   (needs the app on :8085)
"""
import sys
import time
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
    # Poll until the button exists (post-reload renders), then tap.
    for _ in range(tmo):
        if tap(page, text, last=last):
            return True
        page.wait_for_timeout(1000)
    return False


def fill_field(page, label, value, tmo=8):
    # Poll for the field — dialog open animations + live reloads can take
    # well over a second on a debug web build.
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

        print('1. Dashboard ...')
        txt, ok = goto(page, '/landlord-dashboard', 'डॅशबोर्ड')
        check('page title', ok or 'Dashboard' in txt)
        # Title renders before data — wait for the summary section. The
        # first page of a fresh debug build can take a while to compile.
        wait_any(page, ['जमीन सारांश', 'LAND SUMMARY'], 25)
        t = body_text(page)
        for label in ['मालकी एकर', 'सक्रिय लीज', 'या महिन्यात थकबाकी भाडे',
                      'प्रलंबित विनंत्या', 'एकूण लिस्टिंग']:
            check(f'summary tile "{label}"', label in t)
        check('profit dashboard card', 'नफा डॅशबोर्ड' in t)
        check('profit income/expense/net values', 'उत्पन्न' in t and 'खर्च' in t and 'निव्वळ नफा' in t)
        check('analytics 402 degrades (no crash)', 'undef' not in t.lower())

        print('2. Post Land Request ...')
        txt, ok = goto(page, '/landlord-listings', 'जमीन विनंती')
        check('page title', ok or 'Post Land Request' in txt)
        wait_any(page, ['अजून लिस्टिंग नाहीत', 'नवीन लिस्टिंग'], 12)
        t = body_text(page)
        check('empty state', 'अजून लिस्टिंग नाहीत' in t or 'No listings yet' in t)
        check('new listing button', 'नवीन लिस्टिंग' in t or 'New Listing' in t)
        if tap_when(page, 'नवीन लिस्टिंग') or tap_when(page, 'New Listing'):
            wait_text(page, 'गाव *', 8)
            enable_semantics(page)
            t = body_text(page)
            check('form fields (village/district/acres/rent)',
                  'गाव *' in t and 'जिल्हा *' in t and 'क्षेत्र (एकर) *' in t and 'अपेक्षित भाडे' in t)
            fill_field(page, 'गाव *', 'Dindori')
            fill_field(page, 'क्षेत्र (एकर) *', '3')
            if tap(page, 'बाजार डेटामधून भाडे सुचवा') or tap(page, 'Suggest rent'):
                wait_any(page, ['सुचवलेले भाडे', 'पुरेसा लीज डेटा नाही',
                                'Suggested rent', 'Not enough leased-listing'], 10)
                enable_semantics(page)
                t = body_text(page)
                ok_sug = ('भाडे सुचवलेले' in t or 'Suggested rent' in t or
                          'पुरेसा लीज डेटा' in t or 'Not enough leased-listing' in t)
                check('price suggestion responds (live GET)', ok_sug)
            else:
                check('price suggestion responds (live GET)', False)
            fill_field(page, 'अपेक्षित भाडे', '45000')
            page.wait_for_timeout(400)
            enable_semantics(page)
            tapped = tap(page, 'लिस्टिंग पोस्ट करा') or tap(page, 'Post Listing')
            if not tapped:
                print('   DEBUG: save tap missed; buttons:', page.locator('[role="button"]').count())
            if tapped:
                wait_any(page, ['complete identity verification', 'insufficient role',
                                'यशस्वी'], 10)
                enable_semantics(page)
                t = body_text(page)
                if not ('complete identity verification' in t or 'insufficient role' in t):
                    print('   DEBUG post-save text tail:', t[-300:])
                # Real landlord accounts: KYC gate. Dev-route farmer session:
                # role gate. Both are verbatim server truths.
                check('create is gated (verbatim server message)',
                      'complete identity verification' in t or 'insufficient role' in t)
            else:
                check('create is gated (verbatim server message)', False)
            page.keyboard.press('Escape')
            page.wait_for_timeout(500)
        else:
            for n in ['form fields (village/district/acres/rent)',
                      'price suggestion responds (live GET)',
                      'create is gated (verbatim server message)']:
                check(n, False)

        print('3. Land Verification ...')
        txt, ok = goto(page, '/landlord-verification', 'पडताळणी')
        check('page title', ok or 'Land Verification' in txt)
        t = body_text(page)
        check('step 1 choose listing', 'Listing' in t or 'लिस्टिंग' in t)
        check('empty listing picker (demo account)', 'अजून लिस्टिंग नाहीत' in t or 'No listings yet' in t)
        filled = fill_field(page, 'गाट क्र', 'Pimpalgaon')
        if not filled:
            print('   DEBUG: record search fill failed')
        if filled and (tap(page, 'शोधा') or tap(page, 'Search')):
            wait_any(page, ['गाट', 'Gat'], 10)
            enable_semantics(page)
            t = body_text(page)
            if not (('गाट' in t or 'Gat' in t) and 'Pimpalgaon' in t):
                print('   DEBUG 7/12 text tail:', t[-300:])
            check('7/12 search returns real records', ('गाट' in t or 'Gat' in t) and 'Pimpalgaon' in t)
        else:
            check('7/12 search returns real records', False)

        print('4. Requirement Requests ...')
        txt, ok = goto(page, '/landlord-requests', 'मागणी विनंत्या')
        check('page title', ok or 'Requirement Requests' in txt)
        wait_any(page, ['लीज विनंत्या', 'लीज़ अनुरोध'], 12)
        t = body_text(page)
        check('lease requests tab + empty state',
              ('लीज विनंत्या' in t or 'लीज़ अनुरोध' in t) and
              ('अजून लीज विनंत्या नाहीत' in t or 'No lease requests yet' in t))
        if tap(page, 'शेतकरी मागण्या') or tap(page, 'Farmer Requirements'):
            wait_any(page, ['शेतकरी मागण्या (0)', 'सध्या शेतकरी मागण्या नाहीत'], 10)
            enable_semantics(page)
            t = body_text(page)
            check('requirements tab + empty state',
                  'शेतकरी मागण्या (0)' in t or 'सध्या शेतकरी मागण्या नाहीत' in t)
        else:
            check('requirements tab + empty state', False)

        print('5. My Connections ...')
        txt, ok = goto(page, '/landlord-connections', 'माझे संपर्क')
        check('page title', ok or 'My Connections' in txt)
        wait_any(page, ['स्थितीनुसार लीड्स'], 12)
        t = body_text(page)
        check('leads by-status chips', 'स्थितीनुसार लीड्स' in t and 'सर्व (0)' in t)
        check('empty connections state', 'येथे अजून संपर्क नाहीत' in t or 'No connections here yet' in t)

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
