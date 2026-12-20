import os
from pathlib import Path

from selenium.webdriver.common.by import By
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC


REPORT_DIR = Path(os.getenv("REPORT_DIR", "/reports"))

VOTE_URL = "http://vote/"
RESULT_URL = "http://result/"


def screenshot(browser, name):
    browser.save_screenshot(
        str(REPORT_DIR / f"{name}.png")
    )


def open_vote_page(browser):
    browser.get(VOTE_URL)

    WebDriverWait(browser, 60).until(
        EC.element_to_be_clickable((By.ID, "a"))
    )


def cast_vote(browser, choice):
    open_vote_page(browser)

    WebDriverWait(browser, 60).until(
        EC.element_to_be_clickable((By.ID, choice))
    ).click()


def wait_for_results(browser, total, cats, dogs):
    browser.get(RESULT_URL)

    expected_total = (
        "No votes yet" if total == 0
        else f"{total} vote" if total == 1
        else f"{total} votes"
    )

    def correct_results(driver):
        try:
            total_text = driver.find_element(
                By.ID, "result"
            ).text.strip()

            cat_text = driver.find_element(
                By.CSS_SELECTOR, ".cats .stat"
            ).text.strip()

            dog_text = driver.find_element(
                By.CSS_SELECTOR, ".dogs .stat"
            ).text.strip()

            cat_percent = float(cat_text.rstrip("%"))
            dog_percent = float(dog_text.rstrip("%"))

            return (
                total_text == expected_total
                and abs(cat_percent - cats) < 0.1
                and abs(dog_percent - dogs) < 0.1
            )

        except Exception:
            return False

    WebDriverWait(browser, 90).until(correct_results)


def test_voting_page(browser):
    open_vote_page(browser)

    assert browser.find_element(By.ID, "a").text.strip().lower() == "tigers"
    assert browser.find_element(By.ID, "b").text.strip().lower() == "dogs"

    assert browser.get_cookie("voter_id") is not None

    screenshot(browser, "01-voting-page")


def test_result_page(browser):
    browser.get(RESULT_URL)

    WebDriverWait(browser, 60).until(
        EC.visibility_of_element_located((By.ID, "result"))
    )

    assert "Cats" in browser.page_source
    assert "Dogs" in browser.page_source

    screenshot(browser, "02-result-page")


def test_complete_voting_workflow(browser):

    # First user votes for Cats
    cast_vote(browser, "a")

    voter = browser.get_cookie("voter_id")["value"]

    wait_for_results(browser, 1, 100, 0)

    screenshot(browser, "03-first-vote")


    # Same user changes vote to Dogs
    cast_vote(browser, "b")

    assert browser.get_cookie("voter_id")["value"] == voter

    wait_for_results(browser, 1, 0, 100)

    screenshot(browser, "04-changed-vote")


    # Simulate a second user
    open_vote_page(browser)
    browser.delete_all_cookies()

    cast_vote(browser, "a")

    second_voter = browser.get_cookie("voter_id")["value"]

    assert second_voter != voter

    wait_for_results(browser, 2, 50, 50)

    screenshot(browser, "05-final-results")
