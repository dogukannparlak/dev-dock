[English](../future.md) · **Türkçe**

# DevDock — Özellik Planı

Yerel geliştirme projelerini, port kurallarını, canlı açık/kapalı durumunu ve `Terminal.app` açmadan gömülü terminal çıktılarını yönetmek için planlanan yerel macOS uygulaması (**DevDock**, ana pencere + menü çubuğu) için ayrıntılı özellik tanımı.

> **Aşama:** Fikir ve planlama. Doğukan açıkça "uygulayalım" demedikçe uygulama kodu yazılmaz.

## Özellik Özeti

| Alan | Özellik | Amaç |
| --- | --- | --- |
| **Kurallar** | Çoklu servis kuralı | `frontend`, `api`, `worker`, `docker` vb. servisleri tek projede toplama |
| **Kurallar** | Varsayılan veya özel port | Varsayılan portla ya da anlık özel portla başlatma (`PORT` / `{PORT}`) |
| **Kurallar** | Otomatik kural algılama | `package.json`, `pyproject.toml`, `Package.swift`, `docker-compose.yml` içinden komut önerme |
| **Kurallar** | Ortam değişkeni ve `.env` | Servis bazlı ortam değişkeni + güvenli `.env` önizleme |
| **Durum ve Port** | Açık/kapalı görünümü | Servis bazında durum, port, PID, CPU/RAM ve çalışma süresi |
| **Durum ve Port** | Port çakışma koruması | Başlatmadan önce dolu portu uyarma, kullananı gösterme, portu boşaltma veya boş sonraki portu seçme |
| **Durum ve Port** | Dışarıdan açılanları görme | DevDock dışından açılmış proje portlarını `lsof` ile algılama |
| **Durum ve Port** | Temiz kapatma | Alt süreç yetim kalmadan tüm süreç grubunu (`SIGTERM` → `SIGKILL`) kapatma |
| **Terminal** | Gömülü konsol ve loglar | Renkli canlı `stdout`/`stderr`, bölünmüş görünüm, arama/filtre, isteğe bağlı PTY |
| **İş Akışı** | Menü çubuğu hızlı kontrolü | Ana pencereyi açmadan çalışan projeleri görme ve başlat/durdur/tarayıcıda aç |
| **İş Akışı** | Grup başlatma (Profile / Stack) | Projenin tüm servislerini sırayla başlatma veya tek tıkla durdurma |
| **İş Akışı** | Hızlı kısayollar ve tarayıcı | Finder/IDE/tarayıcıda açma; `~/Documents/Projects` tarayıp tek tıkla içe aktarma |

---

## 1. Proje ve Servis Kuralları

### Çoklu servis kuralı
- Tek bir proje kaydı altında birden fazla bağımsız servis tanımlanabilir (ör. `frontend`, `api`, `worker`, `docker`, `db`).
- Her servis kendi görünen adını, çalıştırma komutunu, isteğe bağlı göreli çalışma klasörünü (ör. `web/`, `backend/`), başlatma sırası önceliğini ve isteğe bağlı yerel adresini (`http://localhost:{PORT}`) taşır.
- Servisler tek tek ya da proje yığını (stack) hâlinde başlatılıp durdurulabilir.

### Varsayılan veya özel port
- Her servis için bir **varsayılan port** (ör. `3000`, `8000`, `5173`) tanımlanır; ayrıca başlatma sırasında proje kartından veya başlatma penceresinden anlık **özel port** girilebilir.
- Port aktarımı iki yolu birden destekler:
  1. **Ortam değişkeni:** Varsayılan olarak `PORT=<port>` (veya `VITE_PORT`, `API_PORT` gibi özel bir değişken adı) enjekte eder.
  2. **Komut yer tutucusu:** Komut içindeki `{PORT}` ifadesini seçilen portla değiştirir (ör. `uvicorn app:app --port {PORT}` veya `npm run dev -- --port {PORT}`).
- Tek tıkla varsayılan porta dönülebilir veya girilen özel port yeni varsayılan olarak kaydedilebilir.

### Otomatik kural algılama
- Bir proje klasörü seçildiğinde (veya klasör tarayıcısından içe aktarıldığında) bilinen yapılandırma dosyaları incelenerek düzenlenebilir başlatma kuralları önerilir:
  - `package.json` — `scripts` (`dev`, `start`, `preview`, `serve`) komutlarını okur ve lock dosyalarından paket yöneticisini (`pnpm`, `bun`, `yarn`, `npm`) algılar.
  - `pyproject.toml` / `requirements.txt` — `uvicorn`, `fastapi`, `flask`, `django` (`manage.py`), `streamlit` veya yerel `.venv` giriş noktalarını algılar.
  - `Package.swift` — Çalıştırılabilir hedefleri bulup `swift run <Target>` önerir.
  - `docker-compose.yml` / `compose.yaml` — `docker compose up` komutunu önerir ve dışa açılan portları okur.
- Otomatik algılanan kurallar kaydetmeden önce her zaman düzenlenebilir öneri olarak gösterilir; içe aktarma sırasında hiçbir komut kendiliğinden çalışmaz.

### Ortam değişkeni ve `.env` desteği
- Servis bazında anahtar-değer ortam değişkenleri tanımlanıp başlatma anında sürece aktarılır.
- Proje veya servis klasöründe `.env` / `.env.local` varsa **salt-okunur önizleme** sunulur; gizli değerler varsayılan olarak maskelenir ve satır bazında tek tıkla görüntülenebilir.
- Ortam değişkenleri ve `.env` içerikleri yerelde kalır; maskesiz biçimde loglanmaz veya dışa aktarılmaz.

---

## 2. Canlı Port ve Süreç Durumu

### Açık/kapalı görünümü
- Seçilen projedeki her servis için anlık durum satırı gösterilir:
  - **Durum etiketi:** `Çalışıyor`, `Başlıyor`, `Kapalı`, `Hata (çıkış kodu)` veya `Harici`.
  - **Port ve adres:** Dinlenen port(lar) ve tek tıkla kopyalama / tarayıcıda açma.
  - **Süreç metrikleri:** PID, çalışma süresi (ör. `14dk 32sn`), anlık CPU % ve bellek (RAM) kullanımı.

### Port çakışma koruması
- Port tanımlı bir servis başlatılmadan önce ilgili TCP portunun `LISTEN` durumunda olup olmadığı kontrol edilir.
- Port doluysa başlatma duraklatılır; portu kullanan uygulamanın adı, PID'i ve komut yolu gösterilerek üç seçenek sunulur:
  1. **Portu boşalt:** Çakışan sürece `SIGTERM` (gerekirse onaylı `SIGKILL`) gönderip portu açar ve servisi başlatır.
  2. **Boş sonraki portu seç:** Sıradaki boş portu bulur (ör. `3000` → `3001`), tek seferlik özel port olarak uygular ve servisi başlatır.
  3. **İptal:** Mevcut sürece dokunmadan vazgeçer.

### Dışarıdan açılanları görme
- `lsof -iTCP -sTCP:LISTEN -nP` çıktısı ve süreç çalışma dizini/komutu incelenerek DevDock dışından (ör. `Terminal.app`, VS Code veya Antigravity üzerinden) açılmış proje portları da algılanır.
- Eşleşen servisler kartta **Harici (Çalışıyor)** olarak görünür; hangi portun açık olduğu izlenebilir, tarayıcıda açılabilir veya gerektiğinde kapatılabilir.

### Temiz kapatma
- DevDock üzerinden başlatılan servisler kendi süreç grubunda (`setpgid`) çalıştırılır.
- Servis durdurulduğunda önce tüm süreç grubuna `SIGTERM` gönderilir; böylece Node/Vite alt süreçleri, Python reloader'ları veya `npm` alt kabukları yetim kalmadan kapanır.
- Kısa bekleme süresinde (ör. 3 sn) kapanmayan alt süreçler kalırsa gruba `SIGKILL` uygulanarak portların asılı kalması önlenir.

---

## 3. Gömülü Terminal ve Log Takibi

- **Servis başına canlı konsol:** `Terminal.app` açmadan her servisin `stdout`/`stderr` çıktısını renkli (ANSI) ve zaman damgalı biçimde uygulama içinde izleme.
- **Bölünmüş görünüm:** 2–3 servisin çıktısını (ör. `frontend` + `api`) yan yana sabitleyip eşzamanlı takip etme.
- **Arama, filtre ve bağlantılar:** Canlı metin arama, `ERROR`/`WARN` filtreleri, otomatik kaydırma anahtarı, log temizleme/kopyalama ve tıklanabilir `http://localhost:...` bağlantıları.
- **İsteğe bağlı etkileşimli PTY:** Girdi gerektiren durumlarda (`Ctrl+C`, onay soruları, etkileşimli CLI) `forkpty` tabanlı etkileşimli oturum desteği.

---

## 4. Hız ve Kullanım Kolaylığı

### Menü çubuğu hızlı kontrolü
- Menü çubuğu simgesi anlık çalışan servis/proje sayısını gösterir.
- Simgeye tıklandığında ana pencereyi açmadan çalışan ve sık kullanılan projeler listelenir; tek tıkla **Başlat**, **Durdur**, **Yeniden Başlat**, **Tarayıcıda Aç** ve **Ana Pencereyi Göster** işlemleri yapılır.

### Grup başlatma (Profile / Stack)
- Her proje için tek tıkla **Hepsini Başlat** ve **Hepsini Durdur** düğmeleri bulunur.
- Servisler isimli profiller/yığınlar hâlinde gruplanabilir (ör. `Tam Yığın`, `Yalnız API`, `Frontend + Mock`); sıralı başlatmada isteğe bağlı gecikme veya "önceki servisin portu dinleyene kadar bekle" kuralı tanımlanabilir.

### Hızlı kısayollar ve proje tarayıcısı
- Her proje kartında tek tıkla kısayollar:
  - **Finder'da Aç**
  - **IDE / Editörde Aç** (ayarlanabilir varsayılan editör)
  - **Tarayıcıda Aç** (`http://localhost:<etkinPort>`)
  - **Yerel Adresi / Yolu Kopyala**
- **Proje klasörü tarayıcısı:** `~/Documents/Projects` (ve eklenen diğer kök klasörleri) tarar, henüz eklenmemiş projeleri otomatik algılanan kural önizlemesiyle listeler ve **tek tıkla içe aktarma** sunar.

### Yerel macOS tasarımı
- Swift 6, SwiftUI + AppKit, macOS 26+ üzerinde Liquid Glass, sistem açık/koyu teması, gradyansız düz renkler ve tam İngilizce + Türkçe arayüz desteği.
