[English](../docs/devdock-manifest.md) · **Türkçe**

# Evrensel `devdock.json` Manifest Rehberi

DevDock **veri-odaklı (data-driven)** bir çalıştırıcıdır: yeni bir teknoloji yığını, yerel HTTPS/TLS sertifikası, özel rota (`/panel`, `/docs`), monorepo düzeni veya altyapı adımı için DevDock uygulamasını yeniden derlemek gerekmez. Proje köküne taşınabilir bir `devdock.json` koyup **Proje Manifesti → devdock.json Düzenle** ile doğrudan güncelleyebilirsiniz.

Diskteki `devdock.json` değiştiğinde DevDock penceresi öne geldiği anda otomatik **"İncele ve Eşitle"** şeridi çıkar; manifestteki servis sırası `Hepsini Başlat` sırasına uygulanır, sırlar ve `.env` dosyaları Git dışında kalır.

---

## Şema (`schemaVersion: 1`)

```json
{
  "schemaVersion": 1,
  "name": "Proje Adı",
  "notes": {
    "tr": "DevDock'ta proje ekranının üstünde gösterilecek kısa not.",
    "en": "Short note shown at the top of the project in DevDock."
  },
  "services": [
    {
      "name": "Servis Adı",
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

### Alanlar

| Alan | Tür | Varsayılan | Açıklama |
| --- | --- | --- | --- |
| `schemaVersion` | `int` | *(zorunlu)* | `1` olmalıdır. |
| `name` | `string` | *(zorunlu)* | Projenin DevDock'taki görünen adı. |
| `services` | `array` | *(zorunlu)* | Sıralı servis/iş listesi. `Hepsini Başlat` bu sırayı izler. |
| `name` | `string` | *(zorunlu)* | Proje içinde benzersiz servis adı. |
| `command` | `string` | *(zorunlu)* | Çalıştırılacak kabuk komutu. Etkin port için `{PORT}` kullanılabilir. |
| `workingDirectory` | `string?` | proje kökü | Proje içindeki göreli çalışma dizini (`..` ve mutlak yol kabul edilmez). |
| `kind` | `"service"` \| `"job"` | `"service"` | Uzun süreli sunucu/worker için `"service"`, tek seferlik altyapı/migration için `"job"`. |
| `port` | `int?` | `null` | Beklenen TCP portu (`1`–`65535`). Portsuz worker veya job için yazılmaz. |
| `injectPort` | `bool` | `true` | Etkin portu `portVariable` ortam değişkeniyle aktarır. |
| `portVariable` | `string` | `"PORT"` | `injectPort: true` iken kullanılacak ortam değişkeni adı (ör. `SERVER_PORT`). |
| `autoSelectNextFreePort` | `bool` | `false` | Tekil başlatmada varsayılan port doluysa en yakın boş portu (`+1`) otomatik seçer. |
| `browserTemplate` | `string?` | otomatik | Açık tarayıcı adresi (`http://` veya `https://`, ör. `/panel`, `/docs`). Boşsa DevDock loopback HTTP/HTTPS protokolünü canlı algılar. |
| `readinessPath` | `string?` | `null` | Yerel HTTP/HTTPS sağlık ucu (ör. `/health`). Yerel self-signed TLS destekler ve canlı `Sorunlu` rozetini besler. |
| `readinessLog` | `string?` | `null` | Hazır sayılmadan önce çıktıda beklenecek metin. |
| `startupTimeout` | `int` | `30` | Hazırlık veya iş tamamlanma zaman aşımı (saniye, `1`–`600`). |
| `loadEnvironmentFiles` | `bool` | `false` | Proje kökü ve çalışma dizinindeki `.env` / `.env.local` dosyalarını yükler ve çıktıda maskeler. |
| `interactive` | `bool` | `false` | Klavye girdisi gereken CLI'lar için etkileşimli `forkpty` terminali açar. |

> **Güvenlik kuralı:** `devdock.json` içine sır veya `environment` sözlüğü konmaz. Sırlar `.env` / `.env.local` dosyasında tutulur ve `"loadEnvironmentFiles": true` ile yüklenir.

---

## İsteğe Bağlı `setup` (Eksik Önkoşul Kontrolü ve Kurulumu)

Başlatma öncesinde her adımın `check` komutu çalışır. Çıkış kodu `0` olanlar (zaten kurulu olanlar) atlanır; eksikler varsa **"Kur ve Başlat"** penceresi açılır.

```json
"setup": [
  {
    "name": "Python sanal ortamı",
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

## İsteğe Bağlı `builds` (Sürümlü Build Alma ve Temizlik)

Repo `VERSION` + git commit ile kurulu `.app` sürümünü karşılaştırır; build komutuna `DEVDOCK_VERSION`, `DEVDOCK_DATE`, `DEVDOCK_SHA`, `DEVDOCK_ARTIFACT_NAME` (`{NAME}-v{VERSION}-{DATE}`) ve `DEVDOCK_OUTPUT_DIR` değişkenlerini aktarır; `keepLatest` dışındaki eski çıktıları onaylı temizler.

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

## Evrensel Şablonlar

### 1. HTTPS + Altyapı + Özel Panel Rotası (FastAPI / Uvicorn TLS + Docker)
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

### 2. Tam Yığın Monorepo (`frontend/` + `backend/`)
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

### 3. Sabit Portlu Statik / Vite Sitesi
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
