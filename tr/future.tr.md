[English](../future.md) · **Türkçe**

# DevDock — Özellik Planı

Yerel geliştirme projelerini, port kurallarını, canlı açık/kapalı durumunu ve `Terminal.app` açmadan gömülü terminal çıktılarını yönetmek için planlanan yerel macOS uygulaması (**DevDock**, ana pencere + menü çubuğu) için ayrıntılı özellik tanımı.

Karşılaştırma, [benzer uygulamalar araştırmasını](similar-apps.tr.md) ve üç işareti kullanır.

- **✓ Benzer uygulamalarda var** — Aynı temel yetenek `similar-apps.tr.md` içindeki bir veya daha fazla uygulamada bulunur.
- **◐ Kısmi örtüşme** — Benzer uygulamalar akışın bir bölümünü kapsar; DevDock bunu genişletir veya birleştirir.
- **★ DevDock odağı** — Karşılaştırılan uygulamalarda aynı biçimi doğrulanamayan iş akışı.

> **Aşama:** MVP çekirdeği tamamlandı; odak kullanıcı deneyimi iyileştirmeleri, eksik arayüz akışları ve incelemede bulunan hataların giderilmesindedir. Ayrıntılı inceleme [UX incelemesi](ux-review.tr.md) dosyasındadır. Güncel kapsam [README](../README.tr.md) dosyasındadır.

## Özellik Özeti ve Benzer Uygulama Karşılaştırması

| Alan | Özellik | Amaç | Benzer uygulamalar ([ayrıntı](similar-apps.tr.md)) |
| --- | --- | --- | --- |
| **Kurallar** | Çoklu servis kuralı | Sunucu, worker ve tek seferlik işleri tek projede çalıştırma | ✓ `localhost`, `process-compose`, `dekit` |
| **Kurallar** | Varsayılan veya özel port | Tek çalıştırmalık port seçme ve komuta aktarma | ◐ `localhost` (çakışmada port değişikliği), `Portless` (otomatik atama) |
| **Kurallar** | Başlatma kuralı önerileri | Seçilen klasörden düzenlenebilir komut önerme | ✓ `localhost`, `Portlivo` |
| **Kurallar** | Ortam ve `.env` | Başlatma değişkenlerini çözümleme ve maskeli önizleme | ◐ `localhost` (servis değişkenleri, ortam profilleri ve sistemin gizli değer deposu) |
| **Durum ve Port** | Servis ve dinleyici durumu | Tanımlı servisleri, hazır olma durumunu, fiilî dinleyicileri ve harici süreçleri gösterme | ✓ `localhost` (servis ve dinleyici durumu) · ◐ `PortRadar`, `PortGuard`, `Ports`, `TidyPorts` (dinleyici metrikleri) |
| **Durum ve Port** | Port çakışma koruması | Port sahibini belirleme, başka port veya onaylı durdurma sunma | ✓ `localhost` · ◐ `Portlivo`, `PortGuard` |
| **Durum ve Port** | Harici süreç algılama | Yerel dinleyicileri bulma, mümkünse kayıtlı projeyle eşleme | ✓ `localhost`, `PortRadar`, `PortGuard`, `PortTray`, `Portman`, `Portlivo`, `Ports`, `TidyPorts` |
| **Durum ve Port** | Yönetilen süreçleri durdurma | Başlatılan servisi ve alt süreçlerini kapatma | ✓ `localhost` (süreç ağacı) · ◐ `Portman`, `PortRadar` (dinleyiciye sinyal) |
| **Terminal** | Gömülü konsol ve loglar | Canlı çıktı, arama, bölünmüş görünüm ve isteğe bağlı PTY | ✓ `localhost`, `process-compose` (loglar) · ◐ `Portlivo` (log takibi), `mprocs` (etkileşimli bölmeler) |
| **İş Akışı** | Menü çubuğu kontrolleri | Tanımlı servisleri izleme, başlatma, durdurma ve tarayıcıda açma | ✓ `localhost`, `Portlivo` · ◐ `Ports`, `TidyPorts` (izleme ve durdurma) |
| **İş Akışı** | Grup başlatma ve durdurma | Sıralı yığın başlatma ve yönetilen servislerini durdurma | ✓ `localhost`, `process-compose`, `dekit` · ◐ `Ports` (toplu durdurma) |
| **İş Akışı** | Kısayollar ve proje tarayıcısı | Proje kaynaklarını açma ve birden çok kökten toplu içe aktarmayı önizleme | ◐ `Portlivo`, `Ports`, `Portman` (hızlı işlemler) · ★ bu karşılaştırmada çok köklü toplu içe aktarma |

## MVP kapsamı

İlk sürüm elle tanımlanan projeleri, seçilen klasör için gözden geçirilen komut önerilerini, proje başına bir sıralı yığını, servis ve dinleyici durumunu, port değişikliğini, servis bazlı ortam çözümlemesini ve canlı servis loglarını kapsar. Ana pencere ve menü çubuğu aynı başlatma ve durdurma davranışını kullanır. Birden çok kökten toplu içe aktarma, bölünmüş konsol ve etkileşimli PTY de kullanılabilir. İsimli yığınlar sonraki aşamadadır.

## 1. Proje ve Servis Kuralları

Elle [manifest içe ve dışa aktarma](../README.tr.md#proje-manifesti) önizleme ve açık onay gerektirir. Yönetilen manifestler, kayıtlı proje köküne bağlı olarak uygulamanın oluşturduğu ayrı klasörde tutulabilir.

### Çoklu servis kuralı

- [x] Bir proje sıralı servisler içerir. Her servisin görünen adı, komutu ve çalışma dizini vardır. Varsayılan çalışma dizini proje köküdür. Servis, uzun süre çalışan **sunucu veya worker** ya da migration gibi **tek seferlik bir iş** olabilir.
- [x] Uzun süre çalışan servise bir TCP portu tanımlanabilir. Worker portsuz çalışabilir. Tek seferlik iş için port gerekmez. Tarayıcı işlemleri geçerli adres gerektirir.
- [x] Servis için isteğe bağlı tarayıcı adresi şablonu tanımlanabilir; port tanımı yoksa bu durum açıkça gösterilir.
- [x] Servis başına bir etkin çalıştırmaya izin verilir. Tekrarlanan Başlat istekleri mevcut durumu döndürür. Yeniden Başlat önce mevcut çalıştırmanın durmasını bekler ve yeni değer seçilmedikçe o çalıştırmanın seçili portunu kullanır.

### Varsayılan veya özel port

- [x] `1`–`65535` aralığında tam sayı port kabul edilir. O çalıştırma için istenen port önce geçici seçimden, o yoksa servis varsayılanından alınır. Geçici portu yeni varsayılan yapmak açık bir kaydetme işlemi gerektirir.
- [x] Servis etkin portu `PORT` veya seçilen ortam anahtarıyla, komuttaki sayısal `{PORT}` yer tutucusuyla ya da iki yöntemle birden aktarabilir. Sabit komutlu servis tanımlı portunu izleyebilir. Port değiştirme ve sonraki boş port işlemleri en az bir aktarım yöntemi gerektirir.
- [x] Port tanımı olmadığında ortam değişkenlerinin devralınma kuralları uygulanır ve DevDock port değişkeni eklemez. Çözümlenemeyen `{PORT}` veya geçersiz port başlatma öncesinde doğrulama hatası verir.
- [x] İstenen port ile gözlenen dinleyici adresleri ayrı gösterilir. Beklenmeyen dinleyici tanılama için görünür ve tanımlı TCP hazırlık koşulunu karşılamaz.
- [x] Tarayıcı adresindeki `{PORT}` şablonu, o çalıştırmada doğrulanan dinleyiciye göre çözümlenir.

### Otomatik kural algılama
- **Karşılaştırma:** ✓ `localhost` ve `Portlivo`, klasörden komut önerir. `PortGuard` tanımlı portları ve çakışmaları tarar. Çalışan sürecin framework’ünü tanıma ayrı bir özelliktir.
- **Çözdüğü sorun:** Onlarca yerel proje için başlatma komutlarını tek tek elle yazma yükünü azaltır.
- **Nasıl çalışır:**
  - [x] Klasör eklendiğinde bilinen yapılandırma dosyaları taranıp düzenlenebilir öneriler üretilir:
    - [x] `package.json` — `scripts` (`dev`, `start`, `preview`, `serve`) komutlarını okur ve lock dosyalarından paket yöneticisini (`pnpm`, `bun`, `yarn`, `npm`) seçer.
    - [x] `pyproject.toml` / `requirements.txt` — `uvicorn`, `fastapi`, `flask`, `django` (`manage.py`), `streamlit` veya yerel `.venv` giriş noktalarını bulur.
    - [x] `Package.swift` — Çalıştırılabilir hedefleri bulup `swift run <Target>` önerir.
    - [x] `docker-compose.yml` / `compose.yaml` — `docker compose up` önerir ve dışa açılan portları okur.
  - [x] **Güvenlik kuralı:** Öneriler kaydetmeden önce her zaman düzenlenebilir olarak gösterilir; içe aktarma sırasında hiçbir komut kendiliğinden çalışmaz.

### Ortam değişkeni ve `.env` desteği

- [x] Dosyaların DevDock tarafından yüklenmesi servis başına açılır. Etkinse her başlatmada proje kökü ve servis çalışma dizinindeki `.env` ile `.env.local` okunur. Her farklı dosya bir kez okunur. Bulunmayan dosya atlanır. Okunamayan veya geçersiz dosya başlatmayı durdurur ve mümkünse dosya ile satır bildirilir.
- [x] Öncelik düşükten yükseğe şu sıradadır. Devralınan başlatma ortamı → proje `.env` → proje `.env.local` → servis `.env` → servis `.env.local` → açıkça tanımlanan servis değişkenleri → etkinse seçili ortam anahtarına aktarılan port. Son ortam servis komutuna uygulanır. Framework, alt süreç içinde kendi değerlerini yükleyebilir veya üzerine yazabilir.
- [x] Boş satırlar, yorumlar ve isteğe bağlı eşleşen tırnaklarla tek satırlık `NAME=value` atamaları desteklenir. Değerler veri olarak okunur. Kabuk komutları, değişken genişletme ve çok satırlı değerler yükleyicinin kapsamı dışındadır. Aynı dosyada son atama kazanır. Açıkça boş bırakılan değer de geçerlidir.
- [x] Salt okunur önizlemede kazanan kaynak gösterilir ve değerler varsayılan olarak maskelenir. Satır bazında gösterme geçicidir. Yüklenen değerler bellekte tutulur, kaynak dosyalar korunur ve değerler proje kaydına ya da tanılama bilgisine eklenmez. Proje ayarına kaydedilen açık servis değişkenleri gizli olmayan yapılandırma içindir. Sırlar yerel env dosyasında tutulur.
- [x] DevDock, env dosyalarından yüklenen boş olmayan değerlerin birebir eşleşmelerini görüntülenen ve kopyalanan loglarda maskeler. Çıktı parçalarına bölünen eşleşmeler de buna dahildir. Alt süreç yazdırmadan önce değeri dönüştürebildiği için canlı log tamponu bellekte tutulur ve MVP’de otomatik log dışa aktarımı yoktur. Hatalar değer metnini göstermeden anahtar, dosya yolu ve satır bilgisi verir.

---

## 2. Canlı Port ve Süreç Durumu

### Servis ve dinleyici durumu

- [x] Yönetilen servisler için `Durdu`, `Başlıyor`, `Çalışıyor`, `Durduruluyor`, `Tamamlandı`, `Hata` veya `Bekliyor` gösterilir. Portun dolu olması tek başına tanımlı servisi Çalışıyor durumuna geçirmez.
- [x] Dışarıdan açılan dinleyiciler ayrı bir `Harici` etiketi taşır.
- [x] Worker süreç başlatıldığında Çalışıyor olur. Portlu servis, kendi süreç grubu beklenen TCP portunda dinleyene kadar Başlıyor durumunda kalır. Tek seferlik iş çıkışa kadar Çalışıyor durumundadır, kodu 0 ise Tamamlandı, farklıysa Hata olur ve çıkış kodu gösterilir.
- [x] Biliniyorsa çıkış sinyali de arayüzde gösterilir.
- [x] MVP dinleyen TCP soketlerini `lsof` ile izler. Doğrulanan adres ve port gösterilir; tanımlanan ve gözlenen değerler ayrı tutulur.
- [x] Canlı süreçler için PID, çalışma süresi ile alınabilen CPU ve bellek ölçümleri gösterilir; incelenemeyen süreç veya dinleyicide ilgili ölçüm bilinmiyor olarak görünür.
- [x] **✓ Uyarlanabilir port taraması** *(PortTray, PortGuard)*: Tarama yöntemini seçmeden önce `lsof` ve `libproc` ile ölçüm yap; açılışta hemen yenile, yalnız sayaç görünürken taramayı seyrekleştir, ekran kilitliyken veya uykudayken duraklat.
- [x] **✓ Framework, worktree ve başlatan uygulama** *(PortRadar, Portlivo, TidyPorts)*: Algılanan yığını ve belirlenebildiğinde çalışma kopyasını, başlatan terminali veya editörü göster; aynı deponun eşzamanlı worktree’lerini ayır.

### Port çakışma koruması

- [x] Başlatmadan önce istenen TCP portu IPv4 ve IPv6 için denetlenir. MVP aynı porttaki her dinleyiciyi olası çakışma sayar. Aynı portu isteyen DevDock başlatmaları sıraya alınır. Süreç oluşturulmadan hemen önce port, başlatmadan sonra beklenen dinleyici tekrar kontrol edilir. Arada başka süreç portu alırsa çakışma gösterilir ve o dinleyici hazırlık koşulunu karşılamaz.
- [x] Elde edilebildiğinde port sahibinin adresi, PID’si ve süreç kimliği gösterilir. İptal, elle başka port seçme veya `65535` sınırını aşmadan sonraki 100 port arasından ilk boş aday sunulur. Son iki işlem yalnız o çalıştırmaya uygulanır ve port aktarım yöntemi gerektirir. Arama sonuç vermezse veya port sahipliği doğrulanamazsa durum gösterilir, port kendiliğinden değiştirilmez.
- [x] Uygun port sahibini durdurmak için açık onay alınır. Sinyal öncesinde PID, başlangıç zamanı ve güncel dinleyici üzerinden sahiplik ve kimlik yeniden doğrulanır. Sahip değiştiyse kontrol başa döner. DevDock başlattıysa yönetilen durdurma akışı kullanılır. Kimliği bilinen, aynı kullanıcıya ait harici süreçte onaydan sonra yalnız o PID’ye `SIGTERM` gönderilir. Gerekirse kimlik yeniden doğrulanır ve `SIGKILL` için ayrı onay alınır. Başka kullanıcıya ait süreçler, sistem servisleri ve tanınan konteyner ya da servis yöneticisi dinleyicileri için MVP’de durdurma işlemi kapalıdır.
- [x] Onaylı durdurma sonrasında yeni denetim portun boş olduğunu gösterirse başlatılır. Kalan ya da portu yeni alan dinleyici bildirilir. Yığındaki bir servisin portu değişiyorsa ve ardından başlayacak servisler varsa işlem bekler. Sonraki servislerin ayarlarının uygun olduğu açıkça onaylanırsa devam eder. Diğer seçenek iptal edip kuralları düzenlemektir. MVP, bağımlı URL ve ortam değerlerini tanımlandığı biçimde kullanır.

### Harici süreç algılama

- [x] Yeterli bilgi varsa çalışma dizini ve komut kayıtlı projeyle eşleştirilir. Belirsiz ya da eşleşmeyen dinleyiciler servise atanmaz ve bilinen adresleri ile portları gösterilir.
- [x] Harici port sahipliği ile DevDock’un çalıştırma sahipliği ayrı izlenir. Çakışmada Başlat onay ister. Yönetilen Yeniden Başlat ve Hepsini Durdur yalnız DevDock çalıştırmalarına uygulanır. Uygun harici dinleyici yukarıdaki onaylı işlemle durdurulabilir.

### Yönetilen süreçleri durdurma

- [x] Her DevDock çalıştırması ayrı süreç grubunda izlenir. Durdur önce gruba `SIGTERM` gönderir, üç saniye bekler, doğrulanmış grup hâlâ yaşıyorsa `SIGKILL` uygular ve grubun durduğunu doğrular. Gruptan ayrılan alt süreçler yönetilen durdurma işleminin kapsamı dışındadır.
- [x] Grup durduktan sonra kalan ya da doğrulanamayan dinleyici ayrıca bildirilir.
- [x] Hepsini Durdur etkin yönetilen servisleri önizler ve ters başlatma sırasıyla durdurur. Etkin çalıştırma varken uygulamadan çıkışta iptal etme veya çalıştırmaları durdurup çıkma seçenekleri sunulur. Uygulama yeniden açıldığında sahipliği güncel olarak doğrulanamayan süreçler harici sayılır.

## 3. Gömülü Terminal ve Log Takibi

- **Karşılaştırma:** ✓ `localhost` ve `process-compose` canlı log gösterir. `Portlivo` log takibi, `mprocs` etkileşimli terminal bölmeleri sunar.
- **Çözdüğü sorun:** `Terminal.app` pencereleri arasında kaybolmadan sunucu çıktılarını, derleme hatalarını ve istek loglarını izlemeyi sağlar.
- **Nasıl çalışır:**
  - [x] **MVP’de servis başına canlı konsol (temel):** `stdout`/`stderr` akışını bellekteki sınırlı tamponda gösterir; kopyalanabilir ve temizlenebilir.
  - [x] **Canlı konsol biçimlendirme:** ANSI renkleri ve isteğe bağlı zaman damgaları.
  - [x] **Bölünmüş görünüm:** 2–3 servisi (`frontend` + `api` gibi) yan yana sabitleyip ilişkili istekleri eşzamanlı izleme.
  - [x] **Arama, filtre ve bağlantılar:** Canlı metin arama, `ERROR`/`WARN` filtreleri, otomatik kaydırma kilidi ve tıklanabilir `http://localhost:...` bağlantıları.
  - [x] **İsteğe bağlı etkileşimli PTY:** Klavye girdisi gereken süreçlerde (`Ctrl+C`, `y/n` onayı, etkileşimli CLI) `forkpty` tabanlı etkileşimli oturum desteği.

---

## 4. Hız ve Kullanım Kolaylığı

### Menü çubuğu hızlı kontrolü
- **Karşılaştırma:** ✓ `localhost` ve `Portlivo` menü çubuğundan tanımlı projeleri başlatır. `Ports` gibi izleyiciler görüntüleme, tarayıcıda açma ve durdurma sunar.
- **Çözdüğü sorun:** Ana pencereyi sürekli açık tutmadan günlük başlat/durdur/tarayıcıda aç işlemlerini saniyeler içinde yapmayı sağlar.
- **Nasıl çalışır:**
  - [x] Menü çubuğu simgesinde çalışan servis sayısı canlı gösterilir.
  - [x] Menü çubuğundan tanımlı projeler için tek tıkla **Başlat**, **Durdur** ve **Ana Pencereyi Göster** sunulur.
  - [x] Simgeye tıklandığında çalışan ve sık kullanılan projeler kompakt açılır pencerede listelenir; tek tıkla **Yeniden Başlat** ve **Tarayıcıda Aç** da sunulur.
  - [x] **✓ Sabit port izleme listesi (watchlist)** *(PortRadar)*: Sık kullanılan portları (`:3000`, `:5173`, `:8000`) menü çubuğu açılır penceresinin en üstüne sabitleyip anlık durum görmek ve tek tıkla boşaltmak.

### Grup başlatma (Profile / Stack)

- [x] Hepsini Başlat proje sırasını izler. Portsuz uzun süreli serviste sürecin başlaması, portlu serviste beklenen TCP dinleyicisi ve tek seferlik işte çıkış kodu 0 beklenir. DevDock tarafından yönetilen hazır servis yeniden kullanılır. Servis zaten başlıyorsa mevcut çalıştırma beklenir. Yeni yığın başlangıcında tek seferlik iş tekrar çalışır.
- [x] Hazır olma veya tamamlanma için servis başına varsayılan 30 saniyelik başlatma zaman aşımı uygulanır. Hata, port çakışması veya zaman aşımı sonraki adımları bekletir. Uygun çakışma işlemi bekleyen denemeyi sürdürebilir. Zaman aşımında yalnız o denemenin yönetilen süreci durdurulur. Sorunlu bağımlılık gösterilir ve daha önce başarıyla başlayan servisler inceleme veya Hepsini Durdur için açık kalır.
- [x] İptal, sıradaki servisler başlamadan bekleyen başlatma dizisini keser. Hepsini Durdur bekleyen başlatmayı da iptal eder ve hâlâ başlamakta olanlar dahil projedeki tüm etkin yönetilen süreçleri durdurur. İsimli profiller ve otomatik kurtarma sonraki aşamadadır.
- [x] **✓ HTTP ve log hazırlığı** *(process-compose, dekit)*: MVP’deki TCP hazırlığı, başlatma zaman aşımı ve başarılı çıkış koşullarına isteğe bağlı HTTP veya log koşulu eklenebilir.

### Hızlı kısayollar ve proje tarayıcısı
- **Karşılaştırma:** ◐ `Portlivo` editör işlemleri sunar, `Ports` sürecin terminalini açar ve `Portman` süreç bilgilerini kopyalar. Birden çok kökten toplu içe aktarma ayrı bir planlanan akıştır.
- **Çözdüğü sorun:** 30'dan fazla yerel proje arasında çalışan sunucu, kod ve klasör geçişlerini hızlandırır.
- **Nasıl çalışır:**
  - [x] Çalışan portlu servis kartında tek tıkla **Tarayıcıda Aç** (`http://localhost:<etkinPort>`).
  - [x] Her proje kartında tek tıkla **Finder'da Aç**, **IDE / Editörde Aç** (ayarlanabilir) ve **Adresi / Yolu Kopyala**.
  - [x] **Proje klasörü tarayıcısı:** `~/Documents/Projects` (ve eklenen diğer kök klasörleri) tarar, henüz eklenmemiş projeleri otomatik algılanan kural önizlemesiyle listeler ve **tek tıkla içe aktarma** sunar.
  - [x] **✓ Genel kısayol ve aranabilir işlemler** *(PortRadar, PortGuard, Portlivo, Ports)*: Ayarlanabilir genel kısayolla port listesini açma ve arama paletine proje/servis işlemleri ekleme.

### Yerel macOS tasarımı
- [x] Swift 6, SwiftUI + AppKit, macOS 26+ üzerinde Liquid Glass, sistem açık/koyu teması, gradyansız düz renkler ve tam İngilizce + Türkçe arayüz desteği.

---

## 5. Kullanıcı Deneyimi ve Arayüz İyileştirmeleri

Ayrıntılı kod taraması ve önceliklendirilmiş hata listesi için bkz. [tr/ux-review.tr.md](ux-review.tr.md).

- [x] **Port arama:** Portlar ekranında (`PortListView`) ve komut paletinde açık/sabit portları port numarası, süreç adı veya projeye göre anlık arama ve filtreleme.
- [x] **Otomatik yakın boş port seçimi (isteğe bağlı):** Varsayılan port doluysa (servis veya ayar bazında açıldığında) 1 artırarak ya da port yöneticisinden arayıp mümkün olan en yakın boş portu seçme; yığın bağımlılığı varsa güvenli onay davranışını koruma.
- [x] **Web arayüzü yönlendirici (servis ve proje):** Çalışan servis veya projede erişilebilir bir web/HTTP arayüzü varsa tek tıkla tarayıcıda açma; web arayüzü sunmayan (veritabanı, önbellek vb.) TCP portlarında yanıltıcı bağlantı göstermeme.
- [x] **Portlar ekranında yönlendirme:** `Ports` listesinde (yönetilen, harici ve sabit portlar) mümkünse web/HTTP arayüzü olan dinleyiciler için doğrudan tarayıcıda açma düğmesi.
- [x] **Panelde silme ve düzenleme:** Ana panelden proje silme (onaylı, aktif servis kontrolüyle), servis kuralı silme ve servis başlatma sırasını değiştirme.
- [x] **Ayarlar sekmesi / penceresi (`Settings`):** Dağınık ayarları (varsayılan editör, genel port kısayolu, tarama klasörleri, varsayılan port davranışı, uygulama güncellemeleri) tek bir yerel macOS Ayarlar penceresinde (`⌘,`) toplama.
- [x] **Çıktı (`Output`) alanının tamamıyla açılıp kapanması:** Servis kartındaki çıktı başlığında yalnız küçük oka değil, başlık satırının tüm etkileşimli alanına tıklayınca çıktıyı açıp kapatma.
- [x] **Çalışma Alanını Tara (`Scan Workspace`) iyileştirmeleri:** Pencere kapanınca silinmeyen kalıcı tarama oturumu, isteğe bağlı **Tara / Temizle**, kök veya tekil klasör ekleme, proje araması ve **Yalnızca önerisi olanlar** filtresi, daraltılabilir satırlar, yığın rozetleri (`Manifest`/`Node`/`Python`/`Swift`/`Docker`), script önizlemesi ve içe aktarmadan önce **+ Servis Ekle**.
- [x] **Akıllı proje algılama:** `package.json` için otomatik port tahmini (Vite/Next/Astro/`--port`/`-p`/`PORT=`), `devdock.json` varsa doğrudan manifestten öneri üretme ve `frontend/`/`backend/`/`api/`/`web/`/`server/` alt klasör taraması.

---

## Karşılaştırmadan sonraki aşama adayları

| Aday | Referans uygulamalar |
| --- | --- |
| Son kapanışlar ve sınırlı yeniden başlatma | `process-compose`, `dekit`, `Portlivo` |
| Port ve süreç bildirimleri | İki `PortKiller` projesi, `Portlivo`, `process-compose` |
| Docker/Homebrew servis kontrolleri | `PortKiller` (gupsammy), `Portlivo` |
| CLI, Homebrew cask ve salt okunur MCP | `localhost`, `PortRadar`, `Portlivo`, `process-compose` |
| Adlandırılmış yerel HTTPS adresleri | `LocalCan`, `Laravel Herd`, `Portless` |
