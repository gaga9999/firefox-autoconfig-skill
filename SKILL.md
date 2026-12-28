---
name: firefox-autoconfig-widget
description: Change Firefox itself (toolbar button, menu entry, startup behaviour) with a privileged Autoconfig script in the install directory instead of signing a WebExtension — the way to go whenever the change touches browser internals no add-on API exposes, such as the "delete cookies and site data when Firefox closes" exception list in permissions.sqlite. Covers why unsigned add-ons cannot be installed on release builds, the Firefox 162 traps (general.config.obscure_value=13, no ChromeUtils/Services in the autoconfig context, CustomizableUI not loadable), and a proven install/uninstall/test workflow that leaves the user's running session untouched. Use when the user wants a Firefox button or automation for something no add-on API reaches, says "Firefox-Plugin ohne Signierung", "Autoconfig", "das geht nicht als Add-on", or asks why an unsigned add-on will not install.
---

# Firefox per Autoconfig erweitern (statt Add-ons zu signieren)

Referenzimplementierung: `reference/` in diesem Repo — ein fertiger
Toolbar-Button, der die Domain des aktuellen Tabs in die Ausnahmen von
„Cookies und Website-Daten beim Schließen von Firefox löschen“ setzt.
Entstanden als Werkzeug für eine konkrete Installation; hier liegt die
verallgemeinerte Fassung.

## Wann dieser Weg

Wenn die Änderung **Browser-Interna** betrifft, die keine WebExtension-API
erreicht: interne Berechtigungen (`permissions.sqlite`), Startverhalten,
UI-Elemente in der Navigationsleiste, Dinge, die vor dem ersten Fenster
passieren müssen.

Wenn nur `browser.*`-APIs gebraucht werden, ist ein normales Add-on besser —
es ist signiert, updatefähig, abschaltbar und gekapselt.

## Warum nicht signieren

- **Release-Firefox installiert dauerhaft nur AMO-signierte Erweiterungen.**
  `xpinstall.signatures.required = false` wirkt in Release-Builds nicht
  (nur Nightly/Developer Edition/unbranded). Ein selbstgebautes XPI wird
  abgelehnt.
- **Temporäre Add-ons** über `about:debugging` umgehen die Signatur, sind aber
  nach dem nächsten Neustart weg — als Dauerlösung unbrauchbar.
- **Ein signiertes Add-on hilft hier trotzdem nicht:** die Ausnahmenliste ist
  keine Einstellung, sondern eine Berechtigung in `permissions.sqlite`. Die
  WebExtension-API hat dafür keinen Zugriff. Man bräuchte native Messaging plus
  Schreibzugriff auf die DB — und DB-Schreiben wird erst beim nächsten Start
  gelesen.

Autoconfig umgeht die Signatur nicht durch Aushebeln, sondern durch einen
anderen Ausführungspfad: Code im Installationsordner, den Firefox selbst
startet. Dafür braucht es Administratorrechte (UAC) — also ohnehin die
Rechte, die man für Codeausführung bräuchte.

## Aufbau

Drei Teile, alle im Firefox-Installationsordner (`C:\Program Files\Mozilla Firefox`):

| Datei | Zweck |
|---|---|
| `defaults/pref/autoconfig.js` | Zeiger: `general.config.filename`, `obscure_value`, `sandbox_enabled` |
| `firefox-persist.cfg` | das eigentliche Programm (wird bei jedem Start ausgeführt) |
| `install.ps1` / `uninstall.ps1` | Einbau mit UAC-Selbsterhöhung, Sicherung fremder `autoconfig.js` |

`autoconfig.js` (erste Zeile wird ignoriert, daher Kommentar):

```js
// erste Zeile
pref("general.config.filename", "firefox-persist.cfg");
pref("general.config.obscure_value", 0);
pref("general.config.sandbox_enabled", false);
```

## Die Fallen (Firefox 162, alle real aufgetreten)

1. **`general.config.obscure_value` steht auf 13.** Firefox schneidet die
   ersten 13 Bytes der `.cfg` weg — aus `// Kommentar` wird `-ntar …`, das
   Skript ist stumm kaputt, ohne Fehlermeldung. Auf `0` setzen.
2. **`general.config.obscure_filename` gibt es nicht mehr.** Taucht in alten
   Anleitungen auf, wird ignoriert. Prüfen mit: Strings in `xul.dll` suchen.
3. **`general.config.filename` aus `prefs.js` wirkt nicht.** Nur
   `defaults/pref/*.js` im Installationsordner zählt. Getestet: Eintrag in
   `prefs.js` plus absoluter Pfad → Skript läuft nicht.
4. **Im Autoconfig-Kontext fehlen `ChromeUtils`, `Services` und
   `Cu.importESModule`.** `Components` existiert, `Components.utils` auch,
   aber ohne `importESModule`. `CustomizableUI` ist dort **nicht** ladbar
   (`Failed to load resource:///modules/CustomizableUI.sys.mjs`).
5. **Der XPCOM-Permission-Manager hat kein `add()` mehr.**
   `@mozilla.org/permissionmanager;1` liefert ein Objekt ohne `add`/
   `testPermission`. Rechte laufen über `window.Services.perms`.
6. **`PopupNotifications.show` verwirft Aktionen ohne truthy `accessKey`.**
   Die Prüfung im FF-Quelltext:
   `!a || typeof a.callback != "function" || !a.label || !a.accessKey`.
   `accessKey: null` oder weglassen → „invalid secondaryActions“.
7. **`uri.host` wirft bei `about:`-Seiten** (`NS_ERROR_FAILURE`).
   Erst `uri.scheme` prüfen, dann `host` in try/catch lesen.

## Rezept: Berechtigung setzen

Über das Fenster, weil nur dort `Services` existiert:

```js
var uri = win.Services.io.newURI("https://" + host + "/", null, null);
var principal = win.Services.scriptSecurityManager.createContentPrincipal(uri, {});
win.Services.perms.addFromPrincipal(principal, TYPE, 1 /*ALLOW_ACTION*/, 0 /*EXPIRE_NEVER*/);
win.Services.perms.testPermissionFromPrincipal(principal, TYPE);   // 1 = erlaubt
win.Services.perms.removeFromPrincipal(principal, TYPE);
```

Wirkt **sofort**, ohne Neustart, weil es über die laufende
Berechtigungsverwaltung geht. Für die Shutdown-Ausnahmen ist `TYPE`
`persist-data-on-shutdown`; geschrieben wird je `https://host` und `http://host`,
genau wie Firefox' eigener Dialog.

## Rezept: Toolbar-Button ohne CustomizableUI

```js
var btn = win.document.createXULElement("toolbarbutton");
btn.id = "mein-button";
btn.setAttribute("class", "toolbarbutton-1 chromeclass-toolbar-additional");
btn.setAttribute("label", "…");
btn.setAttribute("image", "data:image/svg+xml;base64,…");   // Icon als Data-URI
btn.addEventListener("command", function (e) { /* … */ }, false);
var navbar = win.document.getElementById("nav-bar");
var panel = win.document.getElementById("PanelUI-button");
if (panel && panel.parentNode === navbar) navbar.insertBefore(btn, panel);
else navbar.appendChild(btn);
```

Timing: nicht beim Laden der `.cfg` (Fenster existiert noch nicht), sondern
per `nsIObserverService` an `final-ui-startup` und
`browser-delayed-startup-finished`. Nach dem Anpassen-Modus über
`aftercustomization` wieder einhängen.

Ein im Autoconfig-Kontext erzeugtes nsIObserver-Objekt braucht ein eigenes
`QueryInterface`, das auf `nsIObserver`/`nsISupports` antwortet.

## Rezept: Icon aktuell halten

`TabSelect` allein reicht **nicht**: beim Wechsel auf einen neuen Tab ist
`currentURI` noch `about:blank`, und beim Navigieren im selben Tab feuert das
Ereignis gar nicht. Folge: Icon bleibt grau, obwohl der Zustand stimmt — und
ein Klick auf eine bereits gesetzte Ausnahme würde sie entfernen. Deshalb:

- `TabSelect` und `TabAttrModified` am `tabContainer`
- `pageshow` am `gBrowser` (capture)
- Observer `perm-changed` (Typ vergleichen), damit Änderungen aus den
  Einstellungen sofort ankommen

## Testen, ohne die laufende Sitzung anzufassen

```powershell
# Wegwerf-Profil, eigenes Fenster, stört das echte Profil nicht
firefox.exe -no-remote -profile C:\...\tmp\probe about:blank
# schnell und ohne Fenster (prefs werden beim Beenden geschrieben)
firefox.exe -no-remote -headless -profile C:\...\tmp\probe --screenshot out.png about:blank
```

- Autoconfig gilt **appweit**, also auch im Wegwerf-Profil — ideal zum Testen.
- Externe Zustände nachstellen: `permissions.sqlite` aus dem echten Profil
  kopieren, dann eine URL öffnen und das Log prüfen.
- Selbsttest hinter einem Pref (`…selftest = true`) bauen, der
  schreiben/lesen/löschen durchspielt und ins Log schreibt; in
  `browser-delayed-startup-finished` auslösen, wenn ein Fenster existiert
  (vorher gibt es kein `Services`).
- Headless hat **kein** `navigator:browser`-Fenster: UI-Code dort nicht testen,
  nur die Logik.

## Diagnose

- Logdatei ins Profil schreiben (`ProfD` per `nsIProperties`), nicht in den
  Installationsordner (nicht beschreibbar).
- Prefs als Zustandsanzeige: `<name>.loaded` (Version + Zeitstempel),
  `<name>.lastError` (Stacktrace). Beide landen in `prefs.js` — allerdings erst
  beim Beenden, daher zusätzlich die Logdatei.
- Fehler im Autoconfig brechen den Start **nicht** ab; ohne Log sucht man blind.

## Einbau

`install.ps1` erkennt fehlende Elevation und startet sich per
`Start-Process -Verb RunAs` selbst neu. Vorhandene fremde `autoconfig.js`
sichern (`*.before-<name>`), `uninstall.ps1` stellt sie zurück. Danach ist ein
Firefox-Neustart nötig (Autoconfig wird nur beim Start gelesen).

## Grenzen, die man dem Nutzer sagen muss

- Läuft mit vollen Browser-Rechten (`sandbox_enabled = false`) — keine
  Manifest-Berechtigungen, keine Nutzerbestätigung.
- Nicht in `about:addons`, nicht per Klick abschaltbar, kein Update-Mechanismus,
  kein AMO-Review, keine Blocklist.
- Mozilla baut den Mechanismus um; nach großen Updates prüfen, ob die Dateien
  noch greifen, und `install.ps1` ggf. erneut ausführen.
- Enterprise-Policies (`policies.json` → `Preferences`) können die
  `general.config.*`-Prefs überschreiben.
