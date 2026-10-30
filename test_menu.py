import os
import time
from playwright.sync_api import sync_playwright

os.makedirs('screenshots', exist_ok=True)

def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        # 412x915 is a standard Android/Mobile viewport matching reference
        context = browser.new_context(viewport={'width': 412, 'height': 890}, device_scale_factor=2)
        page = context.new_page()

        print("1. Opening Menu directly at http://localhost:8085/#/menu...")
        page.goto('http://localhost:8085/#/menu')
        page.wait_for_timeout(4000)
        page.screenshot(path='screenshots/menu_screen_direct.png')
        print("-> Saved screenshots/menu_screen_direct.png")

        print("2. Opening Landing Screen at http://localhost:8085/#/landing...")
        page.goto('http://localhost:8085/#/landing')
        page.wait_for_timeout(3500)
        page.screenshot(path='screenshots/landing_screen.png')
        print("-> Saved screenshots/landing_screen.png")

        print("3. Clicking on Tab 3 (All Tools / सर्व टूल्स)...")
        # Click on Tab 3 (All Tools) at bottom right: x ~ 340, y ~ 855
        page.mouse.click(345, 855)
        page.wait_for_timeout(2000)
        page.screenshot(path='screenshots/menu_bottom_sheet_opened.png')
        print("-> Saved screenshots/menu_bottom_sheet_opened.png")

        print("4. Clicking on Shopping Mall (1st item)...")
        # In the 4-col grid:
        # Col 1, Row 1 is approx x ~ 60, y ~ 340
        page.mouse.click(60, 340)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/feature_shopping_mall.png')
        print("-> Saved screenshots/feature_shopping_mall.png")

        # Close the modal
        page.keyboard.press("Escape")
        page.wait_for_timeout(1000)

        # Reopen Menu
        page.mouse.click(345, 855)
        page.wait_for_timeout(1500)

        print("5. Clicking on Kisan Coins (Item 6)...")
        # Row 2, Col 2: approx x ~ 155, y ~ 460
        page.mouse.click(155, 460)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/feature_kisan_coins.png')
        print("-> Saved screenshots/feature_kisan_coins.png")

        page.keyboard.press("Escape")
        page.wait_for_timeout(1000)

        # Reopen Menu
        page.mouse.click(345, 855)
        page.wait_for_timeout(1500)

        print("6. Clicking on Live Mandi Prices (Item 12)...")
        # Row 3, Col 4: approx x ~ 350, y ~ 580
        page.mouse.click(350, 580)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/feature_live_mandi.png')
        print("-> Saved screenshots/feature_live_mandi.png")

        browser.close()
        print("All test screenshots captured successfully!")

if __name__ == '__main__':
    main()
