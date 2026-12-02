pragma Singleton
import QtQuick
import Quickshell

// =========================================================================
//  I18n.qml - interface language (English / Türkçe), one singleton.
//    I18n.tr("English text")        -> the text in the active language (falls back to the English text)
//    I18n.fmt("Hello %1", name)     -> same, with %1 %2 ... replaced
//  Real Qt qsTr() needs compiled .qm files, which Quickshell cannot load from QML, so this does the same job.
//  The functions come first; the translation table (English text -> Turkish, was I18nTr.qml) is at the end of the file.
//  Add a language: put its code in `supported` and its table next to `table`.
// =========================================================================
Singleton {
    id: root

    // #####################################################################
    // #  I18n  (was I18n.qml)
    // Real Qt qsTr() needs compiled .qm files and a QTranslator, which Quickshell does not expose to QML. This singleton does the same job:
    //   I18n.tr("English text")        -> the text in the active language (falls back to the English text when no translation exists)
    //   I18n.fmt("Hello %1", name)     -> same, with %1 %2 ... replaced
    // The translations are in `table` (English text -> Turkish) at the end of this file. Add a language: put its code in `supported` and its table next to `table`.
    // Bindings that call tr() update by themselves when the language changes (the call reads `lang`).
    // #####################################################################
    // set by the shell from Config > General:  auto | en | tr
    property string choice: "auto"
    readonly property var supported: ["en", "tr"]

    readonly property string systemLang: {
        var n = String(Qt.locale().name || "").toLowerCase();
        if (n === "" || n === "c" || n === "posix")
            n = String(Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || "").toLowerCase();
        var two = n.substring(0, 2);
        return supported.indexOf(two) >= 0 ? two : "en";
    }

    readonly property string lang: (choice === "auto" || supported.indexOf(choice) < 0) ? systemLang : choice

    function tr(s) {
        var key = (s === undefined || s === null) ? "" : String(s);
        if (lang === "en") return key;
        var t = table[key];
        return t === undefined ? key : t;
    }

    function fmt(s) {
        var t = tr(s);
        for (var i = 1; i < arguments.length; i++) t = t.split("%" + i).join(String(arguments[i]));
        return t;
    }

    // #####################################################################
    // #  I18nTr  (was I18nTr.qml)
    // A text without an entry is shown in English. To translate a new text: add one line here.
    // #####################################################################
    readonly property var table: ({
        "APPEARANCE": "GÖRÜNÜM",
        "SHELL": "KABUK",
        "SYSTEM": "SİSTEM",
        "HARDWARE": "DONANIM",   // aula
        "Search settings…": "Ayarlarda ara…",
        "No setting found": "Ayar bulunamadı",
        "   (fallback: pkill -9)": "   (yedek: pkill -9)",
        "  ·  automatic from wallpaper": "  ·  duvar kağıdından otomatik",
        "  ·  manually selected": "  ·  elle seçildi",
        "  ·  theme": "  ·  tema",
        " running": " çalışıyor",
        " threads": " iş parçacığı",
        "(no message)": "(mesaj yok)",
        "(whitespace)": "(boşluk)",
        ", ~/Downloads and the Steam workshop": ", ~/Downloads ve Steam atölyesi",
        "Accent": "Vurgu",
        "Accent Color": "Vurgu Rengi",
        "Accent color": "Vurgu rengi",
        "Add your own phrases in the Phrases tab": "Kendi cümlelerinizi Cümleler sekmesinden ekleyin",
        "Album": "Albüm",
        "Animation": "Animasyon",
        "Applies to the expanded island and the desktop music widget. Next song: the new title slides in towards the right, previous song: towards the left. Open the expanded island (or the widget) and press a preview button to see it.": "Genişletilmiş ada ve masaüstü müzik widget'ı için geçerlidir. Sonraki şarkı: yeni başlık sağa doğru kayar, önceki şarkı: sola doğru. Görmek için genişletilmiş adayı (veya widget'ı) açıp bir önizleme düğmesine basın.",
        "Apps": "Uygulamalar",
        "Auto": "Otomatik",
        "BACKGROUND TINT": "ARKA PLAN TONU",
        "BLUR": "BULANIKLIK",
        "Background": "Arka plan",
        "Battery  ": "Pil  ",   // aula
        "Bluetooth is off": "Bluetooth kapalı",
        "Build & install to ~/.local/bin": "Derle ve ~/.local/bin içine kur",
        "CLIPBOARD": "PANO",
        "CONNECTIONS": "BAĞLANTILAR",
        "Check again": "Tekrar kontrol et",
        "Checking...": "Kontrol ediliyor...",
        "Clear": "Temizle",
        "Clip": "Pano",
        "Clipboard history is empty": "Pano geçmişi boş",
        "Cmd": "Komut",
        "Colors": "Renkler",
        "Config": "Ayarlar",
        "Connect": "Bağlan",
        "Connecting…": "Bağlanıyor…",
        "Connections": "Bağlantılar",
        "Containers": "Konteynerler",
        "Corner sharpness": "Köşe keskinliği",
        "Current color  ": "Geçerli renk  ",   // aula
        "Current: ": "Geçerli: ",
        "DESKTOP WIDGETS": "MASAÜSTÜ WIDGET'LARI",
        "Disconnect": "Bağlantıyı kes",
        "Disconnecting…": "Bağlantı kesiliyor…",
        "Do Not Disturb": "Rahatsız Etme",
        "Download with cover": "Kapakla indir",
        "Downloading...": "İndiriliyor...",
        "Effects": "Efektler",
        "Extras": "Ekstralar",
        "FONT": "YAZI TİPİ",
        "Fade while sliding": "Kayarken solsun",
        "Files": "Dosyalar",
        "Folder: ": "Klasör: ",
        "Follow Hyprland workspace animation: ": "Hyprland çalışma alanı animasyonunu izle: ",
        "Font": "Yazı tipi",
        "General": "Genel",
        "Icons stay in a separate font (JetBrainsMono Nerd Font).": "Simgeler ayrı bir yazı tipinde kalır (JetBrainsMono Nerd Font).",
        "Installed: ": "Kurulu: ",
        "Island": "Ada",
        "Island Mode": "Ada Modu",
        "Island background color": "Ada arka plan rengi",
        "KEYBOARD COLOR": "KLAVYE RENGİ",   // aula
        "KEYBOARD COLORS": "KLAVYE RENKLERİ",   // aula
        "Keyboard Colors": "Klavye Renkleri",   // aula
        "Keyboard Modes": "Klavye Modları",   // aula
        "Kill": "Sonlandır",
        "LIGHTING MODE": "AYDINLATMA MODU",   // aula
        "SCREENSAVER": "EKRAN KORUYUCU",
        "Screensaver": "Ekran koruyucu",
        "Loading…": "Yükleniyor…",
        "Screensaver clock font (name of an installed font, then Enter)": "Ekran koruyucu saat yazı tipi (kurulu bir yazı tipinin adı, sonra Enter)",
        "Log Out": "Oturumu Kapat",
        "Looking for fetch ...": "fetch aranıyor ...",
        "Lower opacity lets more of the blurred background show through. Blur must be turned on for this to have an effect.": "Düşük opaklık, bulanık arka planın daha fazla görünmesini sağlar. Etkili olması için bulanıklık açık olmalıdır.",
        "MAIN PILL": "ANA HAP",
        "Main folder": "Ana klasör",
        "Manual color": "Elle renk",   // aula
        "Music": "Müzik",
        "Night Light": "Gece Işığı",
        "No Steam workshop wallpapers found.\n(~/.local/share/Steam/steamapps/workshop/content/431960)": "Steam atölyesinde duvar kağıdı bulunamadı.\n(~/.local/share/Steam/steamapps/workshop/content/431960)",
        "No matches": "Eşleşme yok",
        "No notifications": "Bildirim yok",
        "No paired devices": "Eşleşmiş cihaz yok",
        "This is a screensaver, not a security lock: there is no password, a click, a tap or any key closes it. Apps that keep the screen awake and playing media (not the Navidrome music client) hold it back. Also: Power menu > Screensaver, or  echo LOCK > /tmp/qs_lock_fifo  (LOCK / UNLOCK / TOGGLE; SCREENSAVER works as an alias; it is the only FIFO that is read while it runs).": "Bu bir ekran koruyucudur, güvenlik kilidi değildir: parola yoktur, bir tıklama, dokunma veya herhangi bir tuş onu kapatır. Ekranı açık tutan ve medya oynatan uygulamalar (Navidrome müzik istemcisi hariç) onu geciktirir. Ayrıca: Güç menüsü > Ekran koruyucu veya  echo LOCK > /tmp/qs_lock_fifo  (LOCK / UNLOCK / TOGGLE; SCREENSAVER takma ad olarak çalışır; çalışırken okunan tek FIFO budur).",
        "No phrases yet": "Henüz cümle yok",
        "No results": "Sonuç yok",
        "No wallpapers found.\nLooked in: ": "Duvar kağıdı bulunamadı.\nBakılan yer: ",
        "Nothing is here": "Burada hiçbir şey yok",
        "Nothing playing": "Çalan bir şey yok",
        "Notifications": "Bildirimler",
        "OFFLINE": "ÇEVRİMDIŞI",
        "On": "Açık",
        "Off": "Kapalı",
        "One random phrase shows under Notifications each time you open the control center": "Kontrol merkezini her açışınızda Bildirimler'in altında rastgele bir cümle görünür",
        "Pair new": "Yeni eşleştir",
        "Paired devices  ·  click to connect / disconnect": "Eşleşmiş cihazlar  ·  bağlanmak / bağlantıyı kesmek için tıklayın",
        "Phrases": "Cümleler",
        "Pick a folder, paste a link, press Enter.": "Bir klasör seçin, bağlantı yapıştırın, Enter'a basın.",
        "Picker": "Seçici",
        "Play all": "Hepsini çal",
        "Player": "Oynatıcı",
        "Preparing previews…": "Önizlemeler hazırlanıyor…",
        "Presets": "Ön ayarlar",
        "Presets (background + accent). Picking a theme turns off wallpaper-based accent color.": "Ön ayarlar (arka plan + vurgu). Bir tema seçmek duvar kağıdına bağlı vurgu rengini kapatır.",
        "Press Enter or click outside a field to apply. An empty server field turns the server monitoring off. The ssh target needs key based login (no password prompt).": "Uygulamak için Enter'a basın veya alanın dışına tıklayın. Boş bir sunucu alanı sunucu izlemeyi kapatır. ssh hedefi anahtar tabanlı giriş gerektirir (parola sorulmaz).",
        "Preview": "Önizleme",
        "Preview (closes and reopens the panel)": "Önizleme (paneli kapatıp yeniden açar)",
        "Processor": "İşlemci",
        "Reset size": "Boyutu sıfırla",
        "Restart": "Yeniden Başlat",
        "Resume": "Devam",
        "Run: ": "Çalıştır: ",
        "SHADOW": "GÖLGE",
        "SONG CHANGE ANIMATION": "ŞARKI DEĞİŞİM ANİMASYONU",
        "Search Navidrome…": "Navidrome'da ara…",
        "Search clipboard…": "Panoda ara…",
        "Searching…": "Aranıyor…",
        "Search…": "Ara…",
        "Selected: ": "Seçili: ",
        "Server": "Sunucu",
        "Server update": "Sunucu güncellemesi",
        "Sharp": "Keskin",
        "Shell settings": "Kabuk ayarları",
        "Shut Down": "Kapat",
        "Small text: notifications, clock and labels look like this.": "Küçük yazı: bildirimler, saat ve etiketler böyle görünür.",
        "Song": "Şarkı",
        "Song Download": "Şarkı İndirme",
        "Start": "Başlat",
        "Starting fetch ...": "fetch başlatılıyor ...",
        "Stop": "Durdur",
        "System update": "Sistem güncellemesi",
        "TIMER": "ZAMANLAYICI",
        "Target folder": "Hedef klasör",
        "The accent comes from matugen's primary color of the wallpaper you apply (Config > Auto decides what follows it). The scheme type changes how colorful the palette is. The palette is also saved in ~/.cache/qs_matugen.json. Templates only run when ~/.config/matugen/config.toml exists.": "Vurgu rengi, uyguladığınız duvar kağıdının matugen birincil renginden gelir (neyin onu izleyeceğini Ayarlar > Auto belirler). Şema türü paletin ne kadar renkli olacağını değiştirir. Palet ayrıca ~/.cache/qs_matugen.json içine kaydedilir. Şablonlar yalnızca ~/.config/matugen/config.toml varsa çalışır.",
        "The font follows your GTK font setting: ": "Yazı tipi GTK yazı tipi ayarınızı izler: ",
        "Themes": "Temalar",
        "This fetch version has no --shading-mode: update fetch to use it (the choice is kept, it just has no effect yet).": "Bu fetch sürümünde --shading-mode yok: kullanmak için fetch'i güncelleyin (seçim saklanır, şimdilik etkisi yok).",
        "This machine": "Bu makine",
        "Timer": "Zamanlayıcı",
        "Type  clipboard  in the launcher (add a word to filter, e.g.  clipboard http). Enter copies the entry again. Text only, kept in memory.": "Başlatıcıya  clipboard  yazın (süzmek için bir kelime ekleyin, örn.  clipboard http). Enter kaydı yeniden kopyalar. Yalnızca metin, bellekte tutulur.",
        "Type a command and press Enter (opens in kitty, GUI apps start directly)": "Bir komut yazıp Enter'a basın (kitty içinde açılır, grafik uygulamalar doğrudan başlar)",
        "Type a word or sentence, press Enter": "Bir kelime veya cümle yazıp Enter'a basın",
        "Update now": "Şimdi güncelle",
        "Updating...": "Güncelleniyor...",
        "Video player (mp4 wallpapers)": "Video oynatıcı (mp4 duvar kağıtları)",
        "WALLPAPER COLORS": "DUVAR KAĞIDI RENKLERİ",
        "Wallpaper": "Duvar kağıdı",
        "Wallpaper transition (awww)  ·  ": "Duvar kağıdı geçişi (awww)  ·  ",
        "Widgets": "Widget'lar",
        "Width and height of the small pill at the top of the screen. The expanded layouts, launcher and control center keep their own sizes.": "Ekranın üstündeki küçük hapın genişliği ve yüksekliği. Genişletilmiş düzenler, başlatıcı ve kontrol merkezi kendi boyutlarını korur.",
        "Window borders follow the color: ": "Pencere kenarlıkları şu rengi izler: ",
        "YouTube video or playlist link (Ctrl+V)": "YouTube video veya oynatma listesi bağlantısı (Ctrl+V)",
        "background update on ": "arka plan güncellemesi: ",
        "background update, no terminal": "arka plan güncellemesi, terminal yok",
        "drag to rotate": "döndürmek için sürükleyin",
        "fetch keeps stopping right after it starts": "fetch başlar başlamaz duruyor",
        "fetch was not found.": "fetch bulunamadı.",
        "monitoring off": "izleme kapalı",
        "new folder + Enter": "yeni klasör + Enter",
        "none yet": "henüz yok",   // aula
        "own speed": "kendi hızı",
        "podman (local)": "podman (yerel)",
        "speed follows the animation speed": "hız animasyon hızını izler",
        "workspaces animation not found in hyprland.lua": "çalışma alanı animasyonu hyprland.lua içinde bulunamadı",
        "Animation duration (lower = faster)": "Animasyon süresi (düşük = daha hızlı)",
        "Audio visualizer": "Ses görselleştirici",
        "Aula F75 Max keyboard RGB (needs aula-rgb)": "Aula F75 Max klavye RGB (aula-rgb gerekir)",   // aula
        "Background lightness": "Arka plan açıklığı",
        "Clear history (": "Geçmişi temizle (",
        "Clock": "Saat",
        "Close": "Kapat",
        "Color tint strength": "Renk tonu şiddeti",
        "Content": "İçerik",
        "Content slide-in speed (menus, buttons)": "İçerik kayma hızı (menüler, düğmeler)",
        "Day name": "Gün adı",
        "Delete": "Sil",
        "Desktop dot duration": "Masaüstü nokta süresi",
        "Do not start the screensaver while a video / media is playing": "Video / medya oynarken ekran koruyucuyu başlatma",
        "Entries listed when you type \"clipboard\"": "Başlatıcıya \"clipboard\" yazınca listelenen kayıt sayısı",
        "Expressive": "Etkileyici",
        "Fidelity": "Sadakat",
        "Fixed": "Sabit",
        "Follow the GTK font": "GTK yazı tipini izle",
        "Follow the shell's animation speed": "Kabuğun animasyon hızını izle",
        "Font size": "Yazı boyutu",
        "Fruit Salad": "Meyve Salatası",
        "Glass opacity (lower = more see-through)": "Cam opaklığı (düşük = daha saydam)",
        "Hide": "Gizle",
        "Hide the windows behind the screensaver": "Pencereleri ekran koruyucunun arkasında gizle",
        "Jump to an empty workspace while the screensaver runs": "Ekran koruyucu çalışırken boş bir çalışma alanına geç",
        "Letter spacing": "Harf aralığı",
        "Start the screensaver after this many minutes without input": "Girdi olmadan bu kadar dakika sonra ekran koruyucuyu başlat",
        "Start screensaver now": "Ekran koruyucuyu şimdi başlat",
        "Screensaver animation speed (higher = faster)": "Ekran koruyucu animasyon hızı (yüksek = daha hızlı)",
        "Screensaver clock glow (0 = off)": "Ekran koruyucu saat parlaması (0 = kapalı)",
        "Screensaver wallpaper blur (0 = sharp)": "Ekran koruyucu duvar kağıdı bulanıklığı (0 = net)",
        "Start the screensaver when idle": "Boştayken ekran koruyucuyu başlat",
        "Monochrome": "Tek renk",
        "Movable": "Taşınabilir",
        "Navidrome player": "Navidrome oynatıcı",
        "Navidrome server address": "Navidrome sunucu adresi",
        "Navidrome user": "Navidrome kullanıcısı",
        "Neutral": "Nötr",
        "Open / close duration": "Açılma / kapanma süresi",
        "Overshoot (OutBack easing, 0 = no bounce)": "Aşma (OutBack, 0 = sekme yok)",
        "Pill height": "Hap yüksekliği",
        "Pill width": "Hap genişliği",
        "Power": "Güç",
        "Rainbow": "Gökkuşağı",
        "Re-extract from wallpaper": "Duvar kağıdından yeniden çıkar",
        "Record": "Kayıt",
        "Render ~/.config/matugen/config.toml templates": "~/.config/matugen/config.toml şablonlarını işle",
        "Reset position": "Konumu sıfırla",
        "Server (Server tab: ssh target)": "Sunucu (Sunucu sekmesi: ssh hedefi)",
        "Server mode (Navidrome player + Server tab)": "Sunucu modu (Navidrome oynatıcı + Sunucu sekmesi)",
        "Shadow intensity": "Gölge yoğunluğu",
        "Shadow size": "Gölge boyutu",
        "Show the fetch logo under the screensaver clock": "fetch logosunu ekran koruyucu saatinin altında göster",
        "Slide-in duration": "Kayma süresi",
        "Small effects speed": "Küçük efekt hızı",
        "Smart": "Akıllı",
        "Song download service address (your app.py, optional)": "Şarkı indirme servisi adresi (kendi app.py'niz, isteğe bağlı)",
        "Tonal Spot": "Tonal Nokta",
        "Vibrant": "Canlı",
        "Wallpaper transition speed (higher = faster)": "Duvar kağıdı geçiş hızı (yüksek = daha hızlı)",
        "Web search address (the query is appended)": "Web arama adresi (sorgu sona eklenir)",
        "fetch colour: control center tab  (Default = fetch's own colours)": "fetch rengi: kontrol merkezi sekmesi  (Varsayılan = fetch'in kendi renkleri)",
        "fetch colour: desktop widget  (Default = accent, follows the wallpaper)": "fetch rengi: masaüstü widget'ı  (Varsayılan = vurgu, duvar kağıdını izler)",
        "fetch colour: screensaver  (Default = accent, follows the wallpaper)": "fetch rengi: ekran koruyucu  (Varsayılan = vurgu, duvar kağıdını izler)",
        "fetch desktop widget logo size": "fetch masaüstü widget logo boyutu",
        "fetch logo": "fetch logosu",
        "fetch logo size under the screensaver clock": "Ekran koruyucu saatinin altındaki fetch logo boyutu",
        "fetch max fps: control center tab": "fetch azami fps: kontrol merkezi sekmesi",
        "fetch max fps: desktop widget (always on screen)": "fetch azami fps: masaüstü widget'ı (her zaman ekranda)",
        "fetch max fps: screensaver": "fetch azami fps: ekran koruyucu",
        "fetch shading: control center tab": "fetch gölgeleme: kontrol merkezi sekmesi",
        "fetch shading: desktop widget": "fetch gölgeleme: masaüstü widget'ı",
        "fetch shading: screensaver": "fetch gölgeleme: ekran koruyucu",
        "fetch tab logo size (control center)": "fetch sekmesi logo boyutu (kontrol merkezi)",
        "Chilling": "Dinleniyor",
        "Working...": "Çalışıyor...",
        "Struggling": "Zorlanıyor",
        "Connected": "Bağlı",
        "Not connected": "Bağlı değil",
        "Could not save the password in the keyring": "Parola anahtarlığa kaydedilemedi",
        "It is kept in the config file as plain text until the keyring works again.": "Anahtarlık yeniden çalışana kadar ayar dosyasında düz metin olarak tutulur.",
        "Navidrome password (stored in the system keyring)": "Navidrome parolası (sistem anahtarlığında saklanır)",
        "Navidrome password (no keyring found: stored as plain text in ": "Navidrome parolası (anahtarlık yok: düz metin olarak şurada saklanır: ",
        "Click to connect / disconnect  ·  right click: forget": "Bağlanmak / bağlantıyı kesmek için tıklayın  ·  sağ tık: unut",
        "Scanning…": "Taranıyor…",
        "Rescan": "Yeniden tara",
        "No Wi-Fi adapter found": "Wi-Fi adaptörü bulunamadı",
        "Wi-Fi is off": "Wi-Fi kapalı",
        "No networks found": "Ağ bulunamadı",
        "Saved": "Kayıtlı",
        "Secured": "Şifreli",
        "Open": "Açık ağ",
        "Password, then Enter": "Parola, sonra Enter",
        "Could not connect: enter the password again": "Bağlanılamadı: parolayı yeniden girin",
        "Could not connect: wrong password?": "Bağlanılamadı: parola yanlış olabilir",
        "Could not connect": "Bağlanılamadı",
        "Pause while a fullscreen window is open": "Tam ekran pencere açıkken duraklat",
        "LANGUAGE": "DİL",
        "Auto follows the system locale (LANG). Active language: ": "Otomatik, sistem yerel ayarını (LANG) izler. Etkin dil: ",
        "CONTROL CENTER TABS": "KONTROL MERKEZİ SEKMELERİ",
        "Wi-Fi tab (needs NetworkManager)": "Wi-Fi sekmesi (NetworkManager gerekir)",
        "Bluetooth tab (needs bluetoothctl)": "Bluetooth sekmesi (bluetoothctl gerekir)",
        "The Wi-Fi and Bluetooth tiles on the General tab stay either way: these switches only add or remove the full tabs.": "Genel sekmesindeki Wi-Fi ve Bluetooth kutucukları her durumda kalır: bu anahtarlar yalnızca tam sekmeleri ekler veya kaldırır.",
        "SETTINGS FILE": "AYAR DOSYASI",
        "Everything you change in this window is saved in this one file (readable only by you). The Navidrome password is kept in the system keyring when libsecret (secret-tool) is available.": "Bu pencerede değiştirdiğiniz her şey bu tek dosyaya kaydedilir (yalnızca sizin okuyabileceğiniz şekilde). libsecret (secret-tool) varsa Navidrome parolası sistem anahtarlığında tutulur.",
    })
}
