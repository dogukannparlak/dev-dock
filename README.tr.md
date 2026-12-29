[English](README.md) · **Türkçe**

# DevDock

Yerel geliştirme projelerinin çalıştırma kurallarını tek yerden tanımlamak, servisleri varsayılan ya da özel portta başlatmak, açık/kapalı port ve süreç durumunu görmek ve Terminal.app açmadan canlı çıktıları izlemek için yerel macOS uygulaması.

## Durum

İlk MVP diliminde elle proje ve servis tanımlama, başlatma/durdurma/yeniden başlatma, sıralı yığın, TCP çakışması çözümü, isteğe bağlı `.env` yükleme ve maskeli konsol çıktısı var. Ana pencere ve menü çubuğu aynı servis durumunu kullanır.

1. `swift run DevDock` ile açıp **Proje Ekle** üzerinden yerel klasörü seçin.
2. **Servis Ekle** ile komut girin. Sunucu için varsayılan ve tek çalıştırmalık TCP portu seçilebilir. Worker ve tek seferlik işler portsuz çalışabilir.
3. Proje ve servis dosyalarını dahil etmek için **.env ve .env.local dosyalarını yükle** seçeneğini açın. **Ortamı Önizle** kaynakları maskeli değerlerle gösterir.

Komutlar etkileşimsiz zsh’da DevDock’un ortamını devralır. Özel `PATH` için servisin gizli olmayan ortam ayarları kullanılabilir. Proje kuralları Application Support altında saklanır. Otomatik içe aktarma önerileri, ayrı harici dinleyici panosu ve renkli ANSI/etkileşimli terminal çıktısı sonraki uygulama işleridir.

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

## Proje manifesti

**Proje Manifesti** menüsünden **Yönetilen Manifesti Finder’da Göster** seçeneğini açın. İlk kullanımda dosyayı önizleyip kaydedin. Sonraki açılışlarda mevcut dosya düzenlenmek üzere Finder’da gösterilir. Her kayıtlı projenin ayrı dosyası `~/Library/Application Support/DevDock/Manifests/<proje-kimliği>/devdock.json` konumundadır. Düzenlemeden sonra **Yönetilen Manifest Değişikliklerini Önizle** ile değişiklikleri inceleyip kaydedin. Göreli çalışma dizinleri kayıtlı proje kökünden çözülür. Kaydetme servis başlatmaz.

**JSON İçe Aktar** ile dosyayı seçin, proje ve servis değişikliklerini inceleyin, ardından **Değişiklikleri Kaydet** ile onaylayın. Yönetilen klasör dışındaki dosyalarda, dosyanın bulunduğu klasör proje kökü olur. Servisler kimlik varsa kimlikle, yoksa tam adla eşleşir. Mevcut sıra ve dosyada yer almayan servisler korunur. İçe aktarma servis başlatmaz.

**JSON Dışa Aktar**, kaydetmeden önce dosyanın tamamını gösterir. Yerel ortam değerleri, env dosyaları, geçici port seçimleri, mutlak proje yolları ve loglar dosyaya girmez. Taşınabilir alanlarda bilinen bir yerel ortam değeri bulunursa dışa aktarma durur. Komuta doğrudan yazılmış kimlik bilgilerini önizlemede kontrol edin.

```json
{
  "schemaVersion": 1,
  "name": "Sample",
  "services": [
    { "name": "Web", "command": "npm run dev -- --port {PORT}", "port": 5173 }
  ]
}
```

İsteğe bağlı servis alanları `id` (UUID), `workingDirectory` (proje köküne göre), `port`, `kind` (`service` veya `job`), `injectPort` (varsayılan `true`), `portVariable` (varsayılan `PORT`), `loadEnvironmentFiles` (varsayılan `false`) ve `startupTimeout` (varsayılan 30 saniye). Belirtilmeyen taşınabilir alanlar manifest varsayılanlarını kullanır. Mevcut yerel ayarlar korunur.
