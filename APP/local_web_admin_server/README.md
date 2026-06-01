# French Vocabulary Local Web Admin Server

This folder contains the local FastAPI server and React admin console for the
French Vocabulary flashcard system.

## Development

Install or repair local development tools:

```bat
cd APP\local_web_admin_server
install_local_web_env_robust.bat
```

Non-installing script check:

```bat
cd APP\local_web_admin_server
install_local_web_env_robust.bat --check-only --no-pause
```

Backend:

```bat
cd APP\local_web_admin_server
python -m venv .venv
.venv\Scripts\activate
python -m pip install -r backend\requirements.txt
python -m backend.app
```

Frontend:

```bat
cd APP\local_web_admin_server\frontend
npm.cmd install
npm.cmd run dev
```

Combined local start:

```bat
cd APP\local_web_admin_server
start_local_web_admin.bat --prod
start_local_web_admin.bat --dev
start_local_web_admin.bat --prod --no-browser --no-pause
start_local_web_admin.bat --help
```

Production-style local serving:

```bat
cd APP\local_web_admin_server\frontend
npm.cmd run build
cd ..
python -m backend.app
```

Runtime user data is stored outside the project by default:

```text
%LOCALAPPDATA%\FrenchVocabLocalServer\
```

Override it with `FRENCH_VOCAB_SERVER_DATA_DIR`.

Useful server environment variables:

```text
FRENCH_VOCAB_SERVER_HOST=0.0.0.0
FRENCH_VOCAB_SERVER_PORT=8765
FRENCH_VOCAB_SERVER_MDNS_ENABLED=1
FRENCH_VOCAB_SERVER_RELOAD=1
```

The server attempts mDNS discovery as `_french_vocab_server._tcp.local`.
If discovery fails, same-LAN devices can still connect by manually entering the
LAN URL printed at startup or reading `/api/server/info`.
