# firefox-autoconfig-skill

Claude-Skill: **Firefox per Autoconfig erweitern, statt Add-ons zu signieren.**

Firefox-Release installiert dauerhaft nur von Mozilla signierte Erweiterungen,
und viele Interna (interne Berechtigungen, Startverhalten, UI in der
Navigationsleiste) sind über die WebExtension-API gar nicht erreichbar. Der
Autoconfig-Weg — ein privilegiertes Skript im Installationsordner — kommt ohne
Mozilla-Konto, ohne Signatur und ohne Neustart pro Änderung aus.

`SKILL.md` beschreibt den Weg inklusive der Fallen, die in Firefox 162 real
Zeit gekostet haben:

- `general.config.obscure_value` = 13 schneidet die ersten 13 Bytes der `.cfg` weg
- `general.config.filename` in `prefs.js` wird ignoriert
- im Autoconfig-Kontext fehlen `ChromeUtils`, `Services`, `Cu.importESModule`; `CustomizableUI` lädt nicht
- der XPCOM-Permission-Manager hat kein `add()` mehr
- `PopupNotifications.show` verwirft Aktionen ohne truthy `accessKey`
- `uri.host` wirft bei `about:`-Seiten
- `TabSelect` allein hält ein Toolbar-Icon nicht aktuell

## Inhalt

```
SKILL.md          das Skill selbst
reference/        fertige Referenzimplementierung
```

`reference/` ist ein funktionierender Toolbar-Button, der die Domain des
aktuellen Tabs in die Ausnahmen von „Cookies und Website-Daten beim Schließen
von Firefox löschen“ setzt (Berechtigungstyp `persist-data-on-shutdown` in
`permissions.sqlite`), inklusive Einbau-, Deinstallations- und Prüfskript.

## Als Claude-Skill installieren

```powershell
Copy-Item -Recurse .\SKILL.md "$env:USERPROFILE\.claude\skills\firefox-autoconfig-widget\" -Force
```

(Oder den Ordner nach `~/.claude/skills/firefox-autoconfig-widget/` kopieren,
sodass `SKILL.md` direkt darin liegt.)

## Referenzimplementierung einbauen

```powershell
powershell -ExecutionPolicy Bypass -File .\reference\install.ps1
```

Schreibt `autoconfig.js` und `firefox-persist.cfg` in den
Firefox-Installationsordner (UAC-Dialog bestätigen), danach Firefox neu
starten. `uninstall.ps1` baut es wieder aus, `list-exceptions.py` zeigt die
gesetzten Ausnahmen.

## Lizenz

GNU General Public License v3.0 — siehe [`LICENSE`](LICENSE).
Wer das Werkzeug weiterreicht oder verändert, muss den Quelltext offenlegen
und ebenfalls unter der GPL v3 stellen.

## Sicherheitshinweis

Der Autoconfig-Code läuft mit vollen Browser-Rechten, ist nicht in
`about:addons` sichtbar, nicht per Klick abschaltbar und nicht updatefähig. Er
gehört in den Installationsordner, für den man Administratorrechte braucht —
behandle ihn wie eine Systemanpassung, nicht wie eine Erweiterung.
