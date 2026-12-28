# persist-exceptions — Firefox-Button „Beim Beenden behalten“

Setzt per Klick die Domain des aktuellen Tabs in die Ausnahmenliste von
**Einstellungen → Datenschutz & Sicherheit → Cookies und Website-Daten →
„Cookies und Website-Daten löschen, wenn Firefox geschlossen wird“ → Ausnahmen verwalten**.

Nochmal klicken nimmt die Domain wieder heraus. Der Hinweis nach dem Klick hat
zusätzlich einen Knopf **Rückgängig**.

Das Symbol sitzt rechts in der Navigationsleiste: ein grauer Punkt
(Domain wird beim Beenden gelöscht) bzw. ein grüner Punkt (Domain bleibt).

## Warum kein normales Add-on?

Firefox Release installiert nur von Mozilla signierte Erweiterungen dauerhaft,
und die WebExtension-API hat **keinen** Zugriff auf diese Ausnahmenliste — die
Liste ist keine Einstellung, sondern eine Berechtigung (`persist-data-on-shutdown`)
in `permissions.sqlite`. Ein signiertes Add-on bräuchte einen nativen Helfer,
der in die Datenbank schreibt, und das wirkt erst nach einem Neustart.

Dieses Widget läuft privilegiert im Browser (Autoconfig) und setzt die
Berechtigung **sofort**, ohne Neustart und ohne Konto bei addons.mozilla.org.

## Installation

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Der Aufruf startet sich selbst mit Administratorrechten neu (UAC-Dialog
bestätigen) und schreibt zwei Dateien:

| Datei | Ziel |
|---|---|
| `autoconfig.js` | `<Firefox>\defaults\pref\autoconfig.js` |
| `firefox-persist.cfg` | `<Firefox>\firefox-persist.cfg` |

Danach **Firefox neu starten**. Der Button erscheint automatisch in der
Navigationsleiste, direkt links vom Anwendungsmenü.

## Bedienung

| Situation | Verhalten |
|---|---|
| Domain ist **keine** Ausnahme | grauer Punkt |
| Domain ist Ausnahme | grüner Punkt, Tooltip mit Domain |
| Klick (nicht Ausnahme) | Domain wird Ausnahme, Hinweis oben |
| Klick (Ausnahme) | Ausnahme wird entfernt, Hinweis oben |
| Seite ohne Web-Domain (`about:`, `file:`) | Hinweis, keine Änderung |

Gespeichert wird jeweils `https://<domain>` **und** `http://<domain>` — genau
so, wie es der Firefox-Dialog selbst macht, wenn man eine Domain ohne Schema
eingibt. Unterdomains sind eigene Einträge: `www.example.com` deckt
`example.com` nicht ab.

## Prüfen

```powershell
python -I .\list-exceptions.py
```

Listet alle Einträge des Typs `persist-data-on-shutdown`.
Alternativ in Firefox: Einstellungen → Datenschutz → Ausnahmen verwalten.

Das Skript führt ein Protokoll im Profil:
`<Profil>\persist-exceptions.log` (Start, eingefügter Button, jede Änderung,
Fehler). Fehler stehen zusätzlich in `about:config` unter
`persist-exceptions.lastError`. Welcher Stand geladen ist, zeigt
`persist-exceptions.loaded`.

Selbsttest der Berechtigungs-Schnittstelle (schreibt und entfernt eine
Wegwerf-Domain):

```
about:config → persist-exceptions.selftest = true → Firefox neu starten
```

## Deinstallieren

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
```

Entfernt beide Dateien (und stellt eine vorher vorhandene fremde
`autoconfig.js` aus der Sicherung wieder her). Die gesetzten Ausnahmen
bleiben in Firefox erhalten.

## Technische Notizen

- Berechtigungstyp `persist-data-on-shutdown`, `ALLOW_ACTION`, `EXPIRE_NEVER`
  — identisch zu dem, was der Firefox-Dialog schreibt.
- `autoconfig.js` setzt drei Prefs: `general.config.filename`,
  `general.config.obscure_value = 0` (sonst schneidet Firefox die ersten
  13 Bytes der `.cfg` weg) und `general.config.sandbox_enabled = false`.
- Der Autoconfig-Kontext hat in Firefox 162 **kein** `ChromeUtils`/`Services`
  und kein funktionierendes `Cu.importESModule`; `CustomizableUI` ist dort
  nicht ladbar. Der Button wird deshalb direkt per DOM in `#nav-bar`
  eingefügt, und die Berechtigungen laufen über `window.Services.perms`
  (`addFromPrincipal`/`testPermissionFromPrincipal`/`removeFromPrincipal`).
- Icon-Aktualisierung an `TabSelect`, `TabAttrModified` und `pageshow` sowie
  am Observer `perm-changed`. `TabSelect` allein reicht nicht: beim Wechsel
  auf einen neuen Tab ist `currentURI` noch `about:blank`, und beim
  Navigieren im selben Tab feuert es gar nicht — das Icon blieb dann grau,
  obwohl die Ausnahme existierte.
- `PopupNotifications.show` prüft Aktionen mit
  `isInvalidAction()`: `callback` muss eine Funktion sein, `label` und
  **`accessKey` truthy** — ohne `accessKey` bricht der Hinweis mit
  „invalid secondaryActions“ ab.
- Fehler im Skript brechen den Browserstart nicht ab; sie landen im Log und
  in `persist-exceptions.lastError`.
- Firefox-Updates ersetzen den Installationsordner nicht vollständig; die
  beiden Dateien bleiben in der Regel erhalten. Nach einem grossen Update
  lohnt ein Blick, ob der Button noch da ist — sonst `install.ps1` erneut
  ausführen.
