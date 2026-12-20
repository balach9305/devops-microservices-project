import json
import os
import time
import urllib.request
from pathlib import Path

import pytest
from selenium import webdriver
from selenium.webdriver.chrome.options import Options


REPORT_DIR = Path(os.getenv("REPORT_DIR", "/reports"))


@pytest.fixture
def browser():
    REPORT_DIR.mkdir(parents=True, exist_ok=True)

    # Wait for Selenium to become ready
    deadline = time.time() + 180

    while True:
        try:
            with urllib.request.urlopen(
                "http://selenium:4444/status",
                timeout=5
            ) as response:

                status = json.load(response)

                if status["value"]["ready"]:
                    break

        except Exception:
            pass

        if time.time() >= deadline:
            pytest.fail("Selenium did not become ready")

        time.sleep(3)

    options = Options()
    options.page_load_strategy = "eager"
    options.add_argument("--headless=new")
    options.add_argument("--window-size=1280,900")

    driver = webdriver.Remote(
        command_executor="http://selenium:4444",
        options=options
    )

    driver.set_page_load_timeout(45)

    yield driver

    driver.quit()


@pytest.hookimpl(hookwrapper=True)
def pytest_runtest_makereport(item, call):
    outcome = yield
    report = outcome.get_result()

    if report.when == "call" and report.failed:
        driver = item.funcargs.get("browser")

        if driver:
            filename = REPORT_DIR / f"failed-{item.name}.png"

            try:
                driver.save_screenshot(str(filename))
            except Exception as error:
                print(f"Screenshot capture failed: {error}")
