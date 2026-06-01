# Generated Artifacts And Backup

This project keeps software source under `APP/`, but some toolchains still
create local generated output inside their own project folders. These paths are
not source code and should not be backed up as project content.

## Generated Paths

The following paths are safe to remove and can be regenerated:

- `APP/mobile_app/build/`
- `APP/mobile_app/.dart_tool/`
- `APP/mobile_app/android/.gradle/`
- `APP/mobile_app/.plugin_symlinks/`
- `APP/mobile_app/ios/Pods/`
- `APP/mobile_app/ios/.symlinks/`
- `APP/mobile_app/*/Flutter/ephemeral/`
- `APP/local_web_admin_server/frontend/node_modules/`
- `APP/local_web_admin_server/frontend/dist/`
- `APP/local_web_admin_server/.venv/`
- `APP/local_web_admin_server/.pytest_cache/`

They are build outputs, package installs, or local tool caches. They can become
large after Flutter, Android, frontend, or pytest verification runs.

## Agent Rule

AI work products such as screenshots, long logs, temporary virtual
environments, copied test worktrees, generated datasets, and one-off scripts
must stay outside `APP/`, under:

```text
../AI Work Temp/<current project folder>/
```

If a tool must generate build output inside `APP/` because Flutter, Gradle, npm,
or Vite requires it, the agent must treat it as transient and clean it before a
handoff or before the user backs up the folder.

## Run Toolchains Outside APP lang

For AI verification and temporary server runs, prefer these wrappers. They copy
the relevant app into `../AI Work Temp/<current project folder>/`, redirect npm,
Pub, and Gradle caches there, and leave source `APP/` clean.

Frontend build/test examples:

```powershell
.\scripts\run_frontend_temp.ps1 -NpmArgs @("run", "build")
.\scripts\run_frontend_temp.ps1 -NpmArgs @("run", "lint")
.\scripts\run_frontend_temp.ps1 -NpmArgs @("run", "typecheck")
```

Flutter examples:

```powershell
.\scripts\run_mobile_temp.ps1 -FlutterArgs analyze
.\scripts\run_mobile_temp.ps1 -FlutterArgs test
.\scripts\run_mobile_temp.ps1 -FlutterArgs @("build", "apk", "--debug")
```

Temporary Web/Admin server with frontend `dist` outside the project tree:

```powershell
.\scripts\start_web_server_temp.ps1 -Port 8765
```

The backend supports `FRENCH_VOCAB_FRONTEND_DIST_DIR` so production frontend
assets can be served from the temp folder instead of
`APP/local_web_admin_server/frontend/dist/`.

## Cleanup

Dry run:

```bat
python scripts\clean_app_generated.py
```

Apply cleanup:

```bat
python scripts\clean_app_generated.py --apply
```

Make aliases:

```bash
make generated-clean-check
make clean-generated
```

## Slim Backup

On Windows, use the slim backup wrapper instead of copying the project folder
blindly:

```powershell
.\scripts\backup_project_slim.ps1 -Destination "D:\Backup\APP lang"
```

This excludes generated dependency/build/cache directories while keeping source,
tests, specs, docs, scripts, and project control files.

Use `-Mirror` only when the destination is dedicated to this project backup:

```powershell
.\scripts\backup_project_slim.ps1 -Destination "D:\Backup\APP lang" -Mirror
```
