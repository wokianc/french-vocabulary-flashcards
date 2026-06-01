# Contributing

Thanks for helping improve French Vocabulary Flashcards.

## Development Rules

- Keep software code under `APP/`.
- Keep generated files, local databases, logs, media uploads, and secrets out of git.
- Read `AGENTS.md` and the relevant module spec before changing behavior.
- Prefer focused changes with tests that match the touched layer.

## Checks

Run the relevant checks before opening a pull request:

```bash
python scripts/check_template.py
python scripts/check_app_clean.py APP
```

For Web/Admin changes:

```bash
cd APP/local_web_admin_server/backend
python -m pytest

cd ../frontend
npm run lint
npm run typecheck
npm run test
npm run build
```

For mobile changes:

```bash
cd APP/mobile_app
flutter analyze
flutter test
```

## Pull Requests

Include a short summary, verification commands, and any known limitations. Do not include private learning data, `.env` files, keystores, local SQLite databases, or generated build artifacts.
