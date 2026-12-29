**English** · [Türkçe](../tr/devdock-manifest.tr.md)

# Universal `devdock.json` Manifest Reference

DevDock is a **data-driven runner**: you do not need to update DevDock itself to adapt to a new stack, TLS setup, custom route, monorepo layout, or infrastructure step. Place a portable `devdock.json` file at the root of any project and edit it directly from **Project Manifest → Edit devdock.json**.

When `devdock.json` changes on disk, DevDock automatically surfaces a **Review & Sync** banner when the app becomes active, applying the exact service order defined in the manifest while keeping secrets and local `.env` files out of Git.

---

## Schema (`schemaVersion: 1`)

```json
{
  "schemaVersion": 1,
  "name": "My Project",
  "notes": {
    "en": "Short note shown at the top of the project in DevDock.",
    "tr": "DevDock'ta proje ekranının üstünde gösterilecek kısa not."
  },
  "services": [
    {
      "name": "Service Name",
      "command": "npm run dev -- --port {PORT}",
      "workingDirectory": "frontend",
      "kind": "service",
      "port": 5173,
      "injectPort": true,
      "portVariable": "PORT",
      "autoSelectNextFreePort": false,
      "browserTemplate": "http://localhost:{PORT}",
      "readinessPath": "/health",
      "readinessLog": "ready in",
      "startupTimeout": 30,
      "loadEnvironmentFiles": false,
      "interactive": false
    }
  ]
}
```

### Field Reference

| Field | Type | Default | Description |
| --- | --- | --- | --- |
| `schemaVersion` | `int` | *(required)* | Must be `1`. |
| `name` | `string` | *(required)* | Project display name in DevDock. |
| `services` | `array` | *(required)* | Ordered list of services/jobs. `Start All` runs them in this exact order. |
| `name` | `string` | *(required)* | Unique service name within the project. |
| `command` | `string` | *(required)* | Shell command to run. Use `{PORT}` to interpolate the active port. |
| `workingDirectory` | `string?` | project root | Relative directory inside the project (no `..` or absolute paths). |
| `kind` | `"service"` \| `"job"` | `"service"` | `"service"` for long-running servers/workers; `"job"` for one-shot setup/migrations/infra. |
| `port` | `int?` | `null` | Expected TCP port (`1`–`65535`). Omit for portless workers or jobs. |
| `injectPort` | `bool` | `true` | Pass the active port via `portVariable` env var. |
| `portVariable` | `string` | `"PORT"` | Environment variable name used when `injectPort` is `true` (e.g. `SERVER_PORT`). |
| `autoSelectNextFreePort` | `bool` | `false` | Automatically pick the next free port (`+1`) when the default port is occupied (standalone runs). |
| `browserTemplate` | `string?` | auto-detected | Explicit browser URL (`http://` or `https://`, custom path like `/panel` or `/docs`). If omitted, DevDock probes loopback HTTP/HTTPS automatically. |
| `readinessPath` | `string?` | `null` | Local HTTP/HTTPS health endpoint (e.g. `/health`). Supports loopback self-signed TLS and drives live `Degraded` badges. |
| `readinessLog` | `string?` | `null` | Wait until stdout/stderr contains this literal text before marking Ready. |
| `startupTimeout` | `int` | `30` | Seconds (`1`–`600`) to wait for readiness or job completion. |
| `loadEnvironmentFiles` | `bool` | `false` | Load `.env` and `.env.local` from project root and working directory with automatic log redaction. |
| `interactive` | `bool` | `false` | Run inside a `forkpty` interactive terminal (for prompts / `Ctrl+C`). |

> **Security rule:** Never put secrets or an `environment` map in `devdock.json`. Keep secrets in `.env` / `.env.local` and set `"loadEnvironmentFiles": true`.

---

## Optional `setup` (Idempotent Prerequisites)

Each step runs `check` before launch. Steps that return exit code `0` are skipped; missing steps trigger an **Install & Start** prompt.

```json
"setup": [
  {
    "name": "Python virtual environment",
    "check": "test -x .venv/bin/python",
    "install": "python3 -m venv .venv && .venv/bin/pip install -r requirements.txt"
  },
  {
    "name": "Docker / OrbStack",
    "check": "docker info >/dev/null 2>&1",
    "openApp": "/Applications/OrbStack.app"
  }
]
```

## Optional `builds` (Versioned Artifacts & Cleanup)

Tracks repo `VERSION` + git commit vs installed `.app`, exports `DEVDOCK_VERSION`, `DEVDOCK_DATE`, `DEVDOCK_SHA`, `DEVDOCK_ARTIFACT_NAME` (`{NAME}-v{VERSION}-{DATE}`), and `DEVDOCK_OUTPUT_DIR`, and offers confirmed pruning beyond `keepLatest`.

```json
"builds": [
  {
    "name": "Release macOS App",
    "command": "./scripts/install.sh",
    "outputDir": "dist/builds",
    "artifactPattern": "{NAME}-v{VERSION}-{DATE}",
    "installedAppPath": "/Applications/DevDock.app",
    "versionFile": "VERSION",
    "keepLatest": 3
  }
]
```

---

## Universal Templates

### 1. HTTPS + Infrastructure + Custom Panel Route (e.g. FastAPI / Uvicorn TLS + Docker)
```json
{
  "schemaVersion": 1,
  "name": "A.R.E.S.",
  "services": [
    {
      "name": "Local infrastructure",
      "command": "make infra-up",
      "kind": "job",
      "injectPort": false,
      "startupTimeout": 60
    },
    {
      "name": "Local server",
      "command": "SERVER_HOST=127.0.0.1 make server",
      "port": 8000,
      "injectPort": true,
      "portVariable": "SERVER_PORT",
      "browserTemplate": "https://localhost:{PORT}/panel",
      "readinessPath": "/health",
      "startupTimeout": 120
    }
  ]
}
```

### 2. Full-Stack Monorepo (`frontend/` + `backend/`)
```json
{
  "schemaVersion": 1,
  "name": "Fullstack App",
  "services": [
    {
      "name": "Backend API",
      "workingDirectory": "backend",
      "command": ".venv/bin/uvicorn main:app --host 127.0.0.1 --port {PORT}",
      "port": 8000,
      "readinessPath": "/health",
      "browserTemplate": "http://localhost:{PORT}/docs",
      "loadEnvironmentFiles": true
    },
    {
      "name": "Frontend",
      "workingDirectory": "frontend",
      "command": "pnpm run dev -- --port {PORT}",
      "port": 5173,
      "autoSelectNextFreePort": true
    }
  ]
}
```

### 3. Static / Vite Site with Fixed Port
```json
{
  "schemaVersion": 1,
  "name": "Docs Site",
  "services": [
    {
      "name": "Vite dev server",
      "command": "npm run dev -- --strictPort",
      "port": 5174,
      "injectPort": false,
      "startupTimeout": 60
    }
  ]
}
```
