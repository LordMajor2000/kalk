import Foundation
import KalkCore

struct L10n {
    let lang: AppLanguage

    var tabCalculator: String { lang == .hu ? "Számológép" : "Calculator" }
    var tabFX: String { lang == .hu ? "Árfolyam" : "FX Rates" }
    var tabSheets: String { lang == .hu ? "Lapok" : "Sheets" }

    var quickList: String { lang == .hu ? "Gyors lista" : "Quick list" }
    var quickListPlaceholder: String { lang == .hu ? "pl. liszt 12x450" : "e.g. flour 12x450" }
    var quickListHint: String {
        lang == .hu ? "Név, utána mennyiség × ár · Enter = új sor" : "Name, then qty × price · Enter = new row"
    }
    var quickListInvalid: String { lang == .hu ? "Kell bele egy szám, pl. tej 6x390" : "Needs a number, e.g. milk 6x390" }
    var total: String { lang == .hu ? "Összesen" : "Total" }
    var templateLibrary: String { lang == .hu ? "Sablontár" : "Templates" }
    var noHistory: String { lang == .hu ? "Nincs előzmény (offline)" : "No history (offline)" }

    var vatLabel: String { lang == .hu ? "ÁFA" : "VAT" }
    var vatAdd: String { lang == .hu ? "+ÁFA" : "+VAT" }
    var vatNet: String { lang == .hu ? "Nettósítás" : "Net" }
    var vatAmount: String { lang == .hu ? "ÁFA összege" : "VAT amount" }

    var labelPlaceholder: String { lang == .hu ? "+ sor neve (pl. beszerzés)" : "+ row label (e.g. cost)" }
    var copy: String { lang == .hu ? "Másol" : "Copy" }
    var copied: String { lang == .hu ? "Másolva" : "Copied" }
    var undo: String { lang == .hu ? "Vissza" : "Undo" }
    var redo: String { lang == .hu ? "Újra" : "Redo" }
    var emptyTapeHint: String {
        lang == .hu
            ? "Írj be egy sort lent, vagy indíts egy üzleti sablont a Lapok fülről."
            : "Enter a line below, or start a business template from the Sheets tab."
    }

    // Templates
    var quickStart: String { lang == .hu ? "Új lap indítása" : "Start a new sheet" }
    var tplBlank: String { lang == .hu ? "Üres lap" : "Blank Sheet" }
    var tplWebshop: String { lang == .hu ? "Webshop árazás" : "Webshop Pricing" }
    var tplRestaurant: String { lang == .hu ? "Éttermi önköltség" : "Restaurant Food Cost" }
    var searchPlaceholder: String { lang == .hu ? "Keresés név, sor vagy szám alapján…" : "Search sheets, labels, numbers…" }
    var duplicate: String { lang == .hu ? "Duplikál" : "Duplicate" }
    var duplicatePromptTitle: String { lang == .hu ? "Lap duplikálása" : "Duplicate Sheet" }
    var duplicateDefaultSuffix: String { lang == .hu ? "Akciós ár" : "Promo Price" }
    var share: String { lang == .hu ? "Megosztás" : "Share" }
    var delete: String { lang == .hu ? "Törlés" : "Delete" }
    var cancel: String { lang == .hu ? "Mégse" : "Cancel" }
    var create: String { lang == .hu ? "Létrehozás" : "Create" }
    var rowsUnit: String { lang == .hu ? "sor" : "rows" }

    // FX
    var fxSend: String { lang == .hu ? "Átváltandó összeg" : "Amount to convert" }
    var fxReceive: String { lang == .hu ? "Kapott összeg (nettó)" : "Converted amount (net)" }
    var fxECBRef: String { lang == .hu ? "EKB referenciaárfolyam" : "ECB reference rate" }
    var fxECBDisclaimer: String {
        lang == .hu
            ? "Tájékoztató EKB referenciaadat (munkanapokon ~16:00 CET), nem tranzakciós ajánlat."
            : "Informational ECB reference data (business days ~16:00 CET), not a transaction quote."
    }
    var fxManualRate: String { lang == .hu ? "Saját árfolyam" : "Custom rate" }
    var fxFeeNone: String { lang == .hu ? "Nincs díj" : "No fee" }
    var fxFeePercent: String { lang == .hu ? "Díj (%)" : "Fee (%)" }
    var fxFeeFixed: String { lang == .hu ? "Fix díj" : "Fixed fee" }
    var fxFeeRow: String { lang == .hu ? "Kézi díj" : "Manual fee" }
    var fxEffectiveRate: String { lang == .hu ? "Effektív árfolyam" : "Effective rate" }
    var fxRefreshECB: String { lang == .hu ? "EKB frissítés" : "Refresh ECB" }
    var fxInsertFrozen: String {
        lang == .hu ? "Beszúrás a szalagra (rögzítve) →" : "Insert to tape (frozen rate) →"
    }

    // Settings
    var settingsTitle: String { lang == .hu ? "Beállítások" : "Settings" }
    var themeSection: String { lang == .hu ? "Megjelenés" : "Appearance" }
    var languageSection: String { lang == .hu ? "Nyelv" : "Language" }
    var vatSection: String { lang == .hu ? "Aktív ÁFA-kulcs (előbeállítás + kézi)" : "Active VAT Rate (preset + manual)" }
    var currencySection: String { lang == .hu ? "Lap alapdevizája" : "Sheet Base Currency" }
    var done: String { lang == .hu ? "Kész" : "Done" }
}
