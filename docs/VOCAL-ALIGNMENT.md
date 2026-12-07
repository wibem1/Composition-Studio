# Vocal Alignment – verbindliche Zielsetzung

Stand 07.12.2026 · vom Projektinhaber bestätigte Ausrichtung · teilweise implementiert; KI-Performanceplan und SynthV-Brücke Kandidat, Hostprüfung offen.

## Zweck

Eine vorhandene, musikalisch brauchbare MIDI-Datei eines Songs in REAPER mit dem zugehörigen Liedtext tatsächlich singen lassen. Die vorhandene instrumentale Melodiestimme liefert die Gesangsnoten. Die KI verteilt den vom Nutzer bereitgestellten Text musikalisch korrekt auf diese Noten; Synthesizer V übernimmt den Gesang. Die bestehende Begleitung erklingt über geeignete VST-Instrumente, z. B. HALion Sonic. Keine Neukomposition oder automatische Neuarrangierung.

## Eigenständiges Modul

Vocal Alignment und [Vocal Composition](VOCAL-STUDIO.md) sind getrennte Arbeitsbereiche in der großen hellen Studioansicht. Eigene Entwicklungszweige, Modulversionen, Tests und Freigaben; kein Zwang, beide gleichzeitig fertigzustellen. Gemeinsame, möglichst kleine Schnittstellen für Liedtextanalyse, SynthV-Transfer, REAPER-Zugriff und bestehende KI-Modellverwaltung. Keine Abhängigkeit von der fertigen Kompositionsfunktion. Die Kompaktansicht bleibt unverändert.

## Bedienung

1. Brauchbare MIDI-Datei in REAPER laden; Begleitung mit vorhandenen Instrumenten wiedergeben.
2. Eine oder mehrere monophone Gesangslinien bzw. ihre MIDI-Kanäle/Items eindeutig auswählen; mehrstimmige Quellen bei Bedarf mit MIDI Voice Separation auftrennen und Vorschlag bestätigen.
3. Vollständigen Liedtext eingeben, gegebenenfalls Strophen/Refrains und Wiederholungen kennzeichnen. KI analysiert tatsächliche MIDI-Einsätze, Dauern, Pausen, Takt-/Tempokarte, Auftakte, melodische Phrasen, metrische Akzente und wiederkehrende Abschnitte sowie Silben, Wort- und Satzbetonung.
4. Zunächst Textabschnitte musikalischen Phrasen und Takten zuordnen, dann einzelne Silben konkreten Noten. Melismen und Verzierungen berücksichtigen; keine mechanische fortlaufende Verteilung.
5. Vorschlag auf Textvollständigkeit, metrische Plausibilität, Phrasenanschlüsse und Verschiebungen prüfen. Unklare Stellen mit Takt, Phrase, Text und Noten anzeigen; gezielt korrigieren können. Vorschlag vor Anwendung bestätigen.
6. Gesangsnoten samt zugeordneten Silben an die eindeutig identifizierte Synthesizer-V-Instanz übertragen. Ursprüngliche instrumentale Wiedergabe der Gesangsspur erst nach erfolgreicher Übernahme gezielt und reversibel stummschalten; Begleitspuren unverändert. REAPER bleibt Wiedergabehost.

## Zentrales Qualitätsziel: kein fortschreitender Textversatz

Ein fehlender oder zusätzlicher Silbeneinsatz darf nicht sämtliche nachfolgenden Textzeilen verschieben. Nicht global nach Notenanzahl verteilen. Phrasen und musikalisch begründete Takt-/Abschnittsanker mit festen Notenreferenzen nutzen; Auftakte und taktübergreifende Wörter zulassen. Je Phrase definierte Textspanne und Notenspanne speichern. Anker anhand musikalischer und sprachlicher Merkmale begründen; bei mehrdeutiger Zuordnung Nutzerkorrektur ermöglichen. Keine Behauptung exakter Originalzuordnung allein aus MIDI und Text.

Jede zu singende Silbe besitzt einen eindeutigen Einsatz; weitere Noten derselben Silbe ausdrücklich als Melisma kennzeichnen. Pausen und rein instrumentale Passagen bleiben ohne Gesang. Wiederholungen ausdrücklich auflösen. Alle Textspannen auf Lücken, Duplikate, Reihenfolge und unbeabsichtigte Wiederholungen prüfen. Zweiter musikalischer Prüfschritt kontrolliert insbesondere Anfang und Ende jeder Phrase, Betonung und Refrainanschlüsse. Unsichere Zuordnung darf nicht stillschweigend als sicher gelten. Lokale Korrekturen dürfen bestätigte Folgephrasen nicht verschieben; falls Anker geändert werden müssen, Umfang ausdrücklich anzeigen.

## Schutz der Vorlage und Daten

MIDI-Tonhöhen, Einsätze, Längen, Tempo-/Taktkarte, Begleitung, Controller und vorhandene Spuren erhalten. Keine automatische Quantisierung, Transposition oder Korrektur der Melodie. Falls MIDI-Mängel die Zuordnung erschweren, konkrete Stelle melden; Änderungen nur in einem gesondert ausdrücklich genehmigten Schritt. Quellzustand vor Übernahme vergleichen; Projektgedächtnis speichert Text, Zuordnung, Anker, Korrekturen und Zielidentität. Keine Veröffentlichung privater Werkdaten. SynthV-Transfer mit Rücklesen, Fehleranzeige, Schutz vor falscher Instanz und Duplikaten; REAPER-Undo allein ist kein Nachweis eines SynthV-Rollbacks.

## Bewusste Begrenzung

Keine Audio-Referenz, YouTube-Anbindung, Audioanalyse, Audio-Stimmextraktion, Transkription oder automatische Liedtextbeschaffung. Keine neue Gesangssynthese. Ausgangspunkt ist eine brauchbare MIDI-Melodie und der vom Nutzer bereitgestellte Text. Fehlende musikalische Information wird als Unsicherheit behandelt, nicht durch erfundene Noten ersetzt.

## Entwicklungs- und Abnahmepakete

- Isolierter Alignment-Kern: MIDI-Zeitachse und Notenreferenzen, Phrasensegmentierung, Text-/Silbenmodell und überprüfbare Zuordnung. Offline-Testmaterial mit selbst erstellten Texten und Melodien.
- Tests: Auftakte, Melismen, Pausen, taktübergreifende Phrasen, Strophen/Refrains, Wiederholungen, zusätzliche/fehlende Noten oder Silben, gezielt falsche Zuordnung in früher Phrase; bestätigte Folgeanker bleiben stabil oder ein Konflikt wird ausdrücklich gemeldet. Keine Änderung der MIDI-Originaldaten.
- Bedienung und lokale Korrektur in der hellen Studioansicht, gespeicherte Zuordnung erneut öffnen ohne KI-Aufruf; Nutzeraufwand auf musikalische Kontrolle beschränken.
- Gemeinsame SynthV-Anbindung nach realem Hosttest verwenden; unabhängig vom Entwicklungsstand von Vocal Composition. In REAPER mit einem brauchbaren Song und HALion Sonic oder anderen geeigneten VST-Instrumenten prüfen: verständlicher, rhythmisch passender Gesang ohne fortschreitenden Textversatz; Wiedergabestart, Positionssprung, Speichern/Öffnen; unveränderte Begleitung. Musikalische Hörabnahme zwingend.

## Status und nächster Schritt

Reine Konzeptentscheidung, keine Softwareversion vergeben und keine Implementierung begonnen. Vorgesehener eigener Zweig für die Implementierung: feat/vocal-alignment (eindeutig versionierte Kandidaten nach Entwicklungsbeginn). Gemeinsamer technischer Ausgangspunkt: SynthV-Probe 0.1.1 auf feat/vocal-composition-probe-0.1.0; echter REAPER-Hosttest und automatische Bridge-Anbindung offen. Nächster eigener Schritt: isolierten Alignment-Datenvertrag und synthetische Prüfbeispiele für stabile Phrasenanker entwickeln; parallel gemeinsame Hostprobe absichern. Keine neue Reihenfolge gegenüber anderen Studio-Projekten beschlossen.

## Erweiterung: MIDI Voice Separation

Vom Projektinhaber bestätigt: mehrstimmige MIDI-Spuren müssen vor der Textzuordnung auftrennbar sein. Eigenständiges wiederverwendbares Modul; zunächst Spur-/Kanaltrennung, dann musikalische Linienzuordnung bei gemeinsamer Spur/Kanal. Vorschläge mit Stimmkontinuität, Intervallen, Pausen und möglichen Kreuzungen; Auswahl der Gesangsstimme durch Nutzer. Originaldaten unverändert, vollständige Noten-ID-Partition einschließlich gesondert ausgewiesener überschüssiger exakter Unisono-Ereignisse. Keine automatische Löschung. Hörprüfung erforderlich; keine Garantie der Rekonstruktion ursprünglicher Stimmen aus MIDI allein.

## Erweiterung: Mehrstimmiger Gesang (Planungsentscheidung)

Vocal Alignment von Anfang an für eine Sammlung stabil identifizierter Gesangsstimmen auslegen, nicht für genau eine globale Melodie. Jede bestätigte monophone MIDI-Linie kann Gesang oder Instrument bleiben; Solo, Duett, Ensemble und SATB-Chor sind Zielbesetzungen. Gemeinsame Projektzeitachse, Tempo, Taktkarte, Form und Abschnittsreferenzen; je Stimme eigene Noten-IDs, Textreferenz (gemeinsamer Text als Standard, optional abweichender Text oder stimmbezogene Wiederholung), Silben, Phrasenanker, Melismen, Pausen, Unsicherheiten und Freigabe. Gemeinsame Textanalyse wiederverwenden, aber niemals Sopran-Zuordnung blind auf andere Stimmen kopieren. Gleichzeitige Textstellen bei homophonem Satz koordinieren; eigenständige Einsätze und Textwiederholungen bei Polyphonie zulassen. Korrektur einer Stimme darf bestätigte andere Stimmen nicht verändern. Stimmbezogene SynthV-Zielspur, Stimme/Sprache und ggf. Plugininstanz eindeutig binden; tatsächliche Mehrspur-/Instanzfähigkeit, Rücklesen und Synchronität erst im Host nachweisen. Nur erfolgreich übertragene Gesangslinien reversibel von instrumentaler Wiedergabe ausnehmen, übrige Begleitung und Original-MIDI erhalten; ungelöste Unisono-Ereignisse vor Transfer klären. Keine automatische Erfindung weiterer Gesangslinien.

Abnahme stufenweise: zuerst laufender Solo-Noel-Test, danach zweistimmiger Satz mit unterschiedlichen Notenzahlen und Einsätzen, schließlich vierstimmiger Noel-Satz (nach musikalischer Validierung aller Stimmen), gemeinsamer Text und gezielte lokale Korrektur ohne Verschiebung anderer Stimmen. Hörprüfung von Diktion, zeitlichem Zusammenwirken und Synchronität mit REAPER. Datenmodell und Schnittstellen jetzt mehrstimmigkeitsfähig planen; kein vorgezogener GUI-/Chor-Ausbau vor funktionsfähigem Solo-Workflow. Noch keine Implementierung der Mehrstimmigkeit oder Hostfreigabe.


## Synthesizer V Performance-Kopie

Der bestätigte Export darf die REAPER-Quellnoten oder Begleitung nicht verändern. Im aktuellen Entwicklungsstand schließt der MIDI-Export kurze Lücken ausschließlich zwischen Silben desselben Wortes oder Noten derselben Melismensilbe. Phrasenenden, getrennte Wörter, Noteinsätze und Tonhöhen bleiben erhalten.

Das ist eine begrenzte Vorstufe. Es reicht nicht für den vom Projektinhaber geforderten KI-gestützten Gesangsentwurf. Die nächste Ausbaustufe muss Synthesizer V Studio 2 über dessen offizielle Skriptschnittstelle ansprechen und – auf einer separaten Arbeitskopie – eine geprüfte Performanceplanung für Notenlängen, Phonemzeiten, Tonhöhenverlauf, Ausdrucksparameter und verfügbare Vocal Modes anwenden. Werte, deren Unterstützung für die gewählte Stimme nicht ermittelt werden kann, dürfen nicht ausgegeben werden. Vor Veröffentlichung ist ein echter Hosttest mit Amara und Liam erforderlich.



## Vocal Alignment 1.7-test8-Kandidat: beschädigte Silbenzuordnung (UNGETESTET)

Nach einer sichtbaren Zuordnungsdiagnose wegen ungültigem `kind`, übersprungener Silben-ID oder unvollständiger Phrase darf die Anwendung keine Zuordnung übernehmen. Der Kandidat schärft den Auftragsvertrag: alle Silben-IDs einer bestätigten Phrase müssen genau einmal als `syllable` und in Reihenfolge vorkommen; weitere Noten derselben gehaltenen Silbe werden mit `melisma` und derselben ID markiert.

Nur wenn eine dekodierte Antwort diese deterministischen Prüfungen nicht besteht, ist ein einziger Reparaturaufruf mit den konkreten Validatorfehlern zulässig. Keine Wiederholung bei Netzwerkfehlern oder ungültigem JSON; keine Änderungen an Ankern, Noten oder Liedtext. Der zusätzliche Aufruf kann zusätzliche Anbieter-Kosten verursachen. Im Fall eines zweiten Fehlers bleibt die Zuordnung abgelehnt. Kein Live-KI-Test geplant oder behauptet.


## Synthesizer V: KI-Performanceplan (1.7-test7-Kandidat)

Nach bestätigter Silbenzuordnung kann ein eigener KI-Auftrag die Phrase musikalisch für Synthesizer V gestalten. Er verarbeitet ausschließlich die zugeordneten Gesangsnoten und schlägt behutsame Notenlängen sowie unterstützte Automationskurven vor. Noteinsätze und geschriebene Tonhöhen bleiben fest. Daueränderungen sind auf ±18 % begrenzt und dürfen den nächsten Einsatz oder Phrasengrenzen nicht überschreiten. Parameter können Pitch Deviation, Vibrato Envelope, Loudness, Tension, Breathiness, Voicing, Gender und erkannte Vocal Modes umfassen.

Der Plan wird als kurze Clipboard-Nutzlast an ein separates Synthesizer-V-2-Lua-Skript übergeben. Das Skript kontrolliert Notenzahl und Tonhöhen der geöffneten Notegruppe, fragt vor Anwendung, fügt Änderungen mit SynthV-Undo hinzu und lässt nicht verfügbare Vocal Modes aus. Das schützt vor versehentlicher Anwendung auf eine andere Auswahl, garantiert jedoch keine Stimmeigenschaften, die SynthV für den gewählten Track nicht ausgibt.

Keine direkte Datei-/Plugin-Bridge und keine automatische SynthV-Stimmenabfrage von REAPER aus. Phonempositionen werden in diesem Kandidaten nicht gesetzt, weil die tatsächliche, von der installierten Stimme erzeugte Phonemfolge erst SynthV kennt. Der KI-Performanceplan und der Bridge-Code sind automatisiert/mock-geprüft. Ein nativer Lauf mit Synthesizer V Studio 2.3.1, Amara und Liam sowie die musikalische Hörprüfung stehen noch aus. Die Testfassung wird auf ausdrückliche Nutzeranweisung trotz offener Hostprüfung veröffentlicht; nach der Installation ist ein Test mit Projektkopie und kurzem Abschnitt erforderlich. Das SynthV-Skript liegt separat unter `integrations/synthv/Composition-Studio-Vocal-Performance.lua`; der REAPER-Updater installiert es nicht automatisch in Synthesizer V.
