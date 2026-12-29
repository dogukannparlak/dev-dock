[English](../docs/similar-apps.md) · **Türkçe**

# Benzer Yerel Geliştirme Sunucusu ve Port Yönetimi Uygulamaları & Araştırma

Yerel geliştirme sunucularını yöneten, açık portları izleyen veya proje süreçlerini orkestre eden açık kaynak repolar ile ticari/bağımsız macOS uygulamalarının referans listesi; [tr/future.tr.md](future.tr.md) ile karşılaştırmalı işaretlenmiştir.

Kullanılan işaretler:
- **✓ `future.md`'de var** — Özellik planında zaten yer alıyor.
- **◐ Kısmi örtüşme** — `future.md`'de kısmen yer alıyor (DevDock bunu genişletir veya birleştirir).
- **○ Henüz `future.md`'de yok** — Şu an `future.md` kapsamında değil (aday veya kapsam dışı).

## Açık kaynak repolar

| Proje | Kaynak | Öne çıkan özellikler | `future.md` örtüşmesi | Mimari notlar |
| --- | --- | --- | --- | --- |
| **localhost** | https://github.com/marcellosso/localhost (`getlocalhost.app`) | Çok projeli masaüstü süreç yöneticisi: yerel komutları (`npm run dev`, `uv run`, `cargo run`, Docker Compose) çalıştırır, etkin portları algılar, canlı logları tek pencerede birleştirir, `.env` profillerini/gizli değerleri yönetir. | ✓ Çoklu servis, dışarıdan/etkin port algılama, gömülü loglar, `.env`, grup başlatma · ◐ Otomatik algılama | Terminal sekmeleri veya `tmux` yerine adanmış ana pencere sunan çok platformlu açık kaynak (MIT) masaüstü uygulaması. |
| **PortRadar** | https://github.com/joeystdio/PortRadar | Menü çubuğunda canlı sayaç rozetiyle dinleyen TCP portları, akıllı framework/yığın etiketleme (Next.js, Vite, Node.js, Bun, FastAPI, Python, Docker, PostgreSQL, Redis), canlı RAM/CPU/PID rozetleri, tek tık `SIGTERM`/`SIGKILL`, sabit port izleme listesi (`:3000`, `:5173`), genel kısayol (`⌃⌘P`), Homebrew cask. | ✓ Dışarıdan port algılama, temiz kapatma · ◐ Menü çubuğu, canlı metrikler, yığın algılama · ○ İzleme listesi, `⌃⌘P` palet, Homebrew cask | Yerel Swift / SwiftUI macOS menü çubuğu uygulaması (MIT). |
| **PortGuard** | https://github.com/okutaybozkurt/PortGuard | Geliştirici yığınları (Node, Python, Docker, Go, Flutter) için menü çubuğu + tam pano penceresi, süreç bazlı canlı RAM/CPU kullanımı, port çakışmalarını bulup güvenle sonlandırmak için Spotlight tarzı hızlı arama paleti (`⌥⌘P`). | ✓ Dışarıdan port algılama · ◐ Menü çubuğu + pano, canlı metrikler, çakışma durdurma, yığın algılama · ○ `⌥⌘P` arama paleti | Yerel Swift 5.9+ / SwiftUI macOS uygulaması (MIT). |
| **PortTray** | https://github.com/Koushith/porttray | Düşük kaynak tüketimli menü çubuğu port izleyicisi ve sonlandırıcısı; açılır pencere kapalıyken veya ekran kilitliyken taramayı durdurur, PID başına çalışma dizini ve komut satırını önbelleğe alır. | ✓ Dışarıdan port algılama · ◐ Menü çubuğu · ○ Doğrudan `libproc` taraması, uyku duyarlı yoklama | `lsof` çağırmak yerine çekirdek soket tablosunu doğrudan `libproc` üzerinden okuyan yerel Swift macOS menü çubuğu uygulaması. |
| **PortKiller** | https://github.com/gupsammy/PortKiller | Geliştirme sunucusu portlarını algılar, Docker konteynerleri ve Homebrew servisleriyle (PostgreSQL, Redis, MySQL) bütünleşir, süreçleri Git projeleriyle eşleştirir, yeni dinleyici başladığında masaüstü bildirimi gönderir. | ✓ Dışarıdan port algılama · ◐ Menü çubuğu, Git proje eşleme · ○ Docker/Homebrew görünümü, masaüstü bildirimleri | Hafif Rust tabanlı macOS menü çubuğu uygulaması. |
| **Portman** | https://github.com/meliharik/portman | Gerçek zamanlı TCP port taraması, arama/filtreleme, kademeli `SIGTERM` → `SIGKILL` sonlandırma, PID ve komut kopyalamak için bağlam menüsü. | ✓ Dışarıdan port algılama, temiz kapatma (`SIGTERM` → `SIGKILL`) · ◐ Menü çubuğu, kopyalama kısayolları | Yerel SwiftUI macOS menü çubuğu uygulaması. |
| **process-compose** | https://github.com/F1bonacc1/process-compose | Konteynersiz çoklu süreç orkestratörü: bağımlılık sırası, hazırlık/canlılık (readiness/liveness) sağlık kontrolleri, yeniden başlatma politikaları, log önbelleği, dosya izleme tetikleyicileri, REST API ve MCP sunucusu. | ✓ Çoklu servis, sıralı grup başlatma, log tamponu · ○ Readiness kontrolü, yeniden başlatma politikası, dosya izleme, REST API, MCP | YAML ile yapılandırılan Go CLI/TUI arka plan servisi; DevDock’un yığın sıralaması ve sağlık kontrolleri için güçlü referans. |
| **mprocs** | https://github.com/pvolok/mprocs | `mprocs.yaml` ile birden fazla komutu paralel çalıştırır ve her biri için ayrı etkileşimli PTY bölmesi sunar (ardılı `pvolok/dekit`). | ✓ Çoklu servis, bölünmüş etkileşimli PTY konsol | Terminal tabanlı TUI çoklayıcı; DevDock’un bölünmüş etkileşimli PTY log ekranı için güçlü referans. |

## Ticari / bağımsız macOS uygulamaları

| Uygulama | Kaynak / Referans | Öne çıkan özellikler | `future.md` örtüşmesi |
| --- | --- | --- | --- |
| **Portlivo** | https://portlivo.com | Yerel SwiftUI menü çubuğu yöneticisi (macOS 14+): sunucuları proje klasörü ve Git dalına göre gruplar, yapay zekâ kodlama ajanı oturumlarını izler, “Kill Holder & Retry” çakışma akışı, canlı log izleme, sağlık kontrolleri, komut paleti, eşlikçi CLI ve MCP sunucusu sunar. | ✓ Çoklu servis gruplama, dışarıdan port algılama, canlı loglar · ◐ Çakışma koruması, menü çubuğu, proje kısayolları · ○ Git dalı etiketi, ajan oturumları, sağlık kontrolleri, palet, CLI, MCP |
| **Ports** | https://ports-app.com | Sıfır ayarlı yerel sunucu keşfi, proje/çalışma süresi/CPU/RAM bilgisi, klavye gezintisi, terminalde açma ve tek tık / toplu “Kill All” sunan ücretsiz yerel macOS menü çubuğu uygulaması. | ✓ Dışarıdan port algılama, toplu durdurma (`Kill All`) · ◐ Canlı metrikler, menü çubuğu, kısayollar |
| **TidyPorts** | https://tidyports.app | Etkin geliştirme sunucularını, portları, proje eşleşmelerini ve başlatma komutlarını yerel ve gizlilik odaklı bir tasarımla listeleyen sade macOS menü çubuğu aracı. | ✓ Dışarıdan port algılama · ◐ Açık/kapalı görünümü, menü çubuğu |
| **LocalCan** | https://www.localcan.com | `.local` mDNS alan adları, dahili ters vekil sunucu (WebSocket destekli 80/443 portları), otomatik güvenilen yerel HTTPS sertifikaları ve trafik incelemeli herkese açık tüneller sunan yerel macOS uygulaması. | ○ Henüz `future.md`'de yok (`.local` mDNS, HTTPS ters vekil, tüneller) |
| **ServBay** | https://www.servbay.com | Grafik arayüzlü servis/port tanılama paneli ve Raycast entegrasyonu sunan hepsi bir arada çok dilli yerel geliştirme ortamı yöneticisi (PHP, Node.js, Python, Go, Rust, veritabanları, Redis). | ○ Henüz `future.md`'de yok (çok dilli çalışma zamanı/VT yöneticisi, Raycast) |
| **Laravel Herd** | https://herd.laravel.com | Otomatik `.test` HTTPS yönlendirmesi ve grafik arayüzlü port/servis yönetimi (Herd Pro ile MySQL, PostgreSQL, Redis) sunan sıfır ayarlı yerel macOS geliştirme ortamı. | ○ Henüz `future.md`'de yok (`.test` HTTPS yönlendirme, VT/Redis servisleri) |

## `DevDock` için aday özellikler

*(Özellikle [future.tr.md](future.tr.md) kapsamına henüz alınmamış fikirlere veya mevcut planı güçlendiren iyileştirmelere odaklanır.)*

### Yüksek uyum (hafif, günlük değer)
1. **◐ Doğrudan `libproc` port taraması + uyku duyarlı yoklama** *(`PortTray` kaynaklı — `future.md`'deki dışarıdan port algılamayı güçlendirir)* — Dinleyen TCP soketlerini macOS `libproc` üzerinden okuyup (gerekirse `lsof` yedeğiyle) açılır pencere/ana pencere kapalıyken veya ekran kilitliyken arka plan taramasını duraklatarak CPU ve pil tüketimini en aza indirmek.
2. **○ Genel hızlı arama paleti (`⌃⌘P` / `⌥⌘P`)** *(`PortRadar`, `PortGuard`, `Portlivo` kaynaklı)* — Herhangi bir uygulamadayken proje veya port aramak, servis başlatıp durdurmak ya da çakışan süreci sonlandırmak için Spotlight tarzı hızlı katman.
3. **◐ Akıllı framework ve Git dalı etiketleme** *(`PortRadar`, `PortKiller`, `Portlivo` kaynaklı — `future.md`'deki otomatik algılamayı canlı kart etiketiyle genişletir)* — Çalışan servisleri algılanan yığına göre (Next.js, Vite, FastAPI, Docker, Postgres, Redis) otomatik etiketlemek ve her proje kartında etkin Git dalını göstermek.
4. **○ Sabit port izleme listesi (watchlist)** *(`PortRadar` kaynaklı)* — Sık kullanılan portları (`:3000`, `:5173`, `:8000`) menü çubuğu açılır penceresinin en üstüne sabitleyip anlık durum görmek ve tek tıkla boşaltmak.
5. **◐ Hazırlık (readiness) sağlık kontrolleri ve yeniden başlatma politikaları** *(`process-compose`, `Portlivo` kaynaklı — `future.md`'deki sıralı grup başlatmayı güçlendirir)* — Sıralı yığın başlatmada sabit bekleme süresi yerine isteğe bağlı HTTP/TCP hazırlık kontrolü ve çökme durumunda yapılandırılabilir otomatik yeniden başlatma.

### İsteğe bağlı / sonraki aşama
6. **○ Docker konteynerleri ve Homebrew servisleri görünümü** *(`PortKiller`, `ServBay` kaynaklı)* — Canlı port görünümünde proje servislerinin yanında yerel Homebrew servislerini (PostgreSQL, Redis, MySQL) ve çalışan Docker konteynerlerini göstermek.
7. **○ Eşlikçi CLI + Homebrew Cask dağıtımı** *(`PortRadar`, `Portlivo` kaynaklı)* — `brew install --cask devdock` kurulumu ve betikler/terminal kullanıcıları için hafif CLI (`devdock status`, `devdock start <project>`, `devdock free <port>`).
8. **○ Yapay zekâ kodlama ajanları için isteğe bağlı MCP sunucusu** *(`Portlivo`, `process-compose` kaynaklı)* — Ajanların (Claude Code, Antigravity, Codex) port tahmin etmek zorunda kalmadan çalışan yerel sunucuları ve son logları okuyabilmesi için salt okunur MCP sunucusu.
9. **○ Yerel `.local` alan adları ve HTTPS ters vekil sunucu** *(`LocalCan`, `Laravel Herd` kaynaklı)* — `localhost:<port>` adreslerini okunaklı `https://<proje>.local` adreslerine eşleyen isteğe bağlı ters vekil sunucu.
10. **○ Çökme veya port çakışmasında masaüstü bildirimleri** *(`PortKiller` kaynaklı)* — Yönetilen bir servis beklenmedik şekilde kapandığında veya dış bir süreç izlenen bir portu aldığında bildirim göstermek.
