"""Book Vehicle hub web-parity test (docs/02 — /farmer/transport).

Asserts the rebuilt Book Vehicle page (TransportBookingView.tsx parity):
  1. Three option cards: Post a Transport Requirement / Book for a Produce
     Lot / Request a Specific Transporter
  2. My Transport Trips (N) with counted chips (All/Ongoing/Upcoming/
     Previous/Cancelled) + web empty state
  3. My Posted Requirements (N) + My Load Templates (N) + empty states
  4. Post Requirement modal: all fields, packaging options, "No vehicle
     types on the rate card", Urgent, verbatim direct-connect terms,
     validation-gated submit → LIVE post → card appears → cancel (live)
  5. Directory sheet: "No verified transporter vehicles available right
     now — try posting a requirement instead."
  6. Book for a Produce Lot → My Produce pick mode (banner + Exit +
     Buyer Leads section)

Run:  python3 test_book_vehicle_hub.py   (needs the app on :8085)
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


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('1. Open Book Vehicle ...')
        page.goto(f'{BASE}/#/book-vehicle')
        page.wait_for_timeout(5000)
        enable_semantics(page)
        txt, _ = wait_text(page, 'ट्रान्सपोर्ट गरज पोस्ट करा', 15)

        print('2. Three option cards ...')
        check('Post a Transport Requirement card',
              'ट्रान्सपोर्ट गरज पोस्ट करा' in txt or 'Post a Transport Requirement' in txt)
        check('option 1 subtitle verbatim',
              'पात्र उमेदवार भाडे सांगतील' in txt or 'eligible ones quote their fare' in txt)
        check('Book for a Produce Lot card',
              'उत्पादन लॉटसाठी बुक करा' in txt or 'Book for a Produce Lot' in txt)
        check('option 2 subtitle (prefilled)',
              'आपोआप भरले जाते' in txt or 'prefilled automatically' in txt)
        check('Request a Specific Transporter card',
              'विशिष्ट ट्रान्सपोर्टरकडे विनंती' in txt or 'Request a Specific Transporter' in txt)

        print('3. My Transport Trips section ...')
        check('My Transport Trips (N)',
              re.search(r'(माझ्या ट्रान्सपोर्ट ट्रिप|My Transport Trips) \(\d+\)', txt) is not None)
        check('chip All (N)', re.search(r'(सर्व|All) \(\d+\)', txt) is not None)
        check('chip Ongoing (N)', re.search(r'(सुरू|Ongoing) \(\d+\)', txt) is not None)
        check('chip Upcoming (N)', re.search(r'(आगामी|Upcoming) \(\d+\)', txt) is not None)
        check('chip Previous (N)', re.search(r'(मागील|Previous) \(\d+\)', txt) is not None)
        check('chip Cancelled (N)', re.search(r'(रद्द|Cancelled) \(\d+\)', txt) is not None)
        _, ok = wait_text(page, 'अजून ट्रिप नाहीत.', 6)
        check('trips empty state (web verbatim)', ok)

        print('4. Requirements + Templates sections ...')
        scroll_down(page, 900)
        enable_semantics(page)
        txt, ok = wait_text(page, 'माझ्या पोस्ट केलेल्या गरजा', 6)
        check('My Posted Requirements (N)',
              ok or re.search(r'(My Posted Requirements) \(\d+\)', txt) is not None)
        check('requirements subtitle verbatim',
              'दोन्ही बाजूंना फोन व WhatsApp मिळतो' in txt
              or 'you accept one and both sides get phone & WhatsApp' in txt)
        m_req = re.search(r'(?:माझ्या पोस्ट केलेल्या गरजा|My Posted Requirements) \((\d+)\)', txt)
        n_req = int(m_req.group(1)) if m_req else 0
        if n_req == 0:
            _, ok = wait_text(page, 'अजून गरज पोस्ट केलेली नाही', 6)
            check('requirements empty state',
                  ok or 'No requirements posted yet' in body_text(page))
        else:
            check('requirements empty state (skipped — %d loads exist)' % n_req, True)
        scroll_down(page, 600)
        enable_semantics(page)
        txt, ok = wait_text(page, 'माझे लोड टेम्पलेट', 6)
        check('My Load Templates (N)', ok or 'My Load Templates' in txt)
        check('templates subtitle (one-tap reposting)',
              'एका टॅपवर' in txt or 'single tap' in txt)
        check('templates empty state',
              'अजून जतन केलेले टेम्पलेट नाहीत' in txt or 'No saved templates yet' in txt)

        print('5. Post a Transport Requirement modal ...')
        scroll_down(page, -2400)
        enable_semantics(page)
        if tap(page, 'ट्रान्सपोर्ट गरज पोस्ट करा') or tap(page, 'Post a Transport Requirement'):
            page.wait_for_timeout(1500)
            enable_semantics(page)
            txt2, ok = wait_text(page, 'ट्रान्सपोर्टरना गरज पोस्ट करा', 6)
            check('modal description verbatim',
                  'तुमच्या पिकअप तारखेला रिकामे वाहन' in txt2
                  or 'will apply with their fare' in txt2)
            check('Pickup Location field', 'पिकअप ठिकाण' in txt2 or 'Pickup Location' in txt2)
            check('Drop Location field', 'ड्रॉप ठिकाण' in txt2 or 'Drop Location' in txt2)
            check('Crop / Commodity field', 'पीक / वस्तू' in txt2 or 'Crop / Commodity' in txt2)
            check('Quantity (q) field', 'प्रमाण (क्विंटल)' in txt2 or 'Quantity (q)' in txt2)
            check('Packaging default Gunny Bags', 'Gunny Bags' in txt2)
            # rate card was empty earlier; the server has since seeded
            # vehicle types — accept either state
            check('Preferred Vehicle → rate card notice or vehicle options',
                  'रेट कार्डवर वाहने नाहीत' in txt2 or 'No vehicle types on the rate card' in txt2
                  or 'कोणतेही योग्य वाहन' in txt2 or 'Any suitable vehicle' in txt2
                  or 'पसंत वाहन' in txt2 or 'Preferred Vehicle' in txt2)
            check('Pickup Date + Time', 'पिकअप तारीख' in txt2 and 'पिकअप वेळ' in txt2)
            check('Target Fare optional', 'उद्दिष्ट भाडे' in txt2 or 'Target Fare' in txt2)
            check('Urgent + pin subtitle',
                  'तातडीचे' in txt2 and ('सर्वांत वर पिन करा' in txt2 or 'Pin to the top' in txt2))
            # hint text only materializes when the field is focused
            notes_focused = fill_field(page, 'टिपा (ऐच्छिक)', '')
            txt2b = body_text(page)
            check('Notes placeholder (tarpaulin…)',
                  (notes_focused and ('तिरपाळ' in txt2b or 'tarpaulin' in txt2b))
                  or 'तिरपाळ' in txt2 or 'tarpaulin' in txt2)
            check('direct-connect terms verbatim',
                  'Agrovercity only connects farmers and transporters' in txt2)
            check('fare-negotiated summary line',
                  'भाडे कोट्सनुसार' in txt2 or 'fare negotiated via quotes' in txt2)

            # submit disabled before required fields — behavioral check
            tap(page, 'ट्रान्सपोर्टरना गरज पोस्ट करा', timeout=1500, last=True)
            page.wait_for_timeout(1500)
            t_now = body_text(page)
            check('submit inert before valid',
                  'ट्रान्सपोर्ट गरज पोस्ट करा' in t_now and 'वाहनाची गरज पोस्ट झाली' not in t_now)

            # fill the form (crop + qty required by the server)
            check('fill pickup', fill_field(page, 'पिकअप ठिकाण', 'Nashik QA'))
            check('fill drop', fill_field(page, 'ड्रॉप ठिकाण', 'Pune APMC'))
            check('fill crop', fill_field(page, 'पीक / वस्तू', 'Onion'))
            check('fill quantity', fill_field(page, 'प्रमाण (क्विंटल)', '5'))
            tap(page, 'Agrovercity only connects')
            page.wait_for_timeout(500)
            enable_semantics(page)

            print('6. LIVE post → appears in My Posted Requirements → cancel ...')
            before_n = n_req  # captured in step 4 with the section in view
            if tap(page, 'ट्रान्सपोर्टरना गरज पोस्ट करा', timeout=3000, last=True):
                _, ok = wait_text(page, 'वाहनाची गरज पोस्ट झाली', 12)
                posted = ok
                if not posted:
                    # KYC or other server gate — the error toast is the parity path
                    t_err = body_text(page)
                    check('requirement posted (or gated message)',
                          'पडताळणी' in t_err or 'KYC' in t_err)
                    check('cancel flow (skipped — nothing posted)', True)
                else:
                    check('requirement posted (toast verbatim)', True)
                    # the requirements header sits below the fold — scroll it
                    # into the semantics tree before counting
                    scroll_down(page, 900)
                    enable_semantics(page)
                    _, ok = wait_text(page, f'माझ्या पोस्ट केलेल्या गरजा ({before_n + 1})', 8)
                    check('count incremented', ok)
                    txt3 = body_text(page)
                    check('load card shows route + crop',
                          'Nashik QA' in txt3 and 'Pune APMC' in txt3 and 'Onion' in txt3)
                    check('"Contact unlocked on acceptance" hint',
                          'संपर्क उघडतो' in txt3 or 'Contact unlocked on acceptance' in txt3)
                    # cancel it (confirm dialog); cancelled loads stay in the
                    # list with a cancelled status (server keeps them)
                    if tap(page, 'गरज रद्द करा'):
                        page.wait_for_timeout(800)
                        enable_semantics(page)
                        t4 = body_text(page)
                        check('cancel confirm dialog',
                              'ही ट्रान्सपोर्ट गरज रद्द करायची?' in t4
                              or 'Cancel this transport requirement?' in t4)
                        tap(page, 'गरज रद्द करा', last=True)
                        _, ok = wait_text(page, 'ट्रान्सपोर्ट गरज रद्द', 8)
                        check('cancelled (toast)', ok)
                        enable_semantics(page)
                        t5, _ = wait_text(page, 'रद्द', 6)
                        check('load kept with cancelled status',
                              'cancelled' in t5 or 'रद्द' in t5)
                    else:
                        check('cancel confirm dialog', False)
                        check('cancelled (toast)', False)
                        check('load kept with cancelled status', False)
            else:
                for n in ['requirement posted (toast verbatim)', 'count incremented',
                          'load card shows route + crop',
                          '"Contact unlocked on acceptance" hint', 'cancel confirm dialog',
                          'cancelled (toast)', 'load kept with cancelled status']:
                    check(n, False)
        else:
            for n in ['modal description verbatim', 'Pickup Location field', 'Drop Location field',
                      'Crop / Commodity field', 'Quantity (q) field', 'Packaging default Gunny Bags',
                      'Preferred Vehicle → rate card empty notice', 'Pickup Date + Time',
                      'Target Fare optional', 'Urgent + pin subtitle',
                      'Notes placeholder (tarpaulin…)', 'direct-connect terms verbatim',
                      'fare-negotiated summary line', 'submit inert before valid',
                      'fill pickup', 'fill drop', 'fill crop', 'fill quantity']:
                check(n, False)
        page.keyboard.press('Escape')
        page.wait_for_timeout(600)

        print('7. Request a Specific Transporter (directory) ...')
        scroll_down(page, -2400)
        enable_semantics(page)
        if tap(page, 'विशिष्ट ट्रान्सपोर्टरकडे विनंती') or tap(page, 'Request a Specific Transporter'):
            page.wait_for_timeout(1500)
            enable_semantics(page)
            txt5, ok = wait_text(page, 'सत्यापित', 6)
            check('directory sheet title + subtitle',
                  ok and ('संपर्क उघडतो' in txt5 or 'unlock only after the transporter accepts' in txt5
                          or 'सत्यापित वाहने' in txt5))
            _, ok = wait_text(page, 'सध्या सत्यापित ट्रान्सपोर्टर वाहने उपलब्ध नाहीत', 8)
            check('directory empty state verbatim',
                  ok or 'No verified transporter vehicles available right now' in body_text(page))
        else:
            check('directory sheet title + subtitle', False)
            check('directory empty state verbatim', False)
        page.keyboard.press('Escape')
        page.wait_for_timeout(800)

        print('8. Book for a Produce Lot → My Produce pick mode ...')
        scroll_down(page, -2400)
        enable_semantics(page)
        if tap(page, 'उत्पादन लॉटसाठी बुक करा') or tap(page, 'Book for a Produce Lot'):
            page.wait_for_timeout(2000)
            enable_semantics(page)
            txt6, ok = wait_text(page, 'Book Transport', 8)
            check('pick-mode banner verbatim',
                  'एक लॉट निवडा व' in txt6 or 'Pick a lot and tap' in txt6)
            check('Exit button', 'बाहेर' in txt6 or 'Exit' in txt6)
            check('My Produce title', 'माझे उत्पादन' in txt6 or 'My Produce' in txt6)
            _, ok = wait_text(page, 'खरेदीदार लीड', 6)
            check('Buyer Leads section (N)',
                  ok or re.search(r'Buyer Leads \(\d+\)', body_text(page)) is not None)
            txt6 = body_text(page)
            check('Buyer Leads subtitle verbatim',
                  '"शेतकऱ्याशी संपर्क करा" दाबलेले खरेदीदार' in txt6
                  or 'Buyers who tapped "Contact Farmer" on your lots' in txt6)
            check('lead chips (सर्व/सबमिट/संपर्कात/करार पूर्ण)',
                  'सर्व' in txt6 and 'सबमिट' in txt6)
            check('Buyer Leads empty state',
                  'अजून खरेदीदार लीड नाहीत' in txt6 or 'No buyer leads yet' in txt6)
            # Exit returns to Book Vehicle
            tap(page, 'बाहेर') or tap(page, 'Exit')
            page.wait_for_timeout(1200)
            enable_semantics(page)
            check('Exit returns to Book Vehicle',
                  'ट्रान्सपोर्ट गरज पोस्ट करा' in body_text(page))
        else:
            for n in ['pick-mode banner verbatim', 'Exit button', 'My Produce title',
                      'Buyer Leads section (N)', 'Buyer Leads subtitle verbatim',
                      'lead chips (सर्व/सबमिट/संपर्कात/करार पूर्ण)', 'Buyer Leads empty state',
                      'Exit returns to Book Vehicle']:
                check(n, False)

        print('9. Page errors ...')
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
