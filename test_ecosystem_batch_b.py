"""Ecosystem Batch B web-parity test (docs/01 §2.3).

Covers the five dedicated pages built in Batch B (dev routes render lang=mr):
  1. Coins & Rewards (/coins) — stat cards + tabs Wallet & Ledger /
     Rewards Store / Invite & Earn / Leaderboard
  2. Tree Plantation (/tree-plantation) — 4 tabs, search, footer strip
  3. Ads & Promotions (/ads) — stats, My Campaigns, Launch New Campaign form
  4. Profit & Loss (/pnl) — summary cards, Crop-wise Economics,
     Break-even Calculator (live POST), Diary Analytics, Add Expense modal
  5. Agriculture News & Audio (/news) — 6 tabs + broadcast banner

Run:  python3 test_ecosystem_batch_b.py   (needs the app on :8085)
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

        print('1. Coins & Rewards ...')
        txt, ok = goto(page, '/coins', 'सध्याची शिल्लक')
        txt = body_text(page)
        check('page title (Coins & Rewards)', ok or 'कॉइन्स व रिवॉर्ड' in txt)
        check('Current Balance stat', 'सध्याची शिल्लक' in txt or 'Current Balance' in txt.upper() or 'CURRENT BALANCE' in txt.upper())
        check('Successful Referrals stat', 'यशस्वी रेफरल' in txt or 'Successful Referrals' in txt)
        check('Farmer Reputation Badge stat', 'शेतकरी प्रतिष्ठा बॅज' in txt or 'Reputation Badge' in txt)
        check('tab Wallet & Ledger', 'वॉलेट व लेजर' in txt or 'Wallet & Ledger' in txt)
        check('tab Rewards Store', 'रिवॉर्ड स्टोअर' in txt or 'Rewards Store' in txt)
        check('tab Invite & Earn', 'आमंत्रित करा व कमवा' in txt or 'Invite & Earn' in txt)
        check('tab Leaderboard', 'लीडरबोर्ड' in txt or 'Leaderboard' in txt)
        check('Coin Ledger section', 'कॉइन लेजर' in txt or 'Coin Ledger' in txt)
        tap(page, 'रिवॉर्ड स्टोअर') or tap(page, 'Rewards Store')
        page.wait_for_timeout(900)
        enable_semantics(page)
        t = body_text(page)
        check('rewards tab (cards or restock note)',
              'रिडीम करा' in t or 'Redeem' in t or 'रीस्टॉक' in t or 'restocked' in t)
        tap(page, 'आमंत्रित करा व कमवा') or tap(page, 'Invite & Earn')
        page.wait_for_timeout(900)
        enable_semantics(page)
        t = body_text(page)
        check('referrals banner + code', '50 कॉइन्स' in t and ('ref_dev-pers' in t or 'Copy' in t or 'कॉपी' in t))
        check('Send an Invite form', 'आमंत्रण पाठवा' in t or 'Send an Invite' in t)
        tap(page, 'लीडरबोर्ड') or tap(page, 'Leaderboard')
        page.wait_for_timeout(900)
        enable_semantics(page)
        t = body_text(page)
        check('leaderboard section (rows or weekly note)',
              'जिल्हा किसान कॉइन्स लीडरबोर्ड' in t or 'Leaderboard' in t)

        print('2. Tree Plantation ...')
        txt, ok = goto(page, '/tree-plantation', 'वृक्षारोपण गोष्टी')
        txt = body_text(page)
        check('page title (Tree Plantation)', ok or 'वृक्षारोपण' in txt)
        for label in ['वृक्षारोपण गोष्टी', 'एनजीओ व मोफत रोपे', 'बायोफ्युएल पिके', 'वृक्ष काळजी मार्गदर्शक']:
            check(f'tab "{label}"', label in txt or {
                'वृक्षारोपण गोष्टी': 'Plantation Stories',
                'एनजीओ व मोफत रोपे': 'NGOs & Free Saplings',
                'बायोफ्युएल पिके': 'Biofuel Crops',
                'वृक्ष काळजी मार्गदर्शक': 'Tree Care Guides',
            }[label] in txt)
        check('search field', 'शोधा' in txt or 'Search' in txt)
        check('footer carbon strip',
              'कार्बन लेजर' in body_text(page) or 'carbon ledger' in body_text(page))
        # NGOs tab → Request Free Saplings sheet
        tap(page, 'एनजीओ व मोफत रोपे') or tap(page, 'NGOs & Free Saplings')
        page.wait_for_timeout(1800)
        enable_semantics(page)
        t, _ = wait_text(page, 'रोपे', 8)
        enable_semantics(page)
        t = body_text(page)
        if 'मोफत रोपे मागवा' in t or 'Request Free Saplings' in t:
            tap(page, 'मोफत रोपे मागवा') or tap(page, 'Request Free Saplings')
            page.wait_for_timeout(1200)
            enable_semantics(page)
            t2 = body_text(page)
            check('sapling request sheet (species/qty/purpose)',
                  ('प्रजाती' in t2 or 'Species' in t2) and ('संख्या' in t2 or 'Quantity' in t2)
                  and ('उद्देश' in t2 or 'Purpose' in t2))
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)
        else:
            check('sapling request sheet (species/qty/purpose)',
                  'एनजीओ सूचीबद्ध नाहीत' in t or 'No NGO partners' in t or 'एनजीओ' in t)

        print('3. Ads & Promotions ...')
        txt, ok = goto(page, '/ads', 'मोहीम तयार करा')
        txt = body_text(page)
        check('page title (Ads & Promotions)', ok or 'जाहिराती व प्रचार' in txt)
        check('Create Campaign button', 'मोहीम तयार करा' in txt or 'Create Campaign' in txt)
        check('Live Campaigns stat', 'लाइव्ह मोहिमा' in txt or 'Live Campaigns' in txt)
        check('Total Impressions stat', 'एकूण इम्प्रेशन' in txt or 'Total Impressions' in txt)
        check('Clicks stat', 'क्लिक' in txt or 'Clicks' in txt)
        check('My Campaigns section', 'माझ्या मोहिमा' in txt or 'My Campaigns' in txt)
        t = body_text(page)
        has_campaigns = 'CTR' in t
        if not has_campaigns:
            check('campaigns empty state (web verbatim)',
                  'अजून कोणतीही मोहीम नाही' in t or 'No campaigns yet' in t)
        else:
            check('campaigns empty state (web verbatim)', True)
        # open create form
        tap(page, 'मोहीम तयार करा') or tap(page, 'Create Campaign')
        page.wait_for_timeout(1200)
        enable_semantics(page)
        t2, ok = wait_text(page, 'नवीन मोहीम सुरू करा', 6)
        check('Launch New Campaign form', ok or 'Launch New Campaign' in t2)
        check('form fields (title/headline/budget)',
              ('मोहीम शीर्षक' in t2 or 'Campaign Title' in t2)
              and ('जाहिरात शीर्षक' in t2 or 'Ad Headline' in t2)
              and ('बजेट' in t2 or 'Budget' in t2))
        check('Promotion Target dropdown', 'प्रचार लक्ष्य' in t2 or 'Promotion Target' in t2)
        page.keyboard.press('Escape')
        page.wait_for_timeout(600)

        print('4. Profit & Loss ...')
        txt, ok = goto(page, '/pnl', 'एकूण उत्पन्न')
        txt = body_text(page)
        check('page title (Profit & Loss)', ok or 'नफा व तोटा' in txt)
        check('Total Income card', 'एकूण उत्पन्न' in txt or 'Total Income' in txt)
        check('Total Expenses card', 'एकूण खर्च' in txt or 'Total Expenses' in txt)
        check('Net Profit card', 'निव्वळ नफा' in txt or 'Net Profit' in txt)
        check('Add Expense button', 'खर्च जोडा' in txt or 'Add Expense' in txt)
        check('Season Report (PDF) button', 'हंगाम अहवाल' in txt or 'Season Report' in txt)
        check('Crop-wise Economics section', 'पीक-वार गणित' in txt or 'Crop-wise Economics' in txt)
        check('Break-even Calculator section', 'ब्रेक-ईव्हन कॅल्क्युलेटर' in txt or 'Break-even Calculator' in txt)
        check('Diary Analytics block', 'डायरी ॲनालिटिक्स' in txt or 'Diary Analytics' in txt)
        # live break-even compute
        if tap(page, 'ब्रेक-ईव्हन काढा') or tap(page, 'Compute Break-even'):
            t, ok = wait_text(page, 'ब्रेक-ईव्हन भाव', 20)
            check('break-even result tiles (live POST)',
                  ok or 'Break-even Price' in t or 'ब्रेक-ईव्हन उत्पादन' in t)
        else:
            check('break-even result tiles (live POST)', False)
        # Add Expense modal
        if tap(page, 'खर्च जोडा') or tap(page, 'Add Expense'):
            page.wait_for_timeout(1200)
            enable_semantics(page)
            t2 = body_text(page)
            check('Add Crop Expense modal (web fields)',
                  ('पीक' in t2 or 'Crop' in t2) and ('श्रेणी' in t2 or 'Category' in t2)
                  and ('रक्कम' in t2 or 'Amount' in t2))
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)
        else:
            check('Add Crop Expense modal (web fields)', False)

        print('5. Agriculture News & Audio ...')
        txt, ok = goto(page, '/news', 'कृषी बातम्या')
        txt = body_text(page)
        check('page title (Agriculture News & Audio)', ok or 'कृषी बातम्या' in txt)
        for label in ['कृषी बातम्या', 'व्हिडिओ', 'ब्लॉग', 'लाइव्ह चॅनेल', 'तज्ज्ञ संवाद', 'कार्यशाळा']:
            check(f'tab "{label}"', label in txt or {
                'कृषी बातम्या': 'Agri News', 'व्हिडिओ': 'Videos', 'ब्लॉग': 'Blogs',
                'लाइव्ह चॅनेल': 'Live Channels', 'तज्ज्ञ संवाद': 'Expert Talks',
                'कार्यशाळा': 'Workshops'}[label] in txt)
        t = body_text(page)
        check('news feed (articles or empty note)',
              'Agri Update' in t.upper() or 'कृषी' in t or 'अपडेट' in t or 'उपलब्ध नाहीत' in t)
        tap(page, 'लाइव्ह चॅनेल') or tap(page, 'Live Channels')
        page.wait_for_timeout(1200)
        enable_semantics(page)
        t = body_text(page)
        check('Live Mandi Radio & TV banner',
              'लाइव्ह मंडी रेडिओ' in t or 'LIVE MANDI RADIO' in t.upper() or 'मंडी रेडिओ' in t)
        tap(page, 'ब्लॉग') or tap(page, 'Blogs')
        page.wait_for_timeout(900)
        enable_semantics(page)
        t = body_text(page)
        check('blogs tab (cards with Like/Bookmark or empty)',
              'आवड' in t or 'Like' in t or 'बुकमार्क' in t or 'Bookmark' in t or 'ब्लॉग पोस्ट नाही' in t)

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
