# Security review and QA pipeline

Open **Actions → Skill Exchange AI QA** to find the Selenium, Appium, baseline, security, and summary jobs. Use **Run workflow** for a manual run. The Artifacts area contains a ZIP for each suite. The security ZIP contains two Excel workbooks and three Markdown reports. Each E2E workbook contains 305 cases with execution status.

Local commands from the repository root:

    npm ci --prefix qa-tools --legacy-peer-deps
    export NODE_PATH="$PWD/qa-tools/node_modules"
    node selenium-tests/tests/login-tests.js selenium-results.json
    node qa/report.cjs . selenium
    node load-tests/baseline.cjs baseline-results.json
    node qa/report.cjs . load
    bash security/scans.sh
    node security/review.cjs

For Android, boot a dedicated emulator and run bash qa/run-appium.sh, then node qa/report.cjs . appium. The script starts a local Appium server. See qa/README.md for prerequisites.

Security checks are source review, dependency and secret scan triage, and ordinary GET requests to a loopback static server. In this project the backend is managed Firebase. The checked-in Firestore and Storage rules are review inputs. The job skips live Firebase probes and records tool failures or missing prerequisites. Docker, registry access and vulnerability databases are needed for containerized scanners. The security vulnerability gate exits nonzero for Critical findings, while infrastructure and report-generation errors can fail their own steps.
