[English](../docs/ux-review.md) · **Türkçe**

# DevDock — Kullanıcı Deneyimi (UX) ve Kod İncelemesi

> **Tarih:** 29 Aralık 2026  
> **İncelenen sürüm:** `07b39f2` (`main`)  
> **Amaç:** Yeni özellik eklemek yerine mevcut uygulamadaki bariz kullanıcı deneyimi eksiklerini, arayüz sürtünmelerini ve SwiftUI/durum hatalarını önceliklendirmek.

## Özet

MVP çekirdek yetenekleri (süreç grubu yönetimi, `.env` yükleme, port çakışma koruması, log maskeleme, PTY, proje tarama, menü çubuğu) büyük ölçüde çalışır durumda. Ancak günlük kullanımda doğrudan hissedilen **14 somut UX eksiği ve arayüz hatası** tespit edildi. En acil sorunlar: panelden proje/servis silinememesi, ayarların tek bir `Settings` penceresi yerine farklı ekranlara dağılmış olması, `Output` alanının yalnızca küçük oka tıklayınca açılması ve `Ports` ekranında arama ile tarayıcıya yönlendirme olmaması.

---

## P0 — Kritik UX Engelleri

### 1. Proje ve servis kuralı silme / sıralama yok
- **Konum:** `Sources/DevDock/Views/WorkspaceView.swift`, `Sources/DevDock/Workspace/WorkspaceModel.swift`, `Sources/DevDock/Views/ServiceCard.swift`, `Sources/DevDock/Views/RuleEditor.swift`
- **Sorun:** Bir kez eklenen proje kenar çubuğundan silinemiyor, yeniden adlandırılamıyor. Eklenen bir servis kuralı silinemiyor ve yığın (`Start All`) çalıştırma sırası değiştirilemiyor. Kullanıcı düzenleme için `projects.json` dosyasına elle müdahale etmek zorunda kalıyor.
- **Öneri:**
  - Kenar çubuğu bağlam menüsüne ve proje menüsüne onaylı **Projeyi Kaldır** (aktif servis varsa uyaran/durduran) ekle.
  - Servis kartı ve `RuleEditor` içine onaylı **Servisi Sil** ve yığın sırasını değiştirmek için **Yukarı/Aşağı Taşı** (veya sürükle-bırak) ekle.

### 2. Ayarlar sekmesi / penceresi yok; ayarlar dağınık ve güncellemeler arayüze bağlı değil
- **Konum:** `Sources/DevDock/DevDockApp.swift`, `Sources/DevDock/Views/CommandPalette.swift`, `Sources/DevDock/Views/ProjectActions.swift`, `Sources/DevDock/Views/DiscoveryView.swift`, `Sources/DevDock/Updates/`
- **Sorun:**
  - `DevDockApp` içinde macOS `Settings` sahnesi (`⌘,`) yok.
  - Genel port kısayolu `CommandPalette` (`⌘K`) içinde en altta gizli.
  - Varsayılan editör seçimi `ProjectActions` satırındaki küçük `ellipsis.circle` ikonunun arkasında.
  - Tarama klasörleri (`scannerRoots`) yalnızca `DiscoveryView` içindeki açılır menüde.
  - `GitHubUpdateClient` ve `MacUpdateInstaller` yazılmış ama hiçbir arayüz bileşenine bağlı değil.
- **Öneri:** `DevDockApp` içine yerel `Settings` sahnesi (`⌘,`) ekle; Genel (editör, kısayol, port çakışma politikası), Tarama Klasörleri ve Güncellemeler sekmelerini burada topla.

### 3. `Output` bölümü yalnızca küçük oka tıklayınca açılıp kapanıyor
- **Konum:** `Sources/DevDock/Views/ServiceCard.swift` (satır 62–73)
- **Sorun:** `DisclosureGroup(isExpanded: $showsLog)` macOS SwiftUI'da yalnızca sol uçtaki küçük ok simgesine tıklamayı yakalar; `Output` etiketine veya başlık satırındaki boş alana tıklamak hiçbir şey yapmaz.
- **Öneri:** Başlık satırını `.contentShape(Rectangle())` ile tam genişlikte tıklanabilir yap (`PinConsoleButton` kendi tıklamasını koruyarak) ve `withAnimation` / erişilebilirlik etiketiyle açıp kapat.

---

## P1 — Yüksek Etkili UX Eksikleri ve Hataları

### 4. `Ports` ekranında arama yok, tarayıcıya yönlendirme yok ve `ForEach` kimlik hatası var
- **Konum:** `Sources/DevDock/Views/PortListView.swift` (satır 16–47, 56–76)
- **Sorun:**
  - Üstteki tek `TextField` yalnızca sabit port eklemeye (`Pin port`) yarıyor; açık portları port numarası, komut veya proje adıyla arama/filtreleme yok.
  - Yönetilen, harici ve sabit port satırlarının hiçbirinde **Tarayıcıda Aç** (mümkünse web/HTTP arayüzü varsa) düğmesi yok.
  - **Hata:** Satırlar `ForEach(Array(rows.enumerated()), id: \.offset)` ile listeleniyor. Dinleyici listesi 2 saniyede bir yenilenirken satır sırası değişirse `FreePortButton` içindeki `@State` (`pending`, `force`, `working`, `failure`) yanlış porta kayabilir.
- **Öneri:**
  - `PortListView` içine anlık arama kutusu ekle.
  - Web/HTTP arayüzü algılanan veya bilinen dinleyiciler için satır bazında **Tarayıcıda Aç** düğmesi ekle.
  - `ForEach` kimliğini sabit ve benzersiz anahtara (`"\(listener.pid)-\(listener.address)"`) çevir.

### 5. Varsayılan port doluysa otomatik yakın boş port seçimi yok
- **Konum:** `Sources/DevDockCore/Runtime/ServiceSupervisor.swift`, `Sources/DevDock/Views/ConflictView.swift`, `Sources/DevDock/Views/RuleEditor.swift`
- **Sorun:** Port çakışmasında her seferinde modal `ConflictView` açılıp kullanıcının `Sonraki Boş Portu Kullan` düğmesine basmasını bekliyor. Günlük çalışmada (özellikle tek servisli frontend/API projelerinde) gereksiz tıklama yaratıyor.
- **Öneri:** Servis kuralında veya Ayarlar'da isteğe bağlı **"Doluysa en yakın boş portu otomatik seç (+1)"** seçeneği sun; port değiştiğinde kartta ve bildirimde yeni portu açıkça göster, yığın bağımlılıkları varsa mevcut güvenli onayı koru.

### 6. Web arayüzü olmayan portlar için yanıltıcı `Tarayıcıda Aç` bağlantısı ve proje üst çubuğunda eksik yönlendirici
- **Konum:** `Sources/DevDock/Views/ServiceCard.swift` (satır 53–56), `Sources/DevDock/Views/ProjectActions.swift`
- **Sorun:** `browserURL(for:)` açık olan herhangi bir TCP portu için (ör. PostgreSQL `:5432`, Redis `:6379`) `http://localhost:<port>` bağlantısı gösterebiliyor. Buna karşılık proje üst çubuğunda (`ProjectActions`) çalışan web arayüzüne tek tıkla götüren yönlendirici düğme yok.
- **Öneri:** HTTP/web arayüzü kontrolü veya servis kuralı işaretiyle yalnızca web arayüzü sunan servislerde tarayıcı düğmesini etkinleştir; proje üst çubuğuna da ilgili çalışan web servisine giden tek tıkla **Aç** düğmesi ekle.

### 7. Kenar çubuğunda canlı durum göstergesi ve proje araması yok
- **Konum:** `Sources/DevDock/Views/WorkspaceView.swift` (satır 17–22)
- **Sorun:** 20–30 proje arasında hangi projede çalışan servis olduğu, hangisinin hata verdiği veya favori olduğu kenar çubuğundan anlaşılmıyor; kenar çubuğunda filtreleme (`.searchable`) yok.
- **Öneri:** Her proje satırına çalışan servis sayısı / durum noktası, favori simgesi ve kenar çubuğu araması ekle.

### 8. Dar sol sütun araç çubuğunda 5 düğme sıkışıyor
- **Konum:** `Sources/DevDock/Views/WorkspaceView.swift` (satır 25–33)
- **Sorun:** `min: 170, ideal: 220` genişliğindeki sol sütunun toolbar'ında 5 düğme (`Ports`, `Actions`, `Add Project`, `Scan Workspace`, `Import JSON`) yan yana duruyor; küçük pencerelerde taşma menüsüne düşüyor.
- **Öneri:** `Add Project`, `Scan Workspace` ve `Import JSON` işlemlerini tek bir **`+` menüsünde** topla; `Ports` ve `Actions` düğmeleri ferah kalsın.

---

## P2 — Orta Düzey UX Hataları ve İyileştirmeler

### 9. Kopyalama geri bildirimi yok; basit hatalar modal `alert` ile akışı kesiyor
- **Konum:** `Sources/DevDock/Views/WorkspaceView.swift` (satır 79–83, 100–102), `Sources/DevDock/Views/ProjectActions.swift` (satır 52–55)
- **Sorun:** `Adresi Kopyala` / `Yolu Kopyala` / `Çıktıyı Kopyala` tıklandığında görsel onay (ör. 1.5 sn onay simgesi) verilmiyor. Ayrıca `conflict != nil` iken oluşan `model.message` uyarıları `messagePresented` koşulu nedeniyle bastırılıyor.
- **Öneri:** Kopyalama düğmelerine kısa görsel onay ekle; kritik olmayan bilgi/hata mesajlarını modal `alert` yerine kapatılabilir üst/alt şerit (banner) ile göster.

### 10. Menü çubuğu penceresi sabit boyutta ve arama yok
- **Konum:** `Sources/DevDock/Views/WorkspaceMenu.swift` (satır 10–16, 48)
- **Sorun:** `.frame(width: 390, height: 480)` az proje varken gereksiz boşluk bırakıyor, çok proje varken arama/filtreleme yok. `RunningBadge` yalnız `.running` durumunu sayıyor (`.starting` görünmüyor).
- **Öneri:** İçeriğe göre uyarlanan yükseklik (max sınırla) ve üstte hızlı proje/port filtresi ekle.

### 11. Konsol yüksekliği sabit `150 pt` ve yeniden boyutlandırılamıyor
- **Konum:** `Sources/DevDock/Views/ConsoleView.swift` (satır 37)
- **Sorun:** Hata ayıklarken 150 pt (~7–8 satır) çok dar kalıyor; genişletme veya yükseklik ayarlama seçeneği yok.
- **Öneri:** Konsol çubuğuna **Genişlet / Daralt** düğmesi veya sürüklenebilir yükseklik tutamacı ekle.

### 12. Komut paletinde (`⌘K`) klavye navigasyonu eksik ve `UUID` kimlik hatası var
- **Konum:** `Sources/DevDock/Views/CommandPalette.swift` (satır 13–17, 34–38)
- **Sorun:** Ok tuşlarıyla sonuçlar arasında gezilemiyor (yalnız `Enter` ilk öğeyi çalıştırıyor). Ayrıca `Action` struct'ı her `actions` hesaplamasında yeni `UUID()` üretiyor (`let id = UUID()`), bu da SwiftUI liste kararlılığını bozuyor.
- **Öneri:** Deterministik `id` kullan ve yukarı/aşağı ok tuşlarıyla seçim + `Enter` ile çalıştırma desteği ekle.

### 13. `Düzenleyici Seç` düğmesi editörü seçer seçmez projeyi açıyor
- **Konum:** `Sources/DevDock/Views/ProjectActions.swift` (satır 32–40)
- **Sorun:** Kullanıcı yalnızca varsayılan editörünü değiştirmek istediğinde bile `chooseEditor()` sonunda `openEditor()` çağrılıyor.
- **Öneri:** Editör seçimini Ayarlar penceresine taşı; `ProjectActions` içindeki seçim sadece tercihi kaydetsin (veya yalnızca ilk kurulumda açsın).

### 14. Servis kartında komut ve çalışma dizini görünmüyor
- **Konum:** `Sources/DevDock/Views/ServiceCard.swift`
- **Sorun:** Servisin çalıştırdığı komut ve göreli dizin kartta görünmüyor; üstelik servis çalışırken `Düzenle` düğmesi devre dışı olduğu için çalışan servisin komutunu arayüzden görmek mümkün değil.
- **Öneri:** Servis kartında komutun tek satırlık monospaced özetini (ve varsa göreli çalışma dizinini) kopyalanabilir biçimde göster.

---

## Faz Faz Uygulama Planı

Her faz bağımsız bir commit/kilometre taşı olarak teslim edilebilir. Süre tahminleri işi uygulayacak ajan içindir; her faz sonunda `swift build`, `swift test` ve `swiftlint lint --no-cache Sources Tests Package.swift` çalıştırılır ve `tr/future.tr.md` / `future.md` kutucukları güncellenir.

### Faz 0 — Çalışma Alanını Tara (`Scan Workspace`) İyileştirmeleri *(tamamlandı · `696f99b`)*
- **Etkilenen dosyalar:** `ProjectDiscovery.swift`, `WorkspaceScan.swift`, `DiscoveryDraft.swift`, `DiscoveryRow.swift`, `DiscoveryView.swift`, `WorkspaceModel.swift`, `WorkspaceView.swift`, `en.lproj` & `tr.lproj`, `DiscoveryTests.swift`
- **Görevler:**
  - [x] Kalıcı tarama oturumu (`DiscoverySession`): pencere kapanınca liste silinmez, yalnız **Temizle** ile sıfırlanır; **Tara** ile tüm ekli kökler taranır; **Proje klasörü ekle** ile tek klasör doğrudan listeye eklenebilir.
  - [x] Arama, **Yalnızca önerisi olanlar** filtresi, **Tümünü seç / Seçimi temizle** ve özet sayaç (`yeni · zaten ekli · seçili`).
  - [x] Daraltılabilir proje satırları, yığın rozetleri (`Manifest`, `Node`, `Python`, `Swift`, `Docker`), `package.json` script önizlemesi ve içe aktarmadan önce **+ Servis Ekle**.
  - [x] `package.json` otomatik port tahmini, `devdock.json` önceliği ve `frontend/`/`backend/`/`api/`/`web/`/`server/` alt klasör taraması + birim testleri (`DiscoveryTests` + `translationParity` geçti, 0 SwiftLint ihlali).
  - [ ] *Kalan doğrulama:* Çalışma ağacındaki untracked `MacUpdateInstaller.swift` hatası giderildikten sonra `DevDock` uygulama hedefinin tam derlemesi.

### Faz 1 — Hızlı Kazanımlar ve SwiftUI Hata Düzeltmeleri *(~8–12 dk)*
- **Kapsanan bulgular:** #3, #4 (arama ve kimlik hatası), #8, #12, #14
- **Etkilenen dosyalar:** `ServiceCard.swift`, `PortListView.swift`, `CommandPalette.swift`, `WorkspaceView.swift`, `en.lproj` & `tr.lproj`
- **Görevler:**
  - [ ] `ServiceCard` içindeki `Output` başlık satırını `.contentShape(Rectangle())` ile tam genişlikte tıklanabilir yap (`PinConsoleButton` bağımsız kalır).
  - [ ] `ServiceCard` içinde komutun tek satırlık monospaced özetini ve varsa göreli çalışma dizinini göster (servis çalışırken de okunabilir).
  - [ ] `PortListView` `ForEach` kimliğini `\.offset` yerine sabit `"\(listener.pid)-\(listener.address)"` yap; üst çubuğa port/komut/proje arama alanı ekle.
  - [ ] `CommandPalette` içinde deterministik `Action.id` kullan ve yukarı/aşağı ok tuşlarıyla seçim + `Enter` desteği ekle.
  - [ ] `WorkspaceView` sol sütun toolbar'ında `Add Project`, `Scan Workspace` ve `Import JSON` işlemlerini tek `+` menüsünde topla.
- **Kabul ölçütü:** `Output` satırında herhangi bir yere tıklayınca konsol açılıp kapanır; `Ports` ekranı 2 sn'de bir yenilenirken açık onay penceresi satır değiştirmez; `⌘K` ok tuşlarıyla gezilebilir; tüm derleme/test/lint geçer.

### Faz 2 — Panel Yönetimi: Silme, Yeniden Adlandırma ve Sıralama *(~10–15 dk)*
- **Kapsanan bulgular:** #1
- **Etkilenen dosyalar:** `WorkspaceModel.swift`, `WorkspaceView.swift`, `ServiceCard.swift`, `RuleEditor.swift`, `Tests/DevDockCoreTests/`, `en.lproj` & `tr.lproj`
- **Görevler:**
  - [ ] `WorkspaceModel` içine proje silme, proje yeniden adlandırma, servis silme ve servis sırası değiştirme metotları ekle (aktif servis varsa güvenli durdurma veya uyarı ile).
  - [ ] Kenar çubuğu bağlam menüsüne ve proje menüsüne onaylı **Projeyi Kaldır** ve **Yeniden Adlandır** ekle; silinen projeyi favorilerden ve sabit konsollardan temizle.
  - [ ] `ServiceCard` / `RuleEditor` içine onaylı **Servisi Sil** ve yığın sırası için **Yukarı / Aşağı Taşı** düğmeleri ekle.
  - [ ] Silme ve sıralama kalıcılığı için birim testleri ekle.
- **Kabul ölçütü:** `projects.json`'a dokunmadan arayüzden proje/servis silinip sıralanabilir; `Start All` yeni sırayı izler; aktif çalışan servis varken kazara silme engellenir.

### Faz 3 — Yerel macOS Ayarlar Penceresi (`⌘,`) ve Güncelleme Bağlantısı *(~12–18 dk)*
- **Kapsanan bulgular:** #2, #13
- **Etkilenen dosyalar:** `DevDockApp.swift`, `Views/SettingsView.swift` *(yeni)*, `CommandPalette.swift`, `ProjectActions.swift`, `DiscoveryView.swift`, `Updates/`, `en.lproj` & `tr.lproj`
- **Görevler:**
  - [ ] `DevDockApp` içine yerel macOS `Settings` sahnesi (`⌘,`) ve `SettingsView` ekle.
  - [ ] **Genel** sekmesi: varsayılan editör seçimi (seçince projeyi zorla açmadan kaydetme), genel port kısayolu (`PortShortcut`), varsayılan port çakışma davranışı tercihi.
  - [ ] **Tarama Klasörleri** sekmesi: `scannerRoots` ekleme/çıkarma (varsayılan `~/Documents/Projects` korumalı).
  - [ ] **Güncellemeler** sekmesi: mevcut `GitHubUpdateClient` ve `MacUpdateInstaller` akışını "Güncellemeleri Denetle" ve onaylı kurulum arayüzüne bağla.
  - [ ] `CommandPalette` altındaki kısayol seçiciyi ve `ProjectActions` içindeki zorla açan editör seçimini sadeleştir.
- **Kabul ölçütü:** `⌘,` ile Ayarlar açılır; editör değişimi projeyi kendiliğinden açmaz; tüm tercihler uygulama yeniden açıldığında korunur; güncelleme denetimi arayüzden çalışır.

### Faz 4 — Akıllı Port Seçimi ve Web Arayüzü Yönlendiricisi *(~12–18 dk)*
- **Kapsanan bulgular:** #4 (tarayıcı yönlendirme), #5, #6
- **Etkilenen dosyalar:** `ProjectRule.swift`, `ServiceSupervisor.swift`, `ListenerInventory.swift`, `RuleEditor.swift`, `ServiceCard.swift`, `ProjectActions.swift`, `PortListView.swift`, `WorkspaceModel.swift`, `Tests/DevDockCoreTests/`
- **Görevler:**
  - [ ] Servis kuralına ve/veya Genel Ayarlar'a isteğe bağlı **"Varsayılan port doluysa en yakın boş portu otomatik seç (+1)"** seçeneği ekle (`ServiceSupervisor.nextFreePort` ile; yığın bağımlılığı olan servislerde mevcut güvenli onayı koru).
  - [ ] Dinleyici portun HTTP/web arayüzü sunup sunmadığını kontrol eden hafif algılama (veya açık `browserTemplate` kuralı) ekle; veritabanı/önbellek gibi web arayüzü olmayan portlarda yanıltıcı tarayıcı linkini gizle.
  - [ ] `PortListView` (`Managed`, `External`, `Pinned ports`) satırlarına web arayüzü olan dinleyiciler için **Tarayıcıda Aç** düğmesi ekle.
  - [ ] `ProjectActions` üst çubuğuna projenin aktif web arayüzünü tek tıkla açan yönlendirici düğme ekle.
  - [ ] Otomatik yakın boş port ve yığın bağımlılık güvenliği için gerçek süreçli entegrasyon testleri ekle.
- **Kabul ölçütü:** Dolu varsayılan portta (seçenek açıkken) en yakın boş port seçilip kartta gösterilir; `Ports` ekranından ve proje üst çubuğundan web arayüzleri tek tıkla açılır; HTTP sunmayan portlarda yanlış bağlantı çıkmaz.

### Faz 5 — Kenar Çubuğu, Menü Çubuğu ve Konsol Konforu *(~10–15 dk)*
- **Kapsanan bulgular:** #7, #9, #10, #11
- **Etkilenen dosyalar:** `WorkspaceView.swift`, `WorkspaceMenu.swift`, `ConsoleView.swift`, `ProjectActions.swift`, `ServiceCard.swift`, `en.lproj` & `tr.lproj`
- **Görevler:**
  - [ ] Kenar çubuğu proje satırlarına çalışan servis sayısı, hata göstergesi, favori yıldızı ve `.searchable` proje araması ekle.
  - [ ] Kopyalama düğmelerine kısa görsel onay (onay simgesi / metni) ekle; kritik olmayan bilgi/hata mesajlarını modal `alert` yerine kapatılabilir şerit (banner) ile göster (`conflict` açıkken mesaj kaybolmasın).
  - [ ] Menü çubuğu açılır penceresini içeriğe göre uyarlanan yüksekliğe (üst sınırla) geçir, hızlı filtre ekle ve `RunningBadge` içinde başlayan (`.starting`) servisleri de yansıt.
  - [ ] `ConsoleView` içine **Genişlet / Daralt** düğmesi (ör. `150 pt` ↔ `340 pt`) veya sürüklenebilir yükseklik tutamacı ekle.
- **Kabul ölçütü:** 20+ projede kenar çubuğu ve menü çubuğu hızlıca filtrelenebilir; kopyalama ve hata bildirimleri akışı bölmez; konsol yüksekliği rahatça büyütülüp küçültülebilir.
