[English](README.md) · **Türkçe**

# DevDock

Yerel geliştirme projelerinin çalıştırma kurallarını tek yerden tanımlamak, servisleri varsayılan ya da özel portta başlatmak, açık/kapalı port ve süreç durumunu görmek ve Terminal.app açmadan canlı çıktıları izlemek için yerel macOS uygulaması.

## Durum

Başlangıç iskeleti (`0.1.0`). Çekirdek kural modelleri ve Swift Package hedefleri hazır; süreç yöneticisi, port tarayıcı ve gömülü terminal/log izleyicisi sonraki aşamada eklenecek.

## Derleme ve Test

```bash
swift build
swift test
swift run DevDock
```

## Belgeler

- [Özellik Planı (`future.tr.md`)](tr/future.tr.md) ([English](future.md))
- [Benzer Uygulamalar & Araştırma (`tr/similar-apps.tr.md`)](tr/similar-apps.tr.md) ([English](docs/similar-apps.md))
- [Mimari](docs/ARCHITECTURE.tr.md) ([English](docs/ARCHITECTURE.md))
- [Değişiklik Günlüğü](CHANGELOG.md)
