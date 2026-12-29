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

## Önerilen Uygulama Sırası

1. **Hızlı kazanımlar (düşük risk, yüksek UX etkisi):** `Output` tam satır tıklama (#3), `PortListView` `ForEach` kimlik düzeltmesi + arama + tarayıcı yönlendirme (#4), `CommandPalette` deterministik ID + klavye seçimi (#12), servis kartında komut gösterimi (#14), toolbar `+` menüsü (#8).
2. **Temel yönetim eksikleri:** Panelde proje/servis silme ve sıralama (#1), yerel macOS `Settings` (`⌘,`) penceresi ve güncelleme bağlantısı (#2, #13).
3. **Akıllı akışlar:** Otomatik yakın boş port seçeneği (#5), web arayüzü algılamalı yönlendirici (#6), kenar çubuğu canlı durum + arama (#7), konsol boyutlandırma ve görsel geri bildirimler (#9, #10, #11).
