[English](ARCHITECTURE.md) · **Türkçe**

# DevDock Mimarisi

## Genel Bakış

DevDock, Swift 6 ile yazılan (ana pencere + menü çubuğu) bir macOS uygulamasıdır ve iki modülden oluşur:

- `DevDockCore`: Arayüzden bağımsız modeller, kural/port çözümleme, JSON saklama, port ayrıştırma ve süreç yönetimi mantığı (Swift Testing ile test edilir).
- `DevDock`: SwiftUI + AppKit arayüzü (ana pano penceresi, menü çubuğu hızlı kontrolleri, gömülü terminal/log izleyici).

## Planlanan Alt Sistemler

1. **Proje Kaydı (Project Registry)**: `ProjectDefinition` ve `ServiceRule` kayıtlarını `~/Library/Application Support/DevDock/projects.json` altında geriye dönük uyumlu (`decodeIfPresent`) biçimde saklar. `package.json`, `pyproject.toml`, `Package.swift` ve `docker-compose.yml` dosyalarından otomatik kural önerebilir.
2. **Süreç Yöneticisi (Process Runner)**: Servisleri kullanıcının giriş kabuğunda (`zsh -lc`) başlatır; `PORT` (veya özel ortam değişkeni) enjekte eder, `{PORT}` yer tutucusunu çözer ve alt süreçlerin yetim kalmaması için süreç grubunu (`SIGTERM` → `SIGKILL`) temiz biçimde kapatır.
3. **Port ve Durum İzleyici (Port & Status Monitor)**: Dinleyen TCP portlarını (`lsof -iTCP -sTCP:LISTEN -nP`) tarayarak proje bazında neyin açık neyin kapalı olduğunu gösterir, başlatma öncesi port çakışmasını yakalar ve tek tıkla "portu boşalt" ya da "boş sonraki portu seç" sunar.
4. **Gömülü Terminal / Log İzleyici (Log Streamer)**: `Pipe` veya sözde terminal (`forkpty`) ile canlı `stdout`/`stderr` çıktısını renkli (ANSI) biçimde gösterir; arama, filtreleme ve gerekirse etkileşimli girdi sağlar.
