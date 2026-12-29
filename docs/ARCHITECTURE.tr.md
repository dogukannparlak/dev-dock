[English](ARCHITECTURE.md) · **Türkçe**

# DevDock Mimarisi

## Genel Bakış

DevDock, Swift 6 ile yazılan (ana pencere + menü çubuğu) bir macOS uygulamasıdır ve iki modülden oluşur:

- `DevDockCore`: Arayüzden bağımsız modeller, kural/port çözümleme, JSON saklama, port ayrıştırma ve süreç yönetimi mantığı (Swift Testing ile test edilir).
- `DevDock`: SwiftUI + AppKit arayüzü (ana pano penceresi, menü çubuğu hızlı kontrolleri, gömülü terminal/log izleyici).

## Planlanan Alt Sistemler

1. **Proje Kaydı (Project Registry)**: `ProjectDefinition` ve `ServiceRule` kayıtlarını `~/Library/Application Support/DevDock/projects.json` altında geriye dönük uyumlu (`decodeIfPresent`) biçimde saklar. `package.json`, `pyproject.toml`, `Package.swift` ve `docker-compose.yml` dosyalarından otomatik kural önerebilir.
2. **Süreç Yöneticisi** servis bazlı başlatma ortamını ve isteğe bağlı port aktarımını çözümler. Yönetilen her süreç grubunu ve çıkış sonucunu izler. Yığın sırası, [özellik planındaki](../tr/future.tr.md) hazır olma ve tamamlanma koşullarıyla ilerler.
3. **Port ve Durum İzleyici** dinleyen TCP soketlerini (`lsof -iTCP -sTCP:LISTEN -nP`) tarar, beklenen dinleyicinin sahipliğini doğrular ve çakışmada tek çalıştırmalık port değişimi veya onaylı durdurma sunar.
4. **Gömülü Terminal ve Log İzleyici** canlı `stdout`/`stderr` çıktısını ANSI renkleriyle bellekteki sınırlı tamponda tutar. Arama, filtreleme ve etkileşimli PTY sonraki aşamadadır.

## İlk uygulama dilimi

- `DevDockCore/Environment` dosya değerlerini veri olarak ayrıştırır ve başlatma ortamını kaynak bilgisiyle çözümler.
- `DevDockCore/Processes` `posix_spawn` ile ayrı süreç grubu başlatır. Yönetilen kapanış tamamlanana kadar grup liderinin kimliğini korur ve sınırlı çıktıyı görünür kılmadan önce dosya değerlerini maskeler.
- `DevDockCore/Ports` `lsof` ile IPv4/IPv6 bağlama kontrollerini birleştirir. Harici durdurma, kimliği belirlenebilen, aynı kullanıcıya ait ve etkileşimli kabuk kökenli geliştirme süreçleriyle sınırlıdır.
- `DevDockCore/Runtime` port ayırma ve yaşam döngüsü geçişlerini tek aktörde yönetir. `DevDock/Workspace` saklama ve sıralı başlatma ekler. `DevDock/Views` pencere ve menü çubuğunda aynı durumu kullanır.
- `DevDockCore/ProjectTransfer` sürümlü dosya modelini, doğrulamayı ve içe aktarma planını yönetir. Dosya pencereleri ve önizleme `DevDock` içinde kalır.
- Yönetilen manifest yolları kayıtlı proje UUID’siyle belirlenir. Bu konumdan içe aktarma planlanırken çalışma kökü proje kaydından alınır.
