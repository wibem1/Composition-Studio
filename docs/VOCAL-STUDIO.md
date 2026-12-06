# Vocal Studio – verbindliches Fach- und Entwicklungskonzept

Stand 06.12.2026 · vom Projektinhaber bestätigte Zielrichtung · **GEPLANT**, keine Produktfreigabe. Technischer Ausgangspunkt: Vocal Composition Probe 0.1.1; veröffentlichte Composition-Studio-Testfassung 1.6-test8 bleibt unverändert.

## Modulgrenze (Beschluss 06.12.2026)

Dieses Dokument beschreibt **Vocal Composition**, die Neukomposition. [Vocal Alignment](VOCAL-ALIGNMENT.md) ist ein eigenständiges Modul für vorhandene MIDI-Songs, mit separatem Entwicklungszweig, Modulversionen, Tests und Freigabe. Beide nutzen nur tatsächlich gemeinsame Komponenten (Textanalyse, SynthV-Adapter, REAPER-Anbindung, KI-Modellverwaltung); keines setzt die Fertigstellung des anderen voraus. Keine Audio-/YouTube-Analyse. Beide sind für die helle Studioansicht vorgesehen.

## 1. Ziel und Abgrenzung

Aus einem Liedtext entsteht eine musikalisch überzeugende, vollständig bearbeitbare Komposition aus Gesang und Instrumentalbegleitung. Composition Studio komponiert beide gemeinsam; Synthesizer V übernimmt die Gesangssynthese, REAPER die instrumentale Wiedergabe und Produktion, beispielsweise mit Pianoteq. Keine separate Anwendung, keine eigene DAW, keine eigene Gesangssynthese als Voraussetzung. Kein bloßer MIDI-Export mit anschließendem manuellem Neueingeben des Textes. Ziel ist eine durchgängige Bedienung aus Composition Studio nach einmaliger Einrichtung der vorhandenen Instrumente.

Die KI ist Komponist und musikalischer Dialogpartner, nicht nur Akkordgenerator. Gesang und Begleitung sollen als zusammenhängendes Werk entstehen: Stil, Form, Motive, Harmonik, Rhythmus, Phrasierung, Ausdruck und Besetzung aufeinander abstimmen. Begleitung darf eigenständig, kontrapunktisch oder motivisch gestaltet sein; nicht grundsätzlich die Gesangsmelodie verdoppeln oder nur Akkorde liefern. Keine pauschale Festlegung auf Pop oder Kunstlied.

## 2. Bedienkonzept

Eigener Arbeitsbereich „Vocal Studio“ in der vorhandenen großen, hellen, skalierbaren Studioansicht. Die Kompaktansicht bleibt unverändert. Gemeinsame KI-Anbieter-/Modellwahl, Denksteuerung, Chat, Updatefunktion und Projektverwaltung nutzen; keine zweite unabhängige Oberfläche oder Schlüsselverwaltung. Große lesbare Schrift, klar gegliederte Bedienelemente, keine überladenen dauerhaften Spezialparameter.

Vorgesehene Bereiche: Liedtexteditor (Strophen, Zeilen, Refrains), verständliche Textanalyse, musikalische Wünsche/Chat, Besetzung und Instrumentenzuordnung, Kompositionsvorschlag mit Prüfstatus, Übernehmen und Anhören. Tonart, Tempo, Taktart, Form, Stimmumfang und Stil können ausdrücklich vorgegeben oder der KI überlassen werden. Technische Diagnose nur bei Bedarf. Auswahl installierter Instrumente und bereits geladener Instanzen; nur tatsächlich unterstützte Stimmen/Parameter anbieten. Manuelle Stimmenwahl in SynthV als zulässiger erster Schritt, solange API-Auswahl nicht nachgewiesen ist.

## 3. Durchgängiger Arbeitsablauf

1. Liedtext eingeben, Sprache und Besetzung (zunächst eine Gesangsstimme und Klavier) wählen; musikalische Wünsche formulieren.
2. Text analysieren: Silben, Wort- und Satzbetonung, Prosodie, sinnvolle Atemstellen, Strophen-/Refrainstruktur. Unsicherheiten kenntlich machen; Zeilenumbruch ist nicht automatisch Atemstelle. Analyse verständlich anzeigen.
3. Dialog: KI erläutert bzw. klärt musikalische Vorstellungen; Nutzer kann Text, Silbentrennung, Betonung, Form und Stil korrigieren. Textänderung erfordert erneute betroffene Analyse. Erst ausdrückliche Zustimmung löst Komposition aus.
4. Gemeinsamer Kompositionsauftrag für Gesang und Begleitung; eine konsistente musikalische Zeitachse und Form. Kein voneinander unabhängiges Generieren zweier unverbundener Spuren. Technische Aufteilung der KI-Aufrufe nur bei Bedarf, mit gemeinsamem musikalischem Kontext.
5. Validierten Vorschlag mit vollständigem Text, Gesangsnoten und Begleitung speichern; Fehler verständlich lokalisieren, soweit eindeutig korrigieren, bei verbleibenden Problemen gezielt überarbeiten lassen. Keine unnötige kostenpflichtige Neugenerierung.
6. Nach Bestätigung Gesangsdaten an die gezielt identifizierte SynthV-Plugininstanz und Begleitung als editierbares MIDI an REAPER übergeben; ausgewählte VST-Instrumente verwenden. Gemeinsames Tempo, Taktart, Projektposition und musikalische Dauer kontrollieren. Bei fehlender Verbindung Vorschlag erhalten und Fehler melden; nicht als erfolgreich übertragen anzeigen.
7. REAPER ist der Wiedergabe-, Arrangement- und Mix-Host. Start, Stopp, Positionssprung, erneute Wiedergabe und Speichern/Öffnen müssen synchron funktionieren. Keine doppelte klingende MIDI-Gesangsstimme.
8. Gezielte Änderungen im Dialog oder im jeweiligen Editor vornehmen; bestehende manuelle Bearbeitungen erkennen, vor Überschreiben warnen, betroffene Teile nach Freigabe aktualisieren. Nicht betroffene Spuren, Noten, Text und Ausdruck erhalten.

## 4. Musikalische Anforderungen

- Vollständige Textvertonung ohne ausgelassene, hinzugefügte oder unbeabsichtigt wiederholte Wörter; geplante Wiederholungen und Refrains ausdrücklich modellieren. Silben an echte Gesangsnoteneinsätze binden; Melismen und Pausen sinnvoll darstellen, keine erfundenen Silben.
- Deutsche Sprache als wichtiges Ziel; natürliche Wort- und Satzakzente, sinnvolle metrische Betonung, Vokallängen, Phrasen, Atemstellen. Englischer Hosttest beweist keine deutsche Aussprache. Sprach-/Stimmenfähigkeit der vorhandenen SynthV-Stimmen und tatsächliches Hörergebnis prüfen.
- Singbarer Umfang, sinnvolle Intervalle, Register, Atemlängen, expressive Phrasen und Textverständlichkeit. Melodische und harmonische Qualität ist nicht allein durch Strukturtests nachweisbar.
- Instrumentalbegleitung musikalisch eigenständig, stilgerecht, spielbar und passend zur Stimme. Instrumentenspezifischer Tonumfang und Spielbarkeit; dynamische Gestaltung, Artikulation und bei Klavier ggf. Pedal. Gesang und Begleitung rhythmisch und harmonisch aufeinander beziehen, bewusste Dissonanzen nicht mechanisch beseitigen.
- Vorspiel, Zwischenspiel, Nachspiel und unterschiedliche Strophenformen nach Wunsch. Kein starres Schema; später Duette, mehrstimmiger Gesang, Chor und beliebige Instrumentalbesetzungen.
- Gezielte Revision: z. B. „Gestalte die Klavierbegleitung abwechslungsreicher“, „weniger sprunghafte Melodie“, „betone das letzte Wort“, „füge vier Takte Zwischenspiel ein“. Umfang der Änderung und Auswirkungen auf Zeitachse/Text vorher erkennen.

## 5. Architektur und Wiederverwendung

Composition Studio bleibt zentrale Steuerung. Separat testbare Module für Textanalyse/Prosodie, gemeinsame Vocal Composition, Projekt-/Vorschlagszustand und SynthV-Adapter. Bestehende MIDI-Planung/Commit, KI-Anbieter, Modelllisten, Diagnose, Historie, Quellschutz und Updateweg wiederverwenden. Vorarbeiten des Maestro Composition Lab (Textanalyse, mehrstufiger Dialog, Silbenprüfung und Reparatur) auf Quellstand, Lizenz und Eignung prüfen; keine Laufzeitabhängigkeit von Maestro und keine ungeprüfte Kopie. Bestehende Lua-Quellmodularisierung unter src/ und Generator verwenden; ausgelieferte Runtime nicht von Hand bearbeiten.

Gemeinsames versioniertes Musikdatenformat: Projekt-/Vorschlags-ID, gemeinsamer Start und musikalische Zeitbasis, Tempo-/Taktkarte, Abschnitte, Sprach-/Textreferenz und Silbenzuordnung, Gesangsnoten (Tonhöhe, Einsatz, Dauer, Text/Melisma), instrumentale Spuren samt Ausdruck und Zielinstanzen. Exakte Schnittstelle erst nach Analyse vorhandener Engine-Formate festlegen; kein unnötiger paralleler Kompositionskern. Daten validieren, keine Ausführung von Modelltext als Code.

SynthV-Adapter: vorhandene SynthV Agent Bridge als Kandidat prüfen, insbesondere Lizenz, Version, tatsächliche Operationen, Zuordnung zur in REAPER geladenen Instanz, Zeitüberschreitungen, Verbindungsabbruch und Rücklesen. Keine Installation oder Übernahme ungeprüfter Fremdkomponenten. Falls ungeeignet, schmale eigene lokale Schnittstelle anhand offizieller Skript-API erwägen. ARA nur einsetzen, soweit reale Hosttests Vorteile belegen. Kein öffentlicher Netzwerkdienst und keine pauschale UI-Automatisierung. REAPER bleibt maßgebliche musikalische Zeitachse; ohne automatische Tempokartenübernahme explizite Übereinstimmung prüfen oder Abweichung melden.

## 6. Projektgedächtnis und Änderungsintegrität

Projektbezogen Originaltext, freigegebene Analyse, musikalische Wünsche/Entscheidungen, Form, Besetzung, Vorschläge, angewandte Revisionen und stabile Zielzuordnungen speichern; Wiederöffnen darf keine neue KI-Anfrage erfordern. SynthV-Pluginzustand und REAPER-Projektpersistenz real prüfen; gespeicherte Zuordnung nicht mit bestätigter aktueller Verbindung verwechseln. Keine API-Schlüssel in Projektdiagnosen. Keine Liedtexte oder Werkdaten automatisch ins öffentliche GitHub-Repository übertragen.

Vor Änderungen aktuelle Quell-/Zielzustände prüfen. Vorschau, ausdrückliche Übernahme, Rücklesen und Rücknahme; REAPER-Undo allein ist kein Nachweis der Rücknahme in SynthV. Über beide Systeme konsistente Sicherung bzw. kompensierende Rücknahme entwickeln und Teilfehler anzeigen. Keine stillen Duplikate oder Überschreibung vorhandener manueller Musik. Bestehende Projekte und andere Studio-Module schützen.

## 7. Entwicklungspakete und Abnahme

A. **Technische Machbarkeit:** Probe 0.1.1 in leerem REAPER-Projekt mit acht Takten Klavier und 24 englischen Gesangsnoten ausführen. Echte Plugininstanz, Wiedergabe, Start bei Takt 5, Stop/Neustart und Projektwiederöffnung nachweisen. Fehler und installierte Versionen erfassen; keine KI-Kosten. Stand laut bisheriger Projektakte: Mocktests, realer Host offen.

B. **Automatischer Transfer:** Lesende Zielprüfung, validierte Übertragung von Noten/Text/Timing, Rücklesen, zweiter Transfer ohne Duplikate, gezielte Änderung und Ablehnung falscher Instanz. Fehler/Timeout/Abbruch ohne Verlust des Vorschlags. Bridge-Installation nur bewusst, minimaler Setup-Aufwand. Erst nach echter Plugin-Gegenprobe als funktionsfähig bezeichnen.

C. **Musikalischer Kern:** Textanalyse/Dialog und gemeinsame Komposition mit der bestehenden Engine; Offlinefixtures für Deutsch/Englisch, mehrstrophige Texte, Melismen, Atemstellen, Taktfüllung, Textvollständigkeit und Instrumentumfang. Erstes echtes Lied mit einer Stimme und Klavier, begrenzte bewusst ausgelöste KI-Aufrufe; musikalische Hörabnahme durch Projektinhaber.

D. **Studiointegration:** Eigener heller Arbeitsbereich, vollständige Bedienung von Text bis Wiedergabe; bestehende Kompaktansicht, Chat, Modellwahl und Updater unverändert funktionsfähig. Native UI-Prüfung bei üblicher Skalierung und Fenstergröße, Speichern/Öffnen, Fehler- und Abbruchfälle, vorhandene Layout-/Workflow-/Update-Regressionen. Neue eindeutige Testversion über bestehenden Buildweg, Veröffentlichung erst nach erforderlichen Prüfungen.

E. **Ausbau:** Selektive Revisionen und Projektgedächtnis vertiefen, mehrere Begleitinstrumente, Duette/Chor, differenzierter Gesangsausdruck, weitere Syntheseadapter nach Bedarf. Keine Vorwegnahme einer festgelegten Reihenfolge gegenüber anderen Roadmap-Projekten. Mix Intelligence und übrige Entwicklungszweige bleiben unabhängig.

## 8. Aktueller nächster Schritt

Native Gegenprobe der vorhandenen Skripte gemäß [Probe-Anleitung](../experiments/vocal-probe/README.md). Danach Bridge-Instanzbindung und automatischen Transfer prüfen. Noch keine fertige UI, keine KI-Liedvertonung in REAPER, keine bestätigte synchrone Gesangswiedergabe. Diese Dokumentation ist keine Softwareänderung oder Releasefreigabe.
