import time
from playwright.sync_api import sync_playwright

def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(channel='chrome', headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        print("Navigating to http://localhost:8085 ...")
        page.goto('http://localhost:8085')
        page.wait_for_timeout(3500)
        
        # 1. Switch to Registration Tab (x=293, y=228)
        print("Switching to Registration Tab...")
        page.mouse.click(293, 228)
        page.wait_for_timeout(1500)
        
        page.screenshot(path='screenshots/reg_step1_form.png')
        print("Saved reg_step1_form.png")
        
        # 2. Click 'Send OTP' button (at x=206, y=755)
        print("Clicking Send OTP button...")
        page.mouse.click(206, 755)
        page.wait_for_timeout(3500)
        
        page.screenshot(path='screenshots/reg_step1_clean.png')
        print("Saved reg_step1_clean.png")
        
        # 3. Click Verify OTP button (at x=206, y=895 or 755)
        print("Clicking Verify OTP button...")
        page.mouse.click(206, 895)
        page.wait_for_timeout(2500)
        
        page.screenshot(path='screenshots/reg_step2_clean.png')
        print("Saved reg_step2_clean.png")
        
        # 4. Step 2: Fill MPIN fields (Field 1 at y=472, Field 2 at y=575)
        print("Filling MPIN fields...")
        page.mouse.click(206, 472)
        page.wait_for_timeout(300)
        page.keyboard.type('1234')
        
        page.mouse.click(206, 575)
        page.wait_for_timeout(300)
        page.keyboard.type('1234')
        page.wait_for_timeout(500)
        
        page.screenshot(path='screenshots/reg_step2_filled.png')
        print("Saved reg_step2_filled.png")
        
        # Click Save MPIN button at y=655
        print("Clicking Save MPIN...")
        page.mouse.click(206, 655)
        page.wait_for_timeout(2500)
        
        page.screenshot(path='screenshots/reg_step3_clean.png')
        print("Saved reg_step3_clean.png")
        
        # Scroll down to display all farm chips, slider, and custom crop button
        print("Scrolling Step 3...")
        page.mouse.wheel(0, 450)
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/reg_step3_scrolled.png')
        print("Saved reg_step3_scrolled.png")
        
        # 5. Click Complete Registration button
        # In scrolled view, complete button is near bottom around y=760
        print("Clicking Complete Registration (Path A)...")
        page.mouse.click(206, 760)
        page.wait_for_timeout(5000)
        
        page.screenshot(path='screenshots/reg_completed_clean.png')
        print("Saved reg_completed_clean.png")
        
        browser.close()
        print("All steps completed successfully!")

if __name__ == '__main__':
    main()
