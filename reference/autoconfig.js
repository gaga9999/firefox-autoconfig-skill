// persist-exceptions — aktiviert das Autoconfig-Skript (erste Zeile wird ignoriert)
pref("general.config.filename", "firefox-persist.cfg");
// Ohne diese Zeile schneidet Firefox die ersten 13 Bytes der .cfg weg (Default 13).
pref("general.config.obscure_value", 0);
// Voller Chrome-Kontext statt eingeschraenkter Sandbox (fuer Components/XPCOM).
pref("general.config.sandbox_enabled", false);
