import os
import time
from playwright.sync_api import sync_playwright

os.makedirs('screenshots', exist_ok=True)

def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(viewport={'width': 412, 'height': 890}, device_scale_factor=2)
        page = context.new_page()

        print("1. Opening Landing Screen at http://localhost:8085/#/farmer...")
        page.goto('http://localhost:8085/#/farmer')
        page.wait_for_timeout(4500)
        page.screenshot(path='screenshots/all_services_landing_01.png')
        print("-> Saved screenshots/all_services_landing_01.png")

        # Scroll down slightly to center the All Services grid
        page.mouse.wheel(0, 240)
        page.wait_for_timeout(1000)
        page.screenshot(path='screenshots/all_services_grid_centered.png')
        print("-> Saved screenshots/all_services_grid_centered.png")

        # Service Card 1: Farmer Cockpit (Row 1, Col 1)
        # In a 3-col grid (width 412, padding 16):
        # Col 1 center ~ x=75, Col 2 center ~ x=206, Col 3 center ~ x=337
        # Row 1 is approx y ~ 370-430 after scroll
        print("2. Clicking Farmer Cockpit (Col 1, Row 1)...")
        page.mouse.click(80, 420)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/service_01_farmer_cockpit.png')
        print("-> Saved screenshots/service_01_farmer_cockpit.png")

        # Close sheet
        page.keyboard.press("Escape")
        page.wait_for_timeout(1000)

        # Service Card 2: My Crops (Col 2, Row 1)
        print("3. Clicking My Crops (Col 2, Row 1)...")
        page.mouse.click(206, 420)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/service_02_my_crops.png')
        print("-> Saved screenshots/service_02_my_crops.png")

        # Close sheet
        page.keyboard.press("Escape")
        page.wait_for_timeout(1000)

        # Service Card 3: AI Crop Plan (Col 3, Row 1)
        print("4. Clicking AI Crop Plan (Col 3, Row 1)...")
        page.mouse.click(335, 420)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/service_03_ai_crop_plan.png')
        print("-> Saved screenshots/service_03_ai_crop_plan.png")

        # Close sheet
        page.keyboard.press("Escape")
        page.wait_for_timeout(1000)

        # Service Card 4: AI Crop Doctor (Col 1, Row 2)
        print("5. Clicking AI Crop Doctor (Col 1, Row 2)...")
        page.mouse.click(80, 560)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/service_04_ai_crop_doctor.png')
        print("-> Saved screenshots/service_04_ai_crop_doctor.png")

        # Close sheet
        page.keyboard.press("Escape")
        page.wait_for_timeout(1000)

        # Service Card 5: Live Mandi Prices (Col 2, Row 2)
        print("6. Clicking Live Mandi Prices (Col 2, Row 2)...")
        page.mouse.click(206, 560)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/service_05_live_mandi_prices.png')
        print("-> Saved screenshots/service_05_live_mandi_prices.png")

        # Close sheet
        page.keyboard.press("Escape")
        page.wait_for_timeout(1000)

        # Service Card 6: Sell Produce Lots (Col 3, Row 2)
        print("7. Clicking Sell Produce Lots (Col 3, Row 2)...")
        page.mouse.click(335, 560)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/service_06_sell_produce_lots.png')
        print("-> Saved screenshots/service_06_sell_produce_lots.png")

        # Close sheet
        page.keyboard.press("Escape")
        page.wait_for_timeout(1000)

        # Click "See all" next to All Services: top right of section header
        print("8. Clicking 'See all' next to All Services...")
        page.mouse.click(370, 310)
        page.wait_for_timeout(2000)
        page.screenshot(path='screenshots/service_07_all_services_hub.png')
        print("-> Saved screenshots/service_07_all_services_hub.png")

        browser.close()
        print("All screenshots captured successfully!")

if __name__ == '__main__':
    main()
