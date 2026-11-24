#!/usr/bin/env python3
"""Generate Android values-<lang>/strings.xml for all 27 UI languages
from the iOS translation data (Birds/localization/translations.py) —
the single source of truth, so Android and iOS never drift.

Matching: each Android string's Chinese (source) value is normalized
(placeholders and literal numbers stripped) and looked up among the
catalog keys' Chinese values. A handful of Android-only strings are
hand-translated in HAND below. Count strings whose catalog entry has
plural forms become Android <plurals> resources (recordings_count,
guide_recordings, count_species); their call sites must use
pluralStringResource.

Run from the repo root:  python3 scripts/gen_android_strings.py
The zh source (values/) and en (values-en/) files are hand-maintained;
this script only (re)writes the other 25 locales.
"""
import os
import re
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "Birds", "localization"))
import translations as T  # noqa: E402

RES = os.path.join(os.path.dirname(__file__), "..", "android", "app", "src", "main", "res")

HAND = {
    'pack_preparing': {'zh-Hant': "正在準備圖鑑資料…", 'ja': "図鑑データを準備しています…", 'ko': "도감 데이터를 준비하고 있어요…", 'es': "Preparando los datos de la guía…", 'fr': "Préparation des données du guide…", 'de': "Daten des Bestimmungsbuchs werden vorbereitet…", 'pt': "Preparando os dados do guia…", 'ru': "Подготовка данных определителя…", 'it': "Preparazione dei dati della guida…", 'nl': "Gidsgegevens voorbereiden…", 'sv': "Förbereder fälthandbokens data…", 'nb': "Forbereder felthåndbokdata…", 'da': "Forbereder felthåndbogens data…", 'pl': "Przygotowywanie danych przewodnika…", 'uk': "Підготовка даних визначника…", 'hr': "Pripremanje podataka vodiča…", 'tr': "Rehber verileri hazırlanıyor…", 'cs': "Příprava dat určovací příručky…", 'sk': "Príprava dát určovacej príručky…", 'ca': "Preparant les dades de la guia…", 'fi': "Oppaan tietoja valmistellaan…", 'lt': "Ruošiami vadovo duomenys…", 'sr': "Припремање података водича…", 'hu': "A határozó adatainak előkészítése…", 'et': "Määraja andmete ettevalmistamine…"},
    'pack_downloading': {'zh-Hant': "正在下載資料包…", 'ja': "データパックをダウンロード中…", 'ko': "데이터 팩 다운로드 중…", 'es': "Descargando el paquete de datos…", 'fr': "Téléchargement du pack de données…", 'de': "Datenpaket wird heruntergeladen…", 'pt': "Baixando o pacote de dados…", 'ru': "Загрузка пакета данных…", 'it': "Download del pacchetto dati…", 'nl': "Datapakket downloaden…", 'sv': "Hämtar datapaketet…", 'nb': "Laster ned datapakken…", 'da': "Downloader datapakken…", 'pl': "Pobieranie pakietu danych…", 'uk': "Завантаження пакета даних…", 'hr': "Preuzimanje paketa podataka…", 'tr': "Veri paketi indiriliyor…", 'cs': "Stahování datového balíčku…", 'sk': "Sťahovanie dátového balíčka…", 'ca': "Baixant el paquet de dades…", 'fi': "Ladataan datapakettia…", 'lt': "Atsisiunčiamas duomenų paketas…", 'sr': "Преузимање пакета података…", 'hu': "Adatcsomag letöltése…", 'et': "Andmepaketi allalaadimine…"},
    'pack_failed': {'zh-Hant': "資料包未就緒：%1$s", 'ja': "データパックの準備ができませんでした：%1$s", 'ko': "데이터 팩 준비 실패: %1$s", 'es': "El paquete de datos no está listo: %1$s", 'fr': "Le pack de données n'est pas prêt : %1$s", 'de': "Datenpaket nicht bereit: %1$s", 'pt': "O pacote de dados não está pronto: %1$s", 'ru': "Пакет данных не готов: %1$s", 'it': "Pacchetto dati non pronto: %1$s", 'nl': "Datapakket niet gereed: %1$s", 'sv': "Datapaketet är inte redo: %1$s", 'nb': "Datapakken er ikke klar: %1$s", 'da': "Datapakken er ikke klar: %1$s", 'pl': "Pakiet danych nie jest gotowy: %1$s", 'uk': "Пакет даних не готовий: %1$s", 'hr': "Paket podataka nije spreman: %1$s", 'tr': "Veri paketi hazır değil: %1$s", 'cs': "Datový balíček není připraven: %1$s", 'sk': "Dátový balíček nie je pripravený: %1$s", 'ca': "El paquet de dades no està preparat: %1$s", 'fi': "Datapaketti ei ole valmis: %1$s", 'lt': "Duomenų paketas neparuoštas: %1$s", 'sr': "Пакет података није спреман: %1$s", 'hu': "Az adatcsomag nem áll készen: %1$s", 'et': "Andmepakett pole valmis: %1$s"},
    'license_calls': {'zh-Hant': "錄音 © 各錄音人，經 xeno-canto 分享（CC 授權）", 'ja': "録音 © 各録音者、xeno-canto 経由で共有（CC ライセンス）", 'ko': "녹음 © 각 녹음자, xeno-canto를 통해 공유(CC 라이선스)", 'es': "Grabaciones © sus autores, compartidas vía xeno-canto (licencia CC)", 'fr': "Enregistrements © leurs auteurs, partagés via xeno-canto (licence CC)", 'de': "Aufnahmen © die jeweiligen Aufnehmenden, geteilt über xeno-canto (CC-Lizenz)", 'pt': "Gravações © seus autores, compartilhadas via xeno-canto (licença CC)", 'ru': "Записи © их авторов, предоставлены через xeno-canto (лицензия CC)", 'it': "Registrazioni © dei rispettivi autori, condivise tramite xeno-canto (licenza CC)", 'nl': "Opnamen © de respectieve makers, gedeeld via xeno-canto (CC-licentie)", 'sv': "Inspelningar © respektive inspelare, delade via xeno-canto (CC-licens)", 'nb': "Opptak © de respektive opptakerne, delt via xeno-canto (CC-lisens)", 'da': "Optagelser © de respektive optagere, delt via xeno-canto (CC-licens)", 'pl': "Nagrania © ich autorzy, udostępnione przez xeno-canto (licencja CC)", 'uk': "Записи © їхніх авторів, надані через xeno-canto (ліцензія CC)", 'hr': "Snimke © njihovih snimatelja, podijeljene putem xeno-canto (CC licenca)", 'tr': "Kayıtlar © kayıt sahipleri, xeno-canto aracılığıyla paylaşıldı (CC lisansı)", 'cs': "Nahrávky © jejich autorů, sdíleno přes xeno-canto (licence CC)", 'sk': "Nahrávky © ich autorov, zdieľané cez xeno-canto (licencia CC)", 'ca': "Enregistraments © els seus autors, compartits via xeno-canto (llicència CC)", 'fi': "Äänitteet © tekijänsä, jaettu xeno-canton kautta (CC-lisenssi)", 'lt': "Įrašai © jų autorių, bendrinama per xeno-canto (CC licencija)", 'sr': "Снимци © њихових сниматеља, дељени преко xeno-canto (CC лиценца)", 'hu': "Felvételek © a felvételkészítők, megosztva a xeno-canto útján (CC licenc)", 'et': "Salvestised © nende autorid, jagatud xeno-canto kaudu (CC litsents)"},
    'all_recordings': {'zh-Hant': "全部錄音", 'ja': "すべての録音", 'ko': "모든 녹음", 'es': "Todas las grabaciones", 'fr': "Tous les enregistrements", 'de': "Alle Aufnahmen", 'pt': "Todas as gravações", 'ru': "Все записи", 'it': "Tutte le registrazioni", 'nl': "Alle opnamen", 'sv': "Alla inspelningar", 'nb': "Alle opptak", 'da': "Alle optagelser", 'pl': "Wszystkie nagrania", 'uk': "Усі записи", 'hr': "Sve snimke", 'tr': "Tüm kayıtlar", 'cs': "Všechny nahrávky", 'sk': "Všetky nahrávky", 'ca': "Tots els enregistraments", 'fi': "Kaikki äänitteet", 'lt': "Visi įrašai", 'sr': "Сви снимци", 'hu': "Összes felvétel", 'et': "Kõik salvestised"},
    'play': {'zh-Hant': "播放", 'ja': "再生", 'ko': "재생", 'es': "Reproducir", 'fr': "Lire", 'de': "Abspielen", 'pt': "Reproduzir", 'ru': "Воспроизвести", 'it': "Riproduci", 'nl': "Afspelen", 'sv': "Spela upp", 'nb': "Spill av", 'da': "Afspil", 'pl': "Odtwórz", 'uk': "Відтворити", 'hr': "Reproduciraj", 'tr': "Oynat", 'cs': "Přehrát", 'sk': "Prehrať", 'ca': "Reprodueix", 'fi': "Toista", 'lt': "Leisti", 'sr': "Пусти", 'hu': "Lejátszás", 'et': "Esita"},
    'pause': {'zh-Hant': "暫停", 'ja': "一時停止", 'ko': "일시정지", 'es': "Pausar", 'fr': "Pause", 'de': "Pause", 'pt': "Pausar", 'ru': "Пауза", 'it': "Pausa", 'nl': "Pauzeren", 'sv': "Pausa", 'nb': "Pause", 'da': "Pause", 'pl': "Pauza", 'uk': "Пауза", 'hr': "Pauza", 'tr': "Duraklat", 'cs': "Pozastavit", 'sk': "Pozastaviť", 'ca': "Pausa", 'fi': "Keskeytä", 'lt': "Pristabdyti", 'sr': "Пауза", 'hu': "Szünet", 'et': "Paus"},
    'load_failed': {'zh-Hant': "載入失敗", 'ja': "読み込みに失敗しました", 'ko': "로드 실패", 'es': "Error al cargar", 'fr': "Échec du chargement", 'de': "Laden fehlgeschlagen", 'pt': "Falha ao carregar", 'ru': "Ошибка загрузки", 'it': "Caricamento non riuscito", 'nl': "Laden mislukt", 'sv': "Inläsningen misslyckades", 'nb': "Lasting mislyktes", 'da': "Indlæsning mislykkedes", 'pl': "Ładowanie nie powiodło się", 'uk': "Помилка завантаження", 'hr': "Učitavanje nije uspjelo", 'tr': "Yükleme başarısız", 'cs': "Načtení se nezdařilo", 'sk': "Načítanie zlyhalo", 'ca': "La càrrega ha fallat", 'fi': "Lataus epäonnistui", 'lt': "Įkelti nepavyko", 'sr': "Учитавање није успело", 'hu': "A betöltés sikertelen", 'et': "Laadimine ebaõnnestus"},
    'coming_soon': {'zh-Hant': "這一頁將在下一個里程碑補齊", 'ja': "このページは次のマイルストーンで追加されます", 'ko': "이 페이지는 다음 마일스톤에서 완성됩니다", 'es': "Esta página llegará en el próximo hito", 'fr': "Cette page arrive au prochain jalon", 'de': "Diese Seite folgt im nächsten Meilenstein", 'pt': "Esta página chega no próximo marco", 'ru': "Эта страница появится в следующем этапе", 'it': "Questa pagina arriva con la prossima milestone", 'nl': "Deze pagina volgt in de volgende mijlpaal", 'sv': "Den här sidan kommer i nästa milstolpe", 'nb': "Denne siden kommer i neste milepæl", 'da': "Denne side kommer i næste milepæl", 'pl': "Ta strona pojawi się w kolejnym etapie", 'uk': "Ця сторінка з'явиться на наступному етапі", 'hr': "Ova stranica stiže u sljedećoj prekretnici", 'tr': "Bu sayfa bir sonraki aşamada gelecek", 'cs': "Tato stránka přibude v dalším milníku", 'sk': "Táto stránka pribudne v ďalšom míľniku", 'ca': "Aquesta pàgina arribarà a la propera fita", 'fi': "Tämä sivu tulee seuraavassa välitavoitteessa", 'lt': "Šis puslapis atsiras kitame etape", 'sr': "Ова страница стиже у следећој прекретници", 'hu': "Ez az oldal a következő mérföldkőnél érkezik", 'et': "See leht lisandub järgmise verstapostiga"},
    'search_no_results': {'zh-Hant': "沒找到相關鳥種", 'ja': "該当する鳥が見つかりません", 'ko': "관련 새를 찾지 못했어요", 'es': "No se encontraron aves", 'fr': "Aucun oiseau trouvé", 'de': "Keine passenden Vögel gefunden", 'pt': "Nenhuma ave encontrada", 'ru': "Подходящие птицы не найдены", 'it': "Nessun uccello trovato", 'nl': "Geen vogels gevonden", 'sv': "Inga fåglar hittades", 'nb': "Ingen fugler funnet", 'da': "Ingen fugle fundet", 'pl': "Nie znaleziono ptaków", 'uk': "Птахів не знайдено", 'hr': "Nisu pronađene ptice", 'tr': "İlgili kuş bulunamadı", 'cs': "Nebyli nalezeni žádní ptáci", 'sk': "Nenašli sa žiadne vtáky", 'ca': "No s'han trobat ocells", 'fi': "Lintuja ei löytynyt", 'lt': "Paukščių nerasta", 'sr': "Нису пронађене птице", 'hu': "Nem található madár", 'et': "Linde ei leitud"},
    # Android-only (life-list edit dialog): the iOS catalog has no
    # 保存/确认删除 keys, so these two resolve from HAND instead of
    # the catalog index.
    'save': {'zh-Hant': "保存", 'ja': "保存", 'ko': "저장", 'es': "Guardar", 'fr': "Enregistrer", 'de': "Speichern", 'pt': "Salvar", 'ru': "Сохранить", 'it': "Salva", 'nl': "Opslaan", 'sv': "Spara", 'nb': "Lagre", 'da': "Gem", 'pl': "Zapisz", 'uk': "Зберегти", 'hr': "Spremi", 'tr': "Kaydet", 'cs': "Uložit", 'sk': "Uložiť", 'ca': "Desa", 'fi': "Tallenna", 'lt': "Išsaugoti", 'sr': "Сачувај", 'hu': "Mentés", 'et': "Salvesta"},
    'confirm_delete': {'zh-Hant': "確認刪除", 'ja': "削除を確認", 'ko': "삭제 확인", 'es': "Confirmar eliminación", 'fr': "Confirmer la suppression", 'de': "Löschen bestätigen", 'pt': "Confirmar exclusão", 'ru': "Подтвердить удаление", 'it': "Conferma eliminazione", 'nl': "Verwijderen bevestigen", 'sv': "Bekräfta radering", 'nb': "Bekreft sletting", 'da': "Bekræft sletning", 'pl': "Potwierdź usunięcie", 'uk': "Підтвердити видалення", 'hr': "Potvrdi brisanje", 'tr': "Silmayı onayla", 'cs': "Potvrdit smazání", 'sk': "Potvrdit vymazání", 'ca': "Confirma l'eliminació", 'fi': "Vahvista poisto", 'lt': "Patvirtinti trynimą", 'sr': "Потврди брисање", 'hu': "Törlés megerősítése", 'et': "Kinnita kustutamine"},
}

# Android string name -> catalog key overrides where normalized matching
# is ambiguous.
FORCE = {'tag_species': 'tag.species', 'quiz_recordist': '录音：%@'}
# Android names backed by count catalog keys; emitted as <plurals>.
PLURALS = {'recordings_count', 'guide_recordings', 'count_species'}


def norm(s):
    s = re.sub(r'%(\d+\$)?[a-zA-Z]+', '', s)
    s = re.sub(r'\d+', '', s)
    return re.sub(r'\s+', '', s)


def convert_placeholders(text, zh):
    want = re.findall(r'%\d*\$?[a-zA-Z]+', zh)
    have = re.findall(r'%\d*\$?[a-zA-Z]+', text)
    if want and len(want) == len(have):
        for h, w in zip(have, want):
            text = text.replace(h, w, 1)
        return text
    return text.replace('%lld', '%d').replace('%@', '%s')


def esc(s):
    s = s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')
    return s.replace("'", "\\'").replace('"', '\\"')


def main():
    zh_xml = open(os.path.join(RES, 'values', 'strings.xml'), encoding='utf-8').read()
    pairs = re.findall(r'<string name="([^"]+)">([^<]*)</string>', zh_xml)
    # The source file keeps count resources as <plurals>; include them so
    # reruns keep emitting them (their zh 'other' text drives matching).
    for name, body in re.findall(r'<plurals name="([^"]+)">(.*?)</plurals>', zh_xml, re.S):
        other = re.search(r'quantity="other">([^<]*)</item>', body)
        if other:
            pairs.append((name, other.group(1)))

    index = {}
    for key in T.EN:
        index.setdefault(norm(T.ZH_HANS.get(key, key)), key)

    code2dict = dict(T.LANGS)
    code2dict['en'] = T.EN
    folder = {'zh-Hant': 'values-b+zh+Hant'}

    for code, d in code2dict.items():
        if code == 'en':
            continue  # values-en is hand-maintained
        lines = ['<?xml version="1.0" encoding="utf-8"?>',
                 '<!-- Generated by scripts/gen_android_strings.py from the iOS',
                 '     translation data — do not edit by hand. -->',
                 '<resources>']
        for name, zh in pairs:
            if name in PLURALS:
                continue
            if name == 'app_name':
                val = '翠語' if code == 'zh-Hant' else 'Alcedo'
            elif name in HAND:
                val = HAND[name][code]
            else:
                key = FORCE.get(name) or index[norm(zh)]
                val = convert_placeholders(d[key], zh)
            lines.append(f'    <string name="{name}">{esc(val)}</string>')
        for name, zh in pairs:
            if name not in PLURALS:
                continue
            key = FORCE.get(name) or index[norm(zh)]
            raw = d[key]
            lines.append(f'    <plurals name="{name}">')
            if isinstance(raw, dict):
                for q in ('one', 'few', 'many', 'other'):
                    if q in raw:
                        lines.append(f'        <item quantity="{q}">{esc(convert_placeholders(raw[q], zh))}</item>')
            else:
                lines.append(f'        <item quantity="other">{esc(convert_placeholders(raw, zh))}</item>')
            lines.append('    </plurals>')
        lines.append('</resources>')
        outdir = os.path.join(RES, folder.get(code, f'values-{code}'))
        os.makedirs(outdir, exist_ok=True)
        with open(os.path.join(outdir, 'strings.xml'), 'w', encoding='utf-8') as f:
            f.write('\n'.join(lines) + '\n')
        print('wrote', outdir)


if __name__ == '__main__':
    main()
