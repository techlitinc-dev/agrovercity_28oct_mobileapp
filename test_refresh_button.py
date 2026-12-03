"""Refresh-button test for the farmer feature pages (docs/02).

Every farmer feature page shares FarmerPageScaffold, which now renders a
refresh button in the header (tooltip: Refresh / रिफ्रेश / रीफ्रेश). For each
page this test asserts:
  1. the refresh button is present in the header, and
  2. tapping it re-fires the page's live backend calls (network observed).

Run:  python3 test_refresh_button.py   (needs the app on :8085)
"""
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
API_HOST = '65.20.92.22:8000'

PAGES = [
    ('/farmer-cockpit', 'Farmer Cockpit'),
    ('/my-crops', 'My Crops'),
    ('/ai-crop-plan', 'AI Crop Plan'),
    ('/ai-crop-doctor', 'AI Crop Doctor'),
    ('/rent-machinery', 'Rent Machinery'),
    ('/sell-produce-lots', 'Sell Produce Lots'),
    ('/vyapari-requirements', 'Vyapari Requirements'),
    ('/rent-land', 'Rent Land'),
    ('/my-connections', 'My Connections'),
    ('/mandi-prices', 'Mandi Prices'),
    ('/book-vehicle', 'Book Vehicle'),
    ('/agri-export', 'Agri Export'),
    ('/post-to-buyers', 'Post to Buyers'),
    ('/coins', 'Kisan Coins'),
    ('/farm-diary', 'Farm Diary'),
]

REFRESH_SELECTOR = (
    '[role="button"][aria-label*="फ्रेश" i], '
    '[role="button"][aria-label*="Refresh" i], '
    '[role="button"]:has-text("फ्रेश"), '
    '[role="button"]:has-text("Refresh")'
)


def enable_semantics(page):
    page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
    page.wait_for_timeout(800)


def main():
    results = {}
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)

        api_hits = {'count': 0}
        page.on(
            'request',
            lambda req: api_hits.__setitem__('count', api_hits['count'] + 1)
            if API_HOST in req.url
            else None,
        )

        for i, (route, title) in enumerate(PAGES):
            print(f'{i + 1}. {title} ({route})...')
            page.goto(f'{BASE}/#{route}')
            page.wait_for_timeout(4500)
            enable_semantics(page)

            btn = page.locator(REFRESH_SELECTOR).first
            present = btn.count() > 0
            results[f'{title} :: button present'] = present
            if not present:
                results[f'{title} :: reloads data'] = False
                page.screenshot(path=f'screenshots/refresh_missing_{i + 1:02d}.png')
                continue

            before = api_hits['count']
            btn.click()
            page.wait_for_timeout(3500)
            fired = api_hits['count'] - before
            results[f'{title} :: reloads data'] = fired > 0
            if i == 0:
                page.screenshot(path='screenshots/refresh_01_cockpit_after_tap.png')

        print('\n=== RESULTS ===')
        passed = sum(1 for v in results.values() if v)
        for k, v in results.items():
            print(f'  {k}: {"PASS" if v else "FAIL"}')
        print(f'\n{passed}/{len(results)} checks passed')
        browser.close()
        raise SystemExit(0 if passed == len(results) else 1)


if __name__ == '__main__':
    main()
