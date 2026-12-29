[English](../future.md) · **Türkçe**

# DevDock — Özellik Planı

Yerel geliştirme projelerini, port kurallarını, canlı açık/kapalı durumunu ve `Terminal.app` açmadan gömülü terminal çıktılarını yönetmek için planlanan yerel macOS uygulaması (**DevDock**, ana pencere + menü çubuğu) için ayrıntılı özellik tanımı.

Aşağıdaki her özellik [tr/similar-apps.tr.md](similar-apps.tr.md) ile karşılaştırılmış ve üç işaretle belirtilmiştir:
- **✓ Benzer uygulamalarda var** — Aynı temel yetenek `similar-apps.tr.md` içindeki bir veya daha fazla uygulamada bulunur.
- **◐ Kısmi örtüşme** — Benzer uygulamalar akışın bir bölümünü kapsar; DevDock bunu genişletir veya birleştirir.
- **★ DevDock odağı** — Listelenen uygulamalarda aynı biçimde doğrudan yer almayan ayırt edici akış.

> **Aşama:** Fikir ve planlama. Doğukan açıkça "uygulayalım" demedikçe uygulama kodu yazılmaz.

## Özellik Özeti ve Benzer Uygulama Karşılaştırması

| Alan | Özellik | Amaç | Benzer uygulamalar ([ayrıntı](similar-apps.tr.md)) |
| --- | --- | --- | --- |
| **Kurallar** | Çoklu servis kuralı | `frontend`, `api`, `worker`, `docker` vb. servisleri tek projede toplama | ✓ `localhost`, `process-compose`, `mprocs`, `Portlivo` |
| **Kurallar** | Varsayılan veya özel port | Varsayılan portla ya da anlık özel portla başlatma (`PORT` / `{PORT}`) | ★ DevDock odağı *(benzerlerin çoğu yalnız açık portları izler)* |
| **Kurallar** | Otomatik kural algılama | Proje dosyalarından düzenlenebilir başlatma komutu önerme | ◐ `localhost`, `PortRadar`, `PortGuard`, `PortKiller`, `Ports` |
| **Kurallar** | Ortam değişkeni ve `.env` | Servis bazlı ortam değişkeni + maskeli salt-okunur `.env` önizleme | ✓ `localhost` |
| **Durum ve Port** | Açık/kapalı görünümü | Hem çalışan hem kapalı servisler için durum, port, PID, CPU/RAM, süre | ◐ `PortRadar`, `PortGuard`, `Ports`, `TidyPorts`, `Portlivo` |
| **Durum ve Port** | Port çakışma koruması | Başlatmadan önce uyarma, kullananı gösterme, boşaltma veya boş sonraki port | ◐ `Portlivo`, `PortGuard` |
| **Durum ve Port** | Dışarıdan açılanları görme | DevDock dışından açılmış proje portlarını algılama (`lsof` / `libproc`) | ✓ `PortRadar`, `PortGuard`, `PortTray`, `PortKiller`, `Portman`, `Portlivo`, `Ports`, `TidyPorts` |
| **Durum ve Port** | Temiz kapatma | Alt süreç yetim kalmadan tüm süreç grubunu (`SIGTERM` → `SIGKILL`) kapatma | ✓ `Portman`, `PortRadar` |
| **Terminal** | Gömülü konsol ve loglar | Renkli canlı `stdout`/`stderr`, bölünmüş görünüm, arama/filtre, isteğe bağlı PTY | ✓ `localhost`, `mprocs`, `Portlivo`, `process-compose` |
| **İş Akışı** | Menü çubuğu hızlı kontrolü | Ana pencereyi açmadan çalışan projeleri görme ve başlat/durdur/tarayıcıda aç | ◐ `PortRadar`, `PortGuard`, `PortTray`, `PortKiller`, `Portman`, `Portlivo`, `Ports`, `TidyPorts` |
| **İş Akışı** | Grup başlatma (Profile / Stack) | Projenin tüm servislerini sırayla başlatma veya tek tıkla durdurma | ✓ `process-compose`, `localhost`, `Ports` *(toplu kapatma)* |
| **İş Akışı** | Hızlı kısayollar ve tarayıcı | Finder/IDE/tarayıcıda açma; `~/Documents/Projects` tarayıp tek tıkla içe aktarma | ◐ `Ports`, `Portman`, `PortKiller`, `Portlivo` |

---

## 1. Proje ve Servis Kuralları

### Çoklu servis kuralı
- **İşaret:** ✓ Benzer uygulamalarda var (`localhost`, `process-compose`, `mprocs`, `Portlivo`)
- **Çözdüğü sorun:** Gerçek projeler nadiren tek komutla çalışır; frontend, API, worker ve Docker servislerini ayrı terminal sekmelerinde açmak tekrarlı ve hataya açıktır.
- **Nasıl çalışır:**
  - Tek proje kaydı altında sıralı ve bağımsız servisler tanımlanır (ör. `frontend`, `api`, `worker`, `docker`, `db`).
  - Her servis görünen ad, kabuk komutu, isteğe bağlı göreli çalışma klasörü (ör. `web/`, `backend/`), başlatma önceliği ve yerel adres şablonu (`http://localhost:{PORT}`) taşır.
  - Servisler tek tek ya da proje yığını (stack) hâlinde başlatılıp durdurulur.
- **DevDock farkı:** Yalnız YAML/CLI odaklı araçlar (`process-compose`, `mprocs`) yerine yerel macOS pencere + menü çubuğu arayüzü sunar.

### Varsayılan veya özel port
- **İşaret:** ★ DevDock odağı *(benzerlerin çoğu yalnız açık portları izler veya sabit komut çalıştırır)*
- **Çözdüğü sorun:** Aynı varsayılan portu kullanan iki projeyi yan yana denerken her seferinde `--port 3001` veya `PORT=8081` yazma zahmetini kaldırır.
- **Nasıl çalışır:**
  - Her servis bir **varsayılan port** (ör. `3000`, `8000`, `5173`) saklar ve başlatma anında proje kartından veya başlatma penceresinden tek seferlik **özel port** girilmesine izin verir.
  - İki aktarım yolunu birlikte destekler:
    1. **Ortam değişkeni:** Varsayılan olarak `PORT=<port>` veya servis için seçilen değişken adını (`VITE_PORT`, `API_PORT`, `FLASK_RUN_PORT`) enjekte eder.
    2. **Komut yer tutucusu:** Komuttaki `{PORT}` ifadesini etkin portla değiştirir (ör. `uvicorn app:app --port {PORT}` veya `npm run dev -- --port {PORT}`).
  - Tek tıkla varsayılan porta dönülür veya özel port yeni varsayılan olarak kaydedilir.

### Otomatik kural algılama
- **İşaret:** ◐ Kısmi örtüşme (`localhost`, `PortRadar`, `PortGuard`, `PortKiller`, `Ports` çalışan süreçlerin yığınını algılar; DevDock ayrıca proje dosyalarından başlatma öncesi kural önerir)
- **Çözdüğü sorun:** Onlarca yerel proje için başlatma komutlarını tek tek elle yazma yükünü azaltır.
- **Nasıl çalışır:**
  - Klasör eklendiğinde bilinen yapılandırma dosyaları taranıp düzenlenebilir öneriler üretilir:
    - `package.json` — `scripts` (`dev`, `start`, `preview`, `serve`) komutlarını okur ve lock dosyalarından paket yöneticisini (`pnpm`, `bun`, `yarn`, `npm`) seçer.
    - `pyproject.toml` / `requirements.txt` — `uvicorn`, `fastapi`, `flask`, `django` (`manage.py`), `streamlit` veya yerel `.venv` giriş noktalarını bulur.
    - `Package.swift` — Çalıştırılabilir hedefleri bulup `swift run <Target>` önerir.
    - `docker-compose.yml` / `compose.yaml` — `docker compose up` önerir ve dışa açılan portları okur.
  - **Güvenlik kuralı:** Öneriler kaydetmeden önce her zaman düzenlenebilir olarak gösterilir; içe aktarma sırasında hiçbir komut kendiliğinden çalışmaz.

### Ortam değişkeni ve `.env` desteği
- **İşaret:** ✓ Benzer uygulamalarda var (`localhost`)
- **Çözdüğü sorun:** Bir servisin hangi ortam değişkenleriyle çalışacağını editörde gizli `.env` dosyalarını aramadan görmeyi sağlar.
- **Nasıl çalışır:**
  - Servis bazında anahtar-değer ortam değişkeni eklenip başlatma anında sürece aktarılır.
  - Proje/servis klasöründe `.env` veya `.env.local` varsa değerleri varsayılan olarak maskeli (`••••••`) **salt-okunur önizleme** sunar; istenen satır tek tıkla görünür yapılır.
  - **Gizlilik kuralı:** Ortam değerleri ve `.env` içerikleri yerelde kalır; düz loglara veya dışa aktarımlara maskesiz yazılmaz.

---

## 2. Canlı Port ve Süreç Durumu

### Açık/kapalı görünümü
- **İşaret:** ◐ Kısmi örtüşme (`PortRadar`, `PortGuard`, `Ports`, `TidyPorts`, `Portlivo` açık portların metriklerini gösterir; DevDock seçilen projedeki hem **açık hem kapalı** tanımlı servisleri birlikte gösterir)
- **Çözdüğü sorun:** "Bu projede şu an ne açık, ne kapalı?" sorusuna tek bakışta yanıt verir.
- **Nasıl çalışır:**
  - Seçilen projedeki her tanımlı servis için şu bilgiler listelenir:
    - **Durum etiketi:** `Çalışıyor`, `Başlıyor`, `Kapalı`, `Hata (çıkış kodu)` veya `Harici`.
    - **Port ve adres:** Dinlenen port(lar) ve tek tıkla kopyalama / tarayıcıda açma.
    - **Canlı metrikler:** PID, çalışma süresi (ör. `14dk 32sn`), anlık CPU % ve bellek (RAM) kullanımı.

### Port çakışma koruması
- **İşaret:** ◐ Kısmi örtüşme (`Portlivo` "Kill Holder & Retry", `PortGuard` çakışma bulma/durdurma sunar; DevDock ek olarak mevcut sürece dokunmayan **Boş sonraki portu seç** seçeneğini verir)
- **Çözdüğü sorun:** Başka bir proje veya unutulmuş sunucu portu tutuyorken yaşanan `EADDRINUSE` hatalarını başlatma öncesinde yakalar.
- **Nasıl çalışır:**
  - Port tanımlı servis başlatılmadan önce ilgili TCP portunun `LISTEN` durumunda olup olmadığı denetlenir.
  - Port doluysa başlatma duraklatılır; çakışan uygulamanın adı, PID'i ve komut yolu gösterilerek üç seçenek sunulur:
    1. **Portu boşalt:** Çakışan sürece `SIGTERM` (gerekirse onaylı `SIGKILL`) gönderip portu açar ve servisi başlatır.
    2. **Boş sonraki portu seç:** Sıradaki boş portu bulur (ör. `3000` → `3001`), mevcut sürece dokunmadan tek seferlik özel portla başlatır.
    3. **İptal:** Başlatmayı temiz biçimde iptal eder.

### Dışarıdan açılanları görme
- **İşaret:** ✓ Benzer uygulamalarda var (`PortRadar`, `PortGuard`, `PortTray`, `PortKiller`, `Portman`, `Portlivo`, `Ports`, `TidyPorts`)
- **Çözdüğü sorun:** `Terminal.app`, VS Code veya bir yapay zekâ kodlama ajanı üzerinden başlatılmış sunucuların panoda görünmemesini önler.
- **Nasıl çalışır:**
  - Dinleyen TCP soketleri (`lsof -iTCP -sTCP:LISTEN -nP`, ileride `PortTray`'deki gibi `libproc` iyileştirmesiyle) ve süreç çalışma dizini/komutu incelenip kayıtlı projelerle eşleştirilir.
  - Eşleşen süreçler proje kartında **Harici (Çalışıyor)** olarak görünür; portu izlenebilir, adresi açılabilir veya kapatılabilir.

### Temiz kapatma
- **İşaret:** ✓ Benzer uygulamalarda var (`Portman`, `PortRadar`)
- **Çözdüğü sorun:** `npm run dev` veya `uvicorn --reload` kapatıldığında alt süreçlerin arka planda yetim kalıp portu tutmaya devam etmesini engeller.
- **Nasıl çalışır:**
  - DevDock üzerinden başlatılan her servis kendi süreç grubunda (`setpgid`) çalışır.
  - Servis durdurulduğunda önce tüm süreç grubuna `SIGTERM` gönderilerek temiz kapanma sağlanır.
  - Kısa bekleme süresinde (ör. 3 sn) kapanmayan alt süreç kalırsa gruba `SIGKILL` uygulanarak portun asılı kalması önlenir.

---

## 3. Gömülü Terminal ve Log Takibi

- **İşaret:** ✓ Benzer uygulamalarda var (`localhost`, `mprocs`, `Portlivo`, `process-compose`)
- **Çözdüğü sorun:** `Terminal.app` pencereleri arasında kaybolmadan sunucu çıktılarını, derleme hatalarını ve istek loglarını izlemeyi sağlar.
- **Nasıl çalışır:**
  - **Servis başına canlı konsol:** `stdout`/`stderr` akışını ANSI renkleri ve isteğe bağlı zaman damgalarıyla uygulama içinde gösterir.
  - **Bölünmüş görünüm:** 2–3 servisi (`frontend` + `api` gibi) yan yana sabitleyip ilişkili istekleri eşzamanlı izleme.
  - **Arama, filtre ve bağlantılar:** Canlı metin arama, `ERROR`/`WARN` filtreleri, otomatik kaydırma kilidi, log temizleme/kopyalama ve tıklanabilir `http://localhost:...` bağlantıları.
  - **İsteğe bağlı etkileşimli PTY:** Klavye girdisi gereken süreçlerde (`Ctrl+C`, `y/n` onayı, etkileşimli CLI) `forkpty` tabanlı etkileşimli oturum desteği.

---

## 4. Hız ve Kullanım Kolaylığı

### Menü çubuğu hızlı kontrolü
- **İşaret:** ◐ Kısmi örtüşme (`PortRadar`, `PortGuard`, `PortTray`, `PortKiller`, `Portman`, `Portlivo`, `Ports`, `TidyPorts` — çoğu izleme/kapatma odaklıdır; DevDock tanımlı projeleri de başlatır)
- **Çözdüğü sorun:** Ana pencereyi sürekli açık tutmadan günlük başlat/durdur/tarayıcıda aç işlemlerini saniyeler içinde yapmayı sağlar.
- **Nasıl çalışır:**
  - Menü çubuğu simgesinde çalışan servis sayısı canlı gösterilir.
  - Simgeye tıklandığında çalışan ve sık kullanılan projeler kompakt açılır pencerede listelenir; tek tıkla **Başlat**, **Durdur**, **Yeniden Başlat**, **Tarayıcıda Aç** ve **Ana Pencereyi Göster** sunulur.

### Grup başlatma (Profile / Stack)
- **İşaret:** ✓ Benzer uygulamalarda var (`process-compose`, `localhost`, toplu kapatma için `Ports`)
- **Çözdüğü sorun:** Çok katmanlı projeleri (ör. DB → API → Frontend) tek tek üç düğmeye basmadan doğru sırayla ayağa kaldırır.
- **Nasıl çalışır:**
  - Her projede tek tıkla **Hepsini Başlat** ve **Hepsini Durdur** bulunur.
  - Servisler isimli profiller/yığınlar hâlinde gruplanabilir (ör. `Tam Yığın`, `Yalnız API`, `Frontend + Mock`); sıralı başlatmada bekleme süresi veya "önceki servisin portu dinleyene kadar bekle" koşulu tanımlanabilir.

### Hızlı kısayollar ve proje tarayıcısı
- **İşaret:** ◐ Kısmi örtüşme (`Ports` terminal açma, `Portman` kopyalama, `PortKiller`/`Portlivo` Git proje eşleme; `~/Documents/Projects` toplu tarayıcısı ve tek tık içe aktarma DevDock'a özgüdür)
- **Çözdüğü sorun:** 30'dan fazla yerel proje arasında çalışan sunucu, kod ve klasör geçişlerini hızlandırır.
- **Nasıl çalışır:**
  - Her proje kartında tek tıkla **Finder'da Aç**, **IDE / Editörde Aç** (ayarlanabilir), **Tarayıcıda Aç** (`http://localhost:<etkinPort>`) ve **Adresi / Yolu Kopyala**.
  - **Proje klasörü tarayıcısı:** `~/Documents/Projects` (ve eklenen diğer kök klasörleri) tarar, henüz eklenmemiş projeleri otomatik algılanan kural önizlemesiyle listeler ve **tek tıkla içe aktarma** sunar.

### Yerel macOS tasarımı
- Swift 6, SwiftUI + AppKit, macOS 26+ üzerinde Liquid Glass, sistem açık/koyu teması, gradyansız düz renkler ve tam İngilizce + Türkçe arayüz desteği.

---

## `future.md`'de Henüz Olmayanlar (`similar-apps.tr.md` Adayları)

Aşağıdaki fikirler [tr/similar-apps.tr.md](similar-apps.tr.md) araştırmasında yer alır ancak **henüz `future.md` kapsamına alınmamıştır**; ileride seçilmek üzere özetlenmiştir:

| Öncelik | Aday özellik | Referans uygulamalar |
| --- | --- | --- |
| Yüksek uyum | Doğrudan `libproc` port taraması + uyku duyarlı yoklama | `PortTray` |
| Yüksek uyum | Genel hızlı arama paleti (`⌃⌘P` / `⌥⌘P`) | `PortRadar`, `PortGuard`, `Portlivo` |
| Yüksek uyum | Akıllı framework ve etkin Git dalı etiketleme | `PortRadar`, `PortKiller`, `Portlivo` |
| Yüksek uyum | Sabit port izleme listesi (`:3000`, `:5173`, `:8000`) | `PortRadar` |
| Yüksek uyum | HTTP/TCP hazırlık (readiness) sağlık kontrolleri ve otomatik yeniden başlatma | `process-compose`, `Portlivo` |
| İsteğe bağlı | Docker konteynerleri ve Homebrew servisleri görünümü | `PortKiller`, `ServBay` |
| İsteğe bağlı | Eşlikçi CLI + Homebrew Cask dağıtımı | `PortRadar`, `Portlivo` |
| İsteğe bağlı | Yapay zekâ kodlama ajanları için salt-okunur MCP sunucusu | `Portlivo`, `process-compose` |
| İsteğe bağlı | Yerel `.local` alan adları ve HTTPS ters vekil sunucu | `LocalCan`, `Laravel Herd` |
| İsteğe bağlı | Çökme veya port çakışmasında masaüstü bildirimleri | `PortKiller` |
