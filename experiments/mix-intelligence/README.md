# Mix Intelligence 0.2.0-test1

Eigenständiges ReaScript für REAPER 7. Die Testversion bearbeitet EQ und Pegel ausgewählter Spuren und bietet einen lautheitsangepassten Hörvergleich. Die Verarbeitung läuft offline.

## Installieren und aktualisieren

1. Im GitHub-Prerelease **Mix-Intelligence-0.2.0-test1-Installer.lua** herunterladen.
2. In REAPER **Actions → Show action list → New action → Load ReaScript** öffnen und den Installer auswählen. Den Installer ausführen und bestätigen.
3. In der Aktionsliste **Mix Intelligence** starten. Bei Updates die laufende Mix-Intelligence-Sitzung schließen und den Installer der neuen Version ausführen. **Update** im Fenster verweist auf die Downloads. Ältere Effektdateien bleiben für gespeicherte Projekte verfügbar.

## Synthwave-Hörtest

1. Eine Projektkopie öffnen. Wiedergabe und Wiederholung ausschalten. Zwei bis 32 Spuren und einen aussagekräftigen Zeitbereich von 3 bis 60 Sekunden wählen. Hinter dem Abschnitt mindestens eine halbe Sekunde Material lassen.
2. **Mix Intelligence** starten und den **Ultra-Lead** schützen. Weitere unangetastete Spuren lassen sich im Fenster markieren. **Analyse starten**.
3. **A · Original** und **B · Korrektur** spielen denselben Abschnitt. Der Master-Abgleich dämpft für die Vorschau jeweils die lautere Fassung. Auf Verständlichkeit des Leads, Drive, Transienten und Klangcharakter achten.
4. **Übernehmen** behält den Spur-EQ und den begrenzten Spurtrim. **Verwerfen**, Escape oder das Schließen des Fensters entfernen die temporären Effekte. Eine übernommene Korrektur kann über REAPERs Undo rückgängig gemacht werden.

## Messung und Einsatzgrenzen

Gemessen werden synchrone 100-ms-Stereo-Energiefenster nach den Spur-FX, mit den konstanten Spur- und Masterpegeln eingerechnet. Das Verfahren sucht nach wiederkehrender spektraler Konkurrenz zur geschützten Spur. Es prüft bis zu drei Varianten mit jeweils einer Bandabsenkung bis 3 dB und einem Ausgangstrim bis 1,5 dB pro bearbeiteter Spur. Die Kontrollmessung prüft Bandabsenkung, geschützte Signale und Master-Spitzen. Der A/B-Abgleich verwendet gegatete K-gewichtete Energie als Lautheitsschätzung. Die Vorschau-Dämpfung entfällt bei Übernahme.

Messspuren müssen direkt zum Stereo-Master führen. Folder, Sends/Returns, Automation, Solo, variable Wiedergaberate und Hardware-Ausgänge auf einzelnen Spuren sind ausgeschlossen. Vorhandene Master-FX liegen vor der Messung. Nachgelagerte Monitoring-FX und Hardware-Lautstärke fließen in die Messung nicht ein. Während der Sitzung keine Spur- oder Projekteinstellungen ändern und das Projekt erst nach Übernahme oder Verwerfen speichern. Bei instabilem Audio oder zu wenigen synchronen Fenstern wird abgebrochen. Bei Wiederholungen eines bereits bearbeiteten Abschnitts die vorige Korrektur vorab rückgängig machen.

Die ersten technischen Prüfungen verwenden synthetisches Audiomaterial. Der musikalische Hörtest mit Ultra und die visuelle Abnahme unter Windows/macOS stehen separat aus.
