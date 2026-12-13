const assert = require("node:assert/strict");
const { chromium } = require("playwright");
const url = process.env.TRACKER_URL || "http://127.0.0.1:4817/";
const key = "shortlist-v1";
async function add(page, company) {
  await page.getByPlaceholder("Company").fill(company);
  await page.getByPlaceholder("Job title").fill("Cloud Engineer");
  await page.locator("form button").click();
}
(async () => {
  const browser = await chromium.launch();
  try {
    const context = await browser.newContext();
    const page = await context.newPage();
    page.setDefaultTimeout(5000);
    await page.goto(url);
    await page.getByText("Remove samples").click();
    await add(page, "Test Company");
    await page.locator("select").selectOption({ label: "Interview" });
    await page.reload();
    assert.match(
      await page.locator("article").nth(1).innerText(),
      /Test Company/,
    );
    await page.setViewportSize({ width: 375, height: 750 });
    assert(await page.evaluate(() => document.body.scrollWidth <= innerWidth));
    page.once("dialog", (dialog) => dialog.accept());
    await page.locator("select").selectOption({ label: "Delete" });
    assert.equal(await page.locator("select").count(), 0);
    assert.match(
      await page.locator("article").first().innerText(),
      /Add an application/,
    );
    console.log(
      "Passed add, move, reload, mobile width, delete, and empty state",
    );
    for (const value of ["{broken", "[null]", '{"wrong":true}']) {
      await page.evaluate(
        ([key, value]) => localStorage.setItem(key, value),
        [key, value],
      );
      await page.reload();
      await add(page, "Unsaved");
      assert.equal(
        await page.evaluate((key) => localStorage.getItem(key), key),
        value,
      );
      assert.match(await page.getByRole("status").innerText(), /untouched/);
    }
    console.log("Preserved three unreadable or malformed records");
    await page.evaluate((key) => localStorage.removeItem(key), key);
    await page.reload();
    const other = await context.newPage();
    await other.goto(url);
    await add(other, "First tab");
    await add(page, "Stale edit");
    assert.match(await page.getByRole("status").innerText(), /Another tab/);
    const saved = await page.evaluate((key) => localStorage.getItem(key), key);
    assert.match(saved, /First tab/);
    assert.doesNotMatch(saved, /Stale edit/);
    console.log("Preserved newer entries after a stale tab tried to write");
    await page.route("**/version", (route) => route.abort());
    await page.reload();
    await page.getByText("Release number unavailable.").waitFor();
    await page.evaluate(() => {
      Storage.prototype.setItem = () => {
        throw new Error("quota");
      };
    });
    await add(page, "No space");
    assert.match(await page.getByRole("status").innerText(), /Could not save/);
    console.log("Handled a failed release request and a storage write error");
  } finally {
    await browser.close();
  }
})();
