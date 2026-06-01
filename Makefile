.PHONY: agent-check app-clean-check clean-generated generated-clean-check frontend-build-temp mobile-analyze-temp strict-check ecc-check

agent-check:
	python scripts/check_template.py

strict-check:
	python scripts/check_template.py --strict

app-clean-check:
	python scripts/check_app_clean.py APP

generated-clean-check:
	python scripts/clean_app_generated.py

clean-generated:
	python scripts/clean_app_generated.py --apply

frontend-build-temp:
	powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File scripts/run_frontend_temp.ps1 -NpmArgs run,build

mobile-analyze-temp:
	powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File scripts/run_mobile_temp.ps1 -FlutterArgs analyze


ecc-check:
	@echo "Run ECC_MENU.bat daily on Windows for full ECC validation."

project-check:
	python scripts/check_template.py
