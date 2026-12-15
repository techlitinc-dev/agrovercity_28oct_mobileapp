"""Live verification — NPK Calculator crop dropdown (2026-12-15):
 1. Seed a probe crop cycle for the demo farmer (the app's own add path;
    skipped if already present)
 2. My Crops -> NPK Calculator -> Crop dropdown: screenshot shows the user's
    crop under a "My Crops" group plus "Other" (visual assertion)
 3. Select the USER crop -> Get Recommendation -> request payload carries
    the user crop name (network assertion)
 4. Select Other -> free-text field -> type "Dragon Fruit" -> Get
    Recommendation -> request payload carries the typed name (network
    assertion)
Cleanup: probe crop deleted via admin hard-delete (always runs).
Runs WITHOUT Flutter web semantics: canvas text isn't in the DOM anyway, so
assertions use intercepted network payloads + screenshots. Menu items are
picked with ArrowDown/Enter because Material aligns the menu to the
selected item (item pixel positions shift with the selection).
"""
import json
import os
import sys
import urllib.parse
import urllib.request
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
BACKEND = 'http://65.20.92.22:8000'
PROBE = 'NPK Probe Pomegranate'
RESULTS = []
os.makedirs('screenshots', exist_ok=True)
# Deterministic CSS-pixel positions (412x892 viewport)
TAB_NPK = (300, 96)           # "NPK कॅल्क्युलेटर" pill
CROP_DROPDOWN = (206, 281)
BTN_NO_OTHER = (206, 379)
FIELD_OTHER = (206, 330)
BTN_WITH_OTHER = (206, 429)


def check(name, ok, extra=''):
    RESULTS.append((name, ok))
    print(f"  {'PASS' if ok else 'FAIL'}: {name} {extra}")


def api(payload, path, tok=None, method='POST'):
    headers = {'Content-Type': 'application/json'}
    if tok:
        headers['Authorization'] = f'Bearer {tok}'
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(f'{BACKEND}{path}', data=data, headers=headers, method=method)
    return json.load(urllib.request.urlopen(req))


def farmer_token():
    return api({'persona': 'farmer', 'mpin': '1234'}, '/v1/auth/quick-login')['accessToken']


def menu_select(page, arrow_downs):
    """Open the crop dropdown and pick the item `arrow_downs` steps below the
    currently selected one (keyboard nav skips the disabled group header)."""
    page.mouse.click(*CROP_DROPDOWN)
    page.wait_for_timeout(900)
    for _ in range(arrow_downs):
        page.keyboard.press('ArrowDown')
        page.wait_for_timeout(200)
    page.keyboard.press('Enter')
    page.wait_for_timeout(700)


def cleanup():
    try:
        atok = api({'phone': '+919000000001', 'mpin': '1234'}, '/v1/auth/login')['accessToken']
        rows = api(None, '/v1/farmer/crops', tok=farmer_token(), method='GET').get('data') or []
        for r in rows:
            if (r.get('crop') or '') == PROBE:
                cid = urllib.parse.quote(r['id'], safe='')
                req = urllib.request.Request(
                    f'{BACKEND}/v1/admin/crop-cycles/{cid}', method='DELETE',
                    headers={'Authorization': f'Bearer {atok}', 'X-Audit-Reason': 'QA probe cleanup'})
                urllib.request.urlopen(req)
                print('cleanup: admin deleted', r['id'])
        left = api(None, '/v1/farmer/crops', tok=farmer_token(), method='GET').get('data') or []
        print('farmer rows after cleanup:', len(left))
    except Exception as e:
        print('cleanup FAILED:', e)


def main():
    try:
        print('0. Seed probe crop via the app add path (skip if present) ...')
        ftok = farmer_token()
        rows = api(None, '/v1/farmer/crops', tok=ftok, method='GET').get('data') or []
        if any((r.get('crop') or '') == PROBE for r in rows):
            print('   already present — reusing')
        else:
            res = api({'crop': PROBE, 'district': 'Nashik', 'season': 'rabi',
                       'planDetails': {'variety': 'Bhagwa', 'acres': 2}},
                      '/v1/advisory/crop-plan/confirm', tok=ftok)
            print('   created:', res.get('created'), res.get('cropCycleId'))

        npk_payloads = []
        with sync_playwright() as p:
            browser = p.chromium.launch(headless=True)
            page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
            page.on('request', lambda req: npk_payloads.append(req.post_data)
                    if req.url.endswith('/v1/advisory/npk') and req.post_data else None)

            print('1. Open My Crops -> NPK Calculator ...')
            page.goto(f'{BASE}/#/my-crops')
            page.wait_for_timeout(6000)
            page.mouse.click(*TAB_NPK)
            page.wait_for_timeout(900)
            page.mouse.wheel(0, 150)
            page.wait_for_timeout(700)

            print('2. Open the Crop dropdown -> screenshot for visual assertion ...')
            page.mouse.click(*CROP_DROPDOWN)
            page.wait_for_timeout(900)
            page.screenshot(path='screenshots/qa_npk_dropdown.png')
            page.keyboard.press('Escape')
            page.wait_for_timeout(400)

            print('3. Select the USER crop -> Get Recommendation ...')
            # Selection: Onion (index 1) -> user crop (index 6, header skipped): 4 downs.
            menu_select(page, 4)
            page.screenshot(path='screenshots/qa_npk_user_selected.png')
            page.mouse.click(*BTN_NO_OTHER)
            page.wait_for_timeout(4000)
            check('NPK request fired with the user crop name',
                  any(PROBE in (pd or '') for pd in npk_payloads),
                  str([pd for pd in npk_payloads]))
            page.screenshot(path='screenshots/qa_npk_user_crop_result.png')

            print('4. Other -> type a custom crop -> Get Recommendation ...')
            # Selection: user crop (index 6) -> Other (index 7): 1 down.
            menu_select(page, 1)
            page.wait_for_timeout(500)
            page.screenshot(path='screenshots/qa_npk_other_field.png')
            page.mouse.click(*FIELD_OTHER)
            page.wait_for_timeout(400)
            page.keyboard.type('Dragon Fruit', delay=40)
            page.wait_for_timeout(300)
            page.screenshot(path='screenshots/qa_npk_other_typed.png')
            page.mouse.click(*BTN_WITH_OTHER)
            page.wait_for_timeout(4000)
            check('NPK request fired with the typed Other name',
                  any('Dragon Fruit' in (pd or '') for pd in npk_payloads),
                  str([pd for pd in npk_payloads]))
            page.screenshot(path='screenshots/qa_npk_other_result.png')

            browser.close()

        failed = [n for n, ok in RESULTS if not ok]
        print(f"\n{'=' * 50}\n{len(RESULTS) - len(failed)}/{len(RESULTS)} checks passed")
        if failed:
            print('FAILED:', ', '.join(failed))
            sys.exit(1)
        print('ALL CHECKS PASSED')
    finally:
        cleanup()


if __name__ == '__main__':
    main()
