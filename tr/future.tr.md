[English](../future.md) · **Türkçe**

# DevDock — Özellik Planı

Yerel geliştirme projelerini, port kurallarını, canlı açık/kapalı durumunu ve `Terminal.app` açmadan gömülü terminal çıktılarını yönetmek için planlanan yerel macOS uygulaması (**DevDock**, ana pencere + menü çubuğu).

> **Aşama:** Fikir ve planlama. Doğukan açıkça "uygulayalım" demedikçe yeni kod yazılmaz.

## 1. Proje ve Servis Kuralları

- **Çoklu servisli projeler:** Tek proje altında birden fazla servis tanımlama (ör. `frontend`, `api`, `worker`, `docker`).
- **Varsayılan veya özel port:** Herhangi bir servisi varsayılan portla ya da anlık özel portla başlatma (`PORT` veya özel ortam değişkeni + `{PORT}` komut yer tutucusu).
- **Otomatik kural algılama:** Klasör eklendiğinde (veya `~/Documents/Projects` tarandığında) `package.json`, `pyproject.toml`, `Package.swift` ve `docker-compose.yml` dosyalarından düzenlenebilir kural önerme.
- **Ortam değişkeni ve `.env` desteği:** Servis bazlı ortam değişkenleri ve salt-okunur `.env` önizleme.

## 2. Canlı Port ve Süreç Durumu

- **Açık/kapalı görünümü:** Seçilen projede her servisin anlık durumu (çalışıyor/kapalı/başlıyor/hata), bağlı port, PID, çalışma süresi ve CPU/RAM kullanımı.
- **Port çakışma koruması:** Başlatmadan önce hedef portun dolu olup olmadığını kontrol etme, hangi sürecin kullandığını gösterme ve tek tıkla **Portu boşalt** veya **Boş sonraki portu kullan** sunma.
- **Dışarıdan açılanları algılama:** DevDock dışından (ör. `Terminal.app` veya IDE'den) başlatılmış proje portlarını `lsof` ile algılayıp durum ekranında gösterme.
- **Temiz kapatma:** Servis durdurulduğunda alt süreçlerin yetim kalmaması için süreç grubunu (`SIGTERM` → `SIGKILL`) temiz biçimde sonlandırma.

## 3. Gömülü Terminal ve Log Takibi

- **Servis başına canlı konsol:** `Terminal.app` açmadan her servisin `stdout`/`stderr` çıktısını renkli (ANSI) biçimde uygulama içinde izleme.
- **Bölünmüş görünüm:** 2–3 servisin çıktısını (ör. frontend + backend) yan yana takip etme.
- **Arama ve filtreleme:** Canlı metin arama, `ERROR`/`WARN` filtresi, log temizleme/kopyalama ve tıklanabilir `http://localhost:...` bağlantıları.
- **İsteğe bağlı etkileşimli PTY:** Gerektiğinde `forkpty` tabanlı etkileşimli girdi (`Ctrl+C`, `y/n` onayı, ek komut).

## 4. Hız ve Kullanım Kolaylığı

- **Menü çubuğu hızlı kontrolleri:** Ana pencereyi açmadan çalışan servisleri görme, başlatma/durdurma ve tarayıcıda açma.
- **Toplu başlatma/durdurma:** Tek tıkla bir projenin tüm servislerini sırayla başlatma veya kapatma.
- **Hızlı kısayollar:** Proje klasörünü Finder'da, editörde/IDE'de veya tarayıcıda açma.
- **Yerel macOS tasarımı:** Swift 6, SwiftUI + AppKit, macOS 26+ Liquid Glass, sistem açık/koyu teması, gradyansız düz renkler, EN + TR arayüz.
