"""My Connections web-parity test (docs/02 — /farmer/connections).

Verifies the app now uses the website's connection logic
(MyConnectionsView.tsx):
  1. A connection IS a lead — received + sent merged (no deals-based
     "Trade Partners" and no "Following" sections anymore)
  2. Farmer subtitle + KYC banner (demo farmer unverified)
  3. Web empty state verbatim
  4. Farm Land / जमीन भाडे section hidden when no land requests/responses
  5. Outcome modal labels are wired via lead cards (cards need live leads —
     skipped when the demo farmer has none)
  6. Refresh button present

Run:  python3 test_my_connections.py   (needs the app on :8085)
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


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('1. Open My Connections ...')
        page.goto(f'{BASE}/#/my-connections')
        page.wait_for_timeout(5000)
        enable_semantics(page)
        txt, _ = wait_text(page, 'संपर्क', 15)

        print('2. Header + subtitle (web verbatim) ...')
        check('page title (My Connections / माझे संपर्क)',
              'My Connections' in txt or 'माझे संपर्क' in txt)
        check('farmer subtitle (leads-based, verbatim)',
              'तुमच्या लॉटसाठी संपर्क केलेले व्यापारी' in txt
              or 'Vyaparis who contacted you about your lots' in txt)
        check('refresh button', 'रीफ्रेश' in txt or 'Refresh' in txt)

        print('3. KYC banner (demo farmer unverified) ...')
        _, ok = wait_text(page, 'ओळख पडताळणी (KYC) पूर्ण करा', 8)
        check('KYC banner', ok)

        print('4. Old app-only sections are gone ...')
        txt = body_text(page)
        check('no deals-based Trade Partners section',
              'Trade Partners' not in txt and 'व्यापार भागीदार' not in txt)
        check('no Following section', 'फॉलो केलेले' not in txt and 'Following' not in txt)
        check('no Sent/Received tabs', 'मेरे अनुरोध' not in txt and 'Received Enquiries' not in txt)

        print('5. Merged leads list (web logic) ...')
        txt = body_text(page)
        has_leads = 'Update Outcome' in txt or 'निकाल अपडेट करा' in txt
        if has_leads:
            check('lead card: Update Outcome action', True)
            check('lead card: status chip', any(
                s in txt for s in ['सबमिट केले', 'संपर्कात', 'करार पूर्ण', 'Submitted', 'In contact']))
        else:
            check('web empty state (no connections)',
                  'अजून संपर्क नाहीत.' in txt or 'No connections yet.' in txt)
            check('empty-state guidance verbatim',
                  'उत्पादन लॉट पोस्ट करा किंवा खरेदीदाराच्या मागणीवर अर्ज करा' in txt
                  or 'Post a produce lot or apply to a buyer requirement' in txt)

        print('6. Farm Land section (hidden when empty) ...')
        # web FarmerLandConnectionsSection returns null when no lease requests
        # and no responded requirements — demo farmer has neither.
        check('land section hidden when empty',
              'जमीन भाडे' not in txt or 'Loading land connections' in txt
              or 'जमीन संपर्क लोड होत आहेत' in txt)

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
