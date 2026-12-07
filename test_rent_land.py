"""Rent Land web-parity test (docs/02 — /farmer/land, FarmlandView.tsx).

Asserts on the farmer Rent Land page (dev route renders lang=mr):
  1. KYC banner + tabs: Find Farm Land / My Land Requests (N)
  2. Filter toolbar: District / taluka, Min acres, Max rent ₹, mm/dd/yyyy
     date, Irrigated or rainfed, Sort (Latest / Rent low→high / high→low /
     Area / Availability date) — all wired to GET /v1/land/listings params
  3. Live listing cards: Verified Landlord, "N acres · village",
     "loc · by landlord", ₹ rent /acre/year, Water, Available From
     ("Ask landlord"), "Borewell · Lease duration flexible", View Details +
     Send Interest
  4. Sort + water filters re-query the server and reorder/filter cards
  5. View Details sheet: disclaimer, detail grid, 7-point checklist,
     direct-connect terms
  6. Send Interest modal: fields + terms checkbox + validation; submit is
     KYC-gated server-side (demo farmer) → verbatim KYC message
  7. My Land Requests: status chips (All/Pending/Contacted/Deal Completed/
     Declined / Withdrawn), Create Request button, web empty states
  8. Create Land Request modal: all fields + terms; submit KYC-gated

Run:  python3 test_rent_land.py   (needs the app on :8085)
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
    """Poll body_text until substring appears (semantics materialize lazily)."""
    for _ in range(tmo):
        t = body_text(page)
        if s in t:
            return t, True
        page.wait_for_timeout(1000)
    return body_text(page), False


def tap(page, text, timeout=2500, last=False):
    loc = page.locator(
        f'[role="button"]:has-text("{text}"), [aria-label*="{text}"]'
    )
    try:
        if loc.count() > 0:
            (loc.last if last else loc.first).click(timeout=timeout)
            return True
    except Exception:
        pass
    return False


def scroll_down(page, dy=500):
    page.mouse.move(206, 500)
    page.mouse.wheel(0, dy)
    page.wait_for_timeout(900)


def fill_field(page, label, value):
    loc = page.locator(f'[aria-label*="{label}"]').last
    try:
        loc.click(timeout=2500)
        page.wait_for_timeout(300)
        page.keyboard.type(value, delay=25)
        page.wait_for_timeout(300)
        return True
    except Exception:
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

        print('1. Open Rent Land ...')
        page.goto(f'{BASE}/#/rent-land')
        page.wait_for_timeout(5000)
        enable_semantics(page)
        txt, _ = wait_text(page, 'शेत जमीन शोधा', 15)

        print('2. Header / KYC banner / tabs ...')
        check('page title (Rent Land)', 'Rent Land' in txt or 'शेतजमीन भाड्याने घ्या' in txt)
        _, ok = wait_text(page, 'ओळख पडताळणी (KYC) पूर्ण करा', 8)
        check('KYC banner (unverified demo farmer)', ok)
        check('Find Farm Land tab', 'शेत जमीन शोधा' in txt or 'Find Farm Land' in txt)
        check('My Land Requests (N) tab',
              re.search(r'(माझ्या जमीन विनंत्या|My Land Requests) \(\d+\)', txt) is not None)
        check('refresh button', 'रीफ्रेश' in txt or 'Refresh' in txt)

        print('3. Filter toolbar ...')
        check('District / taluka field', 'जिल्हा / तालुका' in txt or 'District / taluka' in txt)
        check('Min acres field', 'किमान एकर' in txt or 'Min acres' in txt)
        check('Max rent ₹ field', 'कमाल भाडे' in txt or 'Max rent' in txt)
        check('date placeholder mm/dd/yyyy', 'mm/dd/yyyy' in txt)
        check('water dropdown (Irrigated or rainfed)',
              'सिंचन किंवा पाऊस' in txt or 'Irrigated or rainfed' in txt)
        check('sort dropdown (Latest)', 'नवीनतम' in txt or 'Latest' in txt)

        print('4. Live listing cards ...')
        txt, ok = wait_text(page, '2.5 एकर · Testgaon', 12)
        check('card 1 title "2.5 एकर · Testgaon"', ok)
        if not ok:  # cards may be below the fold — scroll them into the tree
            scroll_down(page, 450)
            enable_semantics(page)
            txt, ok = wait_text(page, '2.5 एकर · Testgaon', 6)
            check('card 1 title after scroll', ok)
        check('card 1 rent ₹25,000 /acre/year', '₹25,000' in txt and '/acre/year' in txt)
        check('Verified Landlord badge', 'सत्यापित मालक' in txt or 'Verified Landlord' in txt)
        check('by QA Landlord', 'QA Landlord' in txt)
        check('card 1 footer "Borewell · Lease duration flexible"',
              'Borewell' in txt and ('लीज कालावधी लवचिक' in txt or 'Lease duration flexible' in txt))
        check('Available From → Ask landlord', 'मालकांना विचारा' in txt or 'Ask landlord' in txt)
        check('card 2 title "1.5 एकर · Testgaon"', '1.5 एकर · Testgaon' in txt)
        check('card 2 rent ₹18,000', '₹18,000' in txt)
        check('View Details button', 'तपशील पहा' in txt or 'View Details' in txt)
        check('Send Interest button', 'रुची पाठवा' in txt or 'Send Interest' in txt)

        print('5. Sort filter (rent low → high) ...')
        scroll_down(page, -1200)  # back to toolbar
        enable_semantics(page)
        if open_dropdown(page, 'नवीनतम') or open_dropdown(page, 'क्रम'):
            txt2 = body_text(page)
            check('sort options listed',
                  ('भाडे: कमी → जास्त' in txt2 or 'Rent: low' in txt2)
                  and ('क्षेत्रफळ' in txt2 or 'Area' in txt2)
                  and ('उपलब्धता तारीख' in txt2 or 'Availability date' in txt2))
            if tap(page, 'भाडे: कमी → जास्त') or tap(page, 'Rent: low'):
                page.wait_for_timeout(2500)
                scroll_down(page, 450)
                enable_semantics(page)
                txt3, ok = wait_text(page, '₹18,000', 8)
                i18, i25 = txt3.find('₹18,000'), txt3.find('₹25,000')
                check('cards reordered by rent asc', ok and i25 != -1 and i18 < i25)
                # reset sort to Latest so later card-order assumptions hold
                scroll_down(page, -1200)
                enable_semantics(page)
                if open_dropdown(page, 'भाडे: कमी → जास्त'):
                    latest = page.locator('[aria-label="नवीनतम"], [aria-label="Latest"]')
                    if latest.count() > 0:
                        latest.first.click()
                        page.wait_for_timeout(2000)
            else:
                check('sort option selectable', False)
                check('cards reordered by rent asc', False)
        else:
            check('sort options listed', False)
            check('cards reordered by rent asc', False)

        print('6. Water filter (Irrigated only) ...')
        scroll_down(page, -1200)
        enable_semantics(page)
        if open_dropdown(page, 'पाणी'):
            exact = page.locator('[aria-label="सिंचन"], [aria-label="Irrigated"]')
            if exact.count() > 0:
                exact.first.click()
                page.wait_for_timeout(2500)
                scroll_down(page, 450)
                enable_semantics(page)
                txt4, ok25 = wait_text(page, '2.5 एकर', 8)
                # only the irrigated 2.5-acre card must remain
                gone = '1.5 एकर' not in txt4
                if not gone:
                    page.wait_for_timeout(2000)
                    txt4 = body_text(page)
                    gone = '1.5 एकर' not in txt4
                check('water filter applied (irrigated → only 2.5-acre card)', ok25 and gone)
            else:
                check('water filter applied (irrigated → only 2.5-acre card)', False)
            # reset to "Irrigated or rainfed"
            scroll_down(page, -1200)
            enable_semantics(page)
            open_dropdown(page, 'पाणी')
            reset = page.locator('[aria-label="सिंचन किंवा पाऊस"], [aria-label="Irrigated or rainfed"]')
            if reset.count() > 0:
                reset.first.click()
                page.wait_for_timeout(2000)
        else:
            check('water filter applied (irrigated → only 2.5-acre card)', False)

        print('7. District filter (server-side) ...')
        scroll_down(page, -1200)
        enable_semantics(page)
        if fill_field(page, 'जिल्हा / तालुका', 'Nashik'):
            _, ok = wait_text(page, 'या फिल्टरशी जुळणारी शेतजमीन नाही', 8)
            check('no-match empty state (web verbatim)', ok)
            loc = page.locator('[aria-label*="जिल्हा / तालुका"]').last
            loc.click()
            page.keyboard.press('ControlOrMeta+a')
            page.keyboard.press('Backspace')
            _, ok = wait_text(page, '2.5 एकर · Testgaon', 8)
            check('clearing district restores listings', ok)
        else:
            check('no-match empty state (web verbatim)', False)
            check('clearing district restores listings', False)

        print('8. View Details sheet ...')
        scroll_down(page, 500)
        enable_semantics(page)
        wait_text(page, 'तपशील पहा', 6)
        if tap(page, 'तपशील पहा') or tap(page, 'View Details'):
            page.wait_for_timeout(1500)
            enable_semantics(page)
            txt6, ok = wait_text(page, 'अपेक्षित भाडे', 6)
            check('sheet title + location', 'Testgaon' in txt6 and 'Pune' in txt6)
            check('verification disclaimer',
                  'पडताळणी म्हणजे फक्त ओळख/कागदपत्रे तपासणी' in txt6
                  or 'identity/document review only' in txt6)
            check('Expected Rent row', ok or 'Expected Rent' in txt6)
            # scroll inside the sheet so the whole grid + checklist materialize
            scroll_down(page, 450)
            enable_semantics(page)
            txt6, ok = wait_text(page, 'Borewell', 6)
            check('Water Source row (Borewell)', ok)
            check('checklist header', 'सहमत होण्यापूर्वी' in txt6 or 'BEFORE YOU AGREE' in txt6)
            txt6, ok1 = wait_text(page, 'Visit and inspect the land', 5)
            check('checklist items verbatim (EN)',
                  ok1 and ('Complete legal/stamp/registration steps where applicable' in txt6
                           or 'Complete legal/stamp/registration steps where applicable'
                           in body_text(page)))
            txt6, ok2 = wait_text(page, 'Agrovercity only connects farmers and farm landlords', 5)
            check('direct-connect terms text', ok2)
            check('sheet Send Interest button', 'रुची पाठवा' in txt6 or 'Send Interest' in txt6)

            print('9. Send Interest modal ...')
            if tap(page, 'रुची पाठवा', last=True) or tap(page, 'Send Interest', last=True):
                page.wait_for_timeout(1500)
                enable_semantics(page)
                txt7, ok = wait_text(page, 'रुची पाठवा · Testgaon', 6)
                check('modal title "Send Interest · village"', ok)
                check('duration field', 'लीज कालावधी (महिने)' in txt7 or 'Lease Duration (months)' in txt7)
                check('start date field', 'प्रस्तावित सुरुवात तारीख' in txt7 or 'Proposed Start Date' in txt7)
                check('crop field', 'लागवडीचे पीक / वापर' in txt7 or 'Intended Crop / Use' in txt7)
                check('offered rent + unit', 'भाडे एकक' in txt7 or 'Rent Unit' in txt7)
                check('terms checkbox text', 'Agrovercity only connects' in txt7)
                check('no-deposit footer',
                      'डिपॉझिट' in txt7 or 'No deposit, no advance' in txt7)

                # submit must not fire while the form is invalid (no date /
                # crop / terms yet): tap it and expect no toast, modal stays.
                tap(page, 'रुची पाठवा', timeout=1500, last=True)
                page.wait_for_timeout(2500)
                enable_semantics(page)
                t_now = body_text(page)
                check('submit inert before form valid',
                      'रुची पाठवा · Testgaon' in t_now
                      and 'ओळख पडताळणी (KYC) पूर्ण करा — प्रोफाइल पहा' not in t_now)

                # fill: start date via picker
                if tap(page, 'प्रस्तावित सुरुवात तारीख'):
                    page.wait_for_timeout(1500)
                    enable_semantics(page)
                    tap(page, 'OK') or tap(page, 'ठीक आहे')
                    page.wait_for_timeout(900)
                    enable_semantics(page)
                check('fill crop', fill_field(page, 'लागवडीचे पीक', 'कांदा'))
                tap(page, 'Agrovercity only connects')
                page.wait_for_timeout(600)
                enable_semantics(page)

                check('submit enabled after valid form',
                      tap(page, 'रुची पाठवा', timeout=3000, last=True))
                _, ok = wait_text(page, 'ओळख पडताळणी (KYC) पूर्ण करा — प्रोफाइल पहा', 10)
                check('KYC gate message (demo farmer not verified)', ok)
            else:
                for n in ['modal title "Send Interest · village"', 'duration field',
                          'start date field', 'crop field', 'offered rent + unit',
                          'terms checkbox text', 'no-deposit footer',
                          'submit inert before form valid', 'fill crop',
                          'submit enabled after valid form',
                          'KYC gate message (demo farmer not verified)']:
                    check(n, False)
        else:
            for n in ['sheet title + location', 'verification disclaimer', 'Expected Rent row',
                      'Water Source row (Borewell)', 'checklist header',
                      'checklist items verbatim (EN)', 'direct-connect terms text',
                      'sheet Send Interest button']:
                check(n, False)
        page.keyboard.press('Escape')
        page.wait_for_timeout(800)

        print('10. My Land Requests tab ...')
        scroll_down(page, -2000)
        enable_semantics(page)
        if tap(page, 'माझ्या जमीन विनंत्या') or tap(page, 'My Land Requests'):
            page.wait_for_timeout(1200)
            enable_semantics(page)
            txt9, ok = wait_text(page, 'विनंती तयार करा', 6)
            check('status chip All', 'सर्व' in txt9 or re.search(r'\bAll\b', txt9) is not None)
            check('status chip Pending', 'प्रलंबित' in txt9 or 'Pending' in txt9)
            check('status chip Contacted', 'संपर्क झाला' in txt9 or 'Contacted' in txt9)
            check('status chip Deal Completed', 'करार पूर्ण' in txt9 or 'Deal Completed' in txt9)
            check('status chip Declined / Withdrawn',
                  'नाकारलेले / मागे घेतले' in txt9 or 'Declined / Withdrawn' in txt9)
            check('Create Request button', ok)
            check('empty state (web verbatim)',
                  'अजून विनंत्या नाहीत — जमीन शोधा व रुची पाठवा' in txt9
                  or 'No requests yet — find land and send interest' in txt9)
            tap(page, 'करार पूर्ण') or tap(page, 'Deal Completed')
            _, ok = wait_text(page, 'dealDone विनंत्या नाहीत', 6)
            check('per-chip empty state ("No dealDone requests right now.")', ok)

            print('11. Create Land Request modal ...')
            if tap(page, 'विनंती तयार करा') or tap(page, 'Create Request'):
                page.wait_for_timeout(1500)
                enable_semantics(page)
                txt11, ok = wait_text(page, 'जमीन विनंती तयार करा', 6)
                check('modal title', ok)
                check('description (no deposit, no advance)',
                      'डिपॉझिट नाही, आगाऊ नाही' in txt11 or 'No deposit, no advance' in txt11)
                check('Area Needed (acres) *',
                      'आवश्यक क्षेत्रफळ (एकर)' in txt11 or 'Area Needed (acres)' in txt11)
                check('District * field', 'जिल्हा *' in txt11 or 'District *' in txt11)
                check('State field', 'राज्य' in txt11 or 'State' in txt11)
                check('Max Rent (₹/acre/year)', 'कमाल भाडे (₹/एकर/वर्ष)' in txt11 or 'Max Rent' in txt11)
                check('Needed From date', 'कधीपासून हवे' in txt11 or 'Needed From' in txt11)
                check('Water No preference', 'पसंत नाही' in txt11 or 'No preference' in txt11)
                check('Notes field', 'टिपा (ऐच्छिक)' in txt11 or 'Notes (optional)' in txt11)
                check('terms text present', 'Agrovercity only connects' in txt11)

                fill_field(page, 'आवश्यक क्षेत्रफळ', '2')
                fill_field(page, 'जिल्हा', 'Nashik')
                tap(page, 'Agrovercity only connects')
                page.wait_for_timeout(600)
                enable_semantics(page)
                check('submit enabled after valid form',
                      tap(page, 'जमीन विनंती पोस्ट करा', timeout=3000, last=True))
                _, ok = wait_text(page, 'जमीन विनंती पोस्ट करण्यासाठी ओळख पडताळणी (KYC) पूर्ण करा', 10)
                check('KYC gate message (post request)', ok)
            else:
                for n in ['modal title', 'description (no deposit, no advance)',
                          'Area Needed (acres) *', 'District * field', 'State field',
                          'Max Rent (₹/acre/year)', 'Needed From date', 'Water No preference',
                          'Notes field', 'terms text present', 'submit enabled after valid form',
                          'KYC gate message (post request)']:
                    check(n, False)
        else:
            for n in ['status chip All', 'status chip Pending', 'status chip Contacted',
                      'status chip Deal Completed', 'status chip Declined / Withdrawn',
                      'Create Request button', 'empty state (web verbatim)',
                      'per-chip empty state ("No dealDone requests right now.")']:
                check(n, False)

        print('12. Page errors ...')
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
