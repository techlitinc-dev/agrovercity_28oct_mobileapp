"""AI Crop Doctor web-parity test (docs/02 — /farmer/crop-doctor).

Asserts the 3-step diagnosis desk on the farmer AI Doctor page:
  1. Step 1 scan modes (5, web SCAN_MODES verbatim) + selection
  2. Step 2 photo card (placeholder, Take Photo / Upload File, tip)
  3. Step 3 crop card (search box, quick chips, Others / अन्य)
  4. Real photo upload via the browser file chooser (image_picker web)
  5. Live POST /v1/advisory/disease-scan → result card or retake message
  6. Recent Field Scans history + delete

Run:  python3 test_ai_crop_doctor.py   (needs the app on :8085)
"""
import os
import sys
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
LEAF = '/tmp/test_leaf.jpg'

checks = {}


def check(name, ok):
    checks[name] = bool(ok)
    print(f'  {"PASS" if ok else "FAIL"}: {name}')


def enable_semantics(page):
    page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
    page.wait_for_timeout(800)


def body_text(page):
    return page.evaluate(
        """() => {
        let t = document.body.innerText || '';
        document.querySelectorAll('[aria-label]').forEach(e => { t += '\\n' + e.getAttribute('aria-label'); });
        return t;
    }"""
    )


def tap(page, text, timeout=2500):
    loc = page.locator(
        f'[role="button"]:has-text("{text}"), [aria-label*="{text}"]'
    ).first
    try:
        if loc.count() > 0:
            loc.click(timeout=timeout)
            return True
    except Exception:
        pass
    return False


def scroll_read(page, dy=2600):
    page.mouse.move(206, 500)
    page.mouse.wheel(0, dy)
    page.wait_for_timeout(900)
    return body_text(page)


HISTORY_EN = 'Recent Field Scans'
HISTORY_MR = 'अलीकडील फील्ड स्कॅन'
RECORDS_EN = 'Record(s)'
RECORDS_MR = 'नोंदी'


def has_history_header(t):
    return HISTORY_EN in t or HISTORY_MR in t


def main():
    if not os.path.exists(LEAF):
        print(f'missing test image {LEAF}')
        sys.exit(1)

    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        console_errors = []
        page.on('pageerror', lambda e: console_errors.append(str(e)))

        print('1. Open AI Crop Doctor page ...')
        page.goto(f'{BASE}/#/ai-crop-doctor')
        page.wait_for_timeout(5000)
        enable_semantics(page)
        txt = body_text(page)

        print('2. Step headers (web verbatim) ...')
        check('step 1 header', 'What do you want to check?' in txt and 'क्या जांचना है?' in txt)
        check('step 2 header', 'Add a clear photo' in txt and 'फोटो लें' in txt)
        check('step 3 header', 'Which crop?' in txt and 'कौन सी फसल?' in txt)

        print('3. Scan modes (5, verbatim) ...')
        for label in ['Leaf Disease', 'Insect / Pest', 'Nutrient Deficiency', 'Weed', 'Full Checkup']:
            check(f'mode: {label}', label in txt)
        check('mode hint (Spots, blight, rust, mildew)', 'Spots, blight, rust, mildew' in txt)
        check('mode hint (Overall plant health)', 'Overall plant health' in txt)

        print('4. Photo card ...')
        check('no-photo placeholder', 'No photo yet' in txt and 'up to 5 MB' in txt)
        check('Take Photo button', 'Take Photo' in txt)
        check('Upload File button', 'Upload File' in txt)
        check('daylight tip', 'blurry or dark photo will be rejected' in txt)

        print('5. Crop card ...')
        for chip in ['Soybean (JS 335)', 'Onion (Garwa)', 'Wheat (Lokwan)', 'Cotton',
                     'Tomato', 'Maize', 'Chickpea', 'Sugarcane', 'Others / अन्य']:
            check(f'chip: {chip}', chip in txt)
        check('Diagnose button', 'Diagnose / निदान करें' in txt)

        print('6. Desk-ready empty state (or reopened history diagnosis) ...')
        bottom = scroll_read(page)
        everything = txt + '\n' + bottom
        check('desk ready or result/history present',
              'Doctor Desk Ready' in everything or 'Treatment Plan' in everything
              or 'उपचार योजना' in everything or has_history_header(everything))
        check('Recent Field Scans section',
              has_history_header(bottom) and (RECORDS_EN in bottom or RECORDS_MR in bottom))
        page.screenshot(path='screenshots/doctor_01_form.png')
        page.mouse.wheel(0, -4000)
        page.wait_for_timeout(800)

        print('7. Select Insect / Pest mode ...')
        check('tap pest mode', tap(page, 'Insect / Pest'))
        page.wait_for_timeout(600)

        print('8. Pick crop chip: Tomato ...')
        check('tap Tomato chip', tap(page, 'Tomato', timeout=2000))
        page.wait_for_timeout(600)

        print('9. Upload leaf photo via file chooser ...')
        uploaded = False
        try:
            with page.expect_file_chooser(timeout=6000) as fc_info:
                if not tap(page, 'Upload File', timeout=3000):
                    raise RuntimeError('Upload File button not clickable')
            fc_info.value.set_files(LEAF)
            uploaded = True
        except Exception as e:
            print(f'  file chooser failed: {e}')
        page.wait_for_timeout(2500)
        enable_semantics(page)
        txt = body_text(page)
        check('photo uploaded (preview/replace state)',
              uploaded and ('test_leaf.jpg' in txt or 'No photo yet' not in txt))
        page.screenshot(path='screenshots/doctor_02_photo.png')

        print('10. Diagnose (live vision call, up to ~100 s) ...')
        tapped = tap(page, 'Diagnose / निदान करें', timeout=3000)
        check('diagnose tapped', tapped)
        outcome = None
        if tapped:
            page.mouse.move(206, 500)
            page.mouse.wheel(0, 500)  # bring the desk/result area into view
            page.wait_for_timeout(600)
            for i in range(50):  # 50 x 2s = 100s
                page.wait_for_timeout(2000)
                txt = body_text(page)
                if 'Treatment Plan' in txt or 'उपचार योजना' in txt or 'Causal Agent' in txt:
                    outcome = 'result'
                    break
                low = txt.lower()
                if ('retake' in low or 'could not be completed' in low
                        or 'no diagnosis returned' in low or 'निदान मिळाले नाही' in txt
                        or 'try a clearer photo' in low
                        or 'please take or upload a clear leaf photo first' in low):
                    outcome = 'retake/error'
                    break
                if i % 3 == 2:
                    page.mouse.wheel(0, 300)  # keep new content materialized
        check('scan outcome (result card or retake message)', outcome is not None)
        print(f'  outcome: {outcome}')
        page.screenshot(path='screenshots/doctor_03_outcome.png')

        if outcome == 'result':
            txt = body_text(page)
            check('severity badge', 'Risk' in txt)
            check('confidence shown', 'confidence' in txt.lower() or '%' in txt)
            check('treatment tabs', 'Biological' in txt and 'Chemical' in txt and 'Organic' in txt)
            check('download + whatsapp',
                  ('Download' in txt or 'डाउनलोड' in txt) and 'WhatsApp' in txt)

            print('11. Treatment tab: Chemical ...')
            if tap(page, 'Chemical', timeout=1500):
                page.wait_for_timeout(800)
                txt = body_text(page)
                check('chemical tab filters', 'Chemical Treatment' in txt or 'रासायनिक' in txt)
                page.screenshot(path='screenshots/doctor_04_chemical_tab.png')
            else:
                check('chemical tab filters', False)

        print('12. History section after scan ...')
        bottom = scroll_read(page, 3200)
        check('history visible', has_history_header(bottom))
        page.wait_for_timeout(600)
        page.screenshot(path='screenshots/doctor_05_history.png')

        if outcome == 'result':
            print('12b. Delete the scan we just created ...')
            deleted = tap(page, 'अहवाल हटवा', timeout=2000) or tap(page, 'Delete report', timeout=2000)
            page.wait_for_timeout(2000)
            bottom = body_text(page)
            check('delete report works',
                  deleted and ('अहवाल हटवला' in bottom or 'Report deleted' in bottom
                               or '0 ' in bottom or 'कोणतीही' in bottom or 'No scans yet' in bottom))

        print('13. No fatal page errors ...')
        fatal = [e for e in console_errors if 'TypeError' in e or 'Null check' in e]
        check('no fatal js errors', len(fatal) == 0)
        if fatal:
            print('  errors:', fatal[:3])

        print('\n=== RESULTS ===')
        passed = sum(1 for v in checks.values() if v)
        for k, v in checks.items():
            print(f'  {k}: {"PASS" if v else "FAIL"}')
        print(f'\n{passed}/{len(checks)} checks passed')
        browser.close()
        sys.exit(0 if passed == len(checks) else 1)


if __name__ == '__main__':
    main()
