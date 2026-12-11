# Skill Exchange AI QA

Run these commands from the repository root with Node.js 26 and Chrome installed. Install the locked tools with `npm ci --prefix qa-tools --legacy-peer-deps`. Selenium Manager provisions the compatible Chrome driver when needed.

PowerShell:

    $env:NODE_PATH = (Resolve-Path qa-tools/node_modules).Path
    node frontend/selenuim-tests/tests/login.test.js selenium-results.json
    node load-tests/baseline.cjs baseline-results.json

For Android, set ANDROID_HOME and JAVA_HOME, start a disposable emulator or connect a dedicated test device, and set ANDROID_SERIAL. Appium may clear app data for that package when creating the test session. Start the server in a second terminal with `npm exec --prefix qa-tools -- appium --address 127.0.0.1 --port 4723`. The locked project includes UiAutomator2. Then run:

    node app/appium-test/appium.test.cjs appium-results.json

The browser suite starts a local server unless QA_WEB_URL is set. QA_APK and APPIUM_URL override the bundled APK and local Appium server. QA_LIMIT bounds the number of validation combinations while still running the five workflow cases. By default each suite runs all 305 cases. Reports preserve failures, infrastructure blocks, and cases excluded by a subset run.

The baseline runs 100 virtual users for 60 seconds against a local static server, cycling through four page assets with a 500 ms think time. It reads each full response. The measured RPS covers the actual elapsed window. No API or hosting capacity is inferred from the loopback measurements.

Put all three JSON output files in one directory, then pass that directory to `node qa/report.cjs .` to produce the three Excel workbooks.