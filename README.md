# French Vocabulary Flashcards

![Multilingual learning header](docs/assets/multilingual-learning-header.png)

[![CI](https://github.com/wokianc/french-vocabulary-flashcards/actions/workflows/local-quality-gate.yml/badge.svg)](https://github.com/wokianc/french-vocabulary-flashcards/actions/workflows/local-quality-gate.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-iOS%20%7C%20Android-02569B)](APP/mobile_app)
[![FastAPI](https://img.shields.io/badge/FastAPI-local%20server-009688)](APP/local_web_admin_server)

A polished, local-first French noun vocabulary system: a FastAPI/React admin console for building vocabulary libraries, plus a Flutter mobile app for focused flashcard study and offline-friendly progress sync.

The product is intentionally local-first. Your vocabulary content, media, user state, and backups stay on devices you control. The first release targets a desktop local server and phones on the same trusted LAN, with no public cloud backend, marketplace, or TTS fallback.

## Highlights

- **Local content pipeline**: import Excel workbooks and media, validate fixed vocabulary columns, and build mobile library bundles.
- **Mobile study experience**: compact Flutter flashcards for French nouns with Chinese and English helper text.
- **Included study assets**: vocabulary workbooks and image assets are published under `Study Files/` with Git LFS.
- **Separated data model**: content libraries and user learning state are stored independently.
- **Sync discipline**: per-user state sync uses stable `card_key` values, latest-`updated_at` conflict resolution, and 30-day sessions.
- **Operational safety**: local/LAN network boundaries, guarded backup restore, path traversal defenses, and secret-redacted logs.

## Architecture

```mermaid
flowchart LR
    A["Excel + Media"] --> B["React Admin Console"]
    B --> C["FastAPI Local Server"]
    C --> D["SQLite Content + User State"]
    C --> E["Library Bundle"]
    E --> F["Flutter Mobile App"]
    F --> C
```

## Repository Layout

```text
APP/
  local_web_admin_server/   FastAPI server and React/Vite admin console
  mobile_app/               Flutter mobile client
docs/                       Product specs, architecture, testing, security notes
Study Files/                Vocabulary and grammar source assets tracked with Git LFS
scripts/                    Project checks and local automation
.github/                    CI, Copilot instructions, issue templates
```

Detailed specs:

- `docs/specs/local_web_admin_server_codex_spec_detailed_v2.md`
- `docs/specs/mobile_app_codex_spec_detailed_v2.md`

## Quick Start

Run repository checks:

```bash
python scripts/check_template.py
python scripts/check_app_clean.py APP
```

Start the Web/Admin backend:

```bash
cd APP/local_web_admin_server
python -m venv .venv
. .venv/Scripts/activate  # Windows PowerShell: .venv\Scripts\Activate.ps1
python -m pip install -r backend/requirements.txt
python -m backend.app
```

Start the admin frontend:

```bash
cd APP/local_web_admin_server/frontend
npm install
npm run dev
```

Run mobile checks:

```bash
cd APP/mobile_app
flutter analyze
flutter test
```

## Configuration

Use `.env.example` as the reference for local overrides. Runtime data is stored outside the repository by default.

Common server variables:

- `FRENCH_VOCAB_SERVER_HOST`
- `FRENCH_VOCAB_SERVER_PORT`
- `FRENCH_VOCAB_SERVER_DATA_DIR`
- `FRENCH_VOCAB_SERVER_MDNS_ENABLED`
- `FRENCH_VOCAB_CORS_ORIGINS`

Never commit real `.env` files, SQLite databases, media imports, backups, Android keystores, or signing passwords.

## Verification

Full local gate:

```bash
python scripts/run_local_quality_gate.py --install-frontend
```

Focused checks:

```bash
cd APP/local_web_admin_server/backend
python -m pytest

cd ../frontend
npm run lint
npm run typecheck
npm run test
npm run build

cd ../../mobile_app
flutter analyze
flutter test
```

## Project Status

This repository is an early local-first product implementation with active Web/Admin, backend, mobile, sync, and QA documentation. See `docs/PROJECT_STATE.md`, `docs/ARCHITECTURE.md`, and `docs/TESTING.md` for deeper engineering status.

## Contributing

Contributions are welcome. Please read `CONTRIBUTING.md`, keep changes focused, and include verification commands in pull requests.

## License

MIT. See `LICENSE`.
