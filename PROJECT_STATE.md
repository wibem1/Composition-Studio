## 07.12.2026 – Composition Studio 1.7-test8-Kandidat: Silbenzuordnungs-Korrektur (UNGETESTET)

Auslöser ist ein Nutzerfehlerbild mit „invalid assignment kind“ in Phrase 4 sowie falscher Silbenfolge/unvollständigem Text in Phrase 6. Der Validator weist die KI-Antwort zurück; es wird keine fehlerhafte Zuordnung übernommen. Ursache im Stand 1.7-test7: Der Prompt spezifiziert die Zähl-/Melisma-Regeln zu knapp und nach einer Validator-Ablehnung gab es keinen gezielten Korrekturversuch.

Geplante Korrektur: klare Regeln für genau einen Silbenstart pro Silben-ID, streng aufsteigende und vollständige Silbenfolge, danach Melisma-Noten mit derselben ID; nach einer strukturell gültigen, aber inhaltlich abgelehnten KI-Antwort genau ein bezahlter Korrekturaufruf mit Validatorfehlern. Er verändert weder bestätigte Phrasenanker noch Noten oder Liedtext. Kein Retry bei Netzwerkfehlern oder ungültigem JSON. Kann auch der eine Versuch die Zuordnung nicht validieren, bleibt sie abgelehnt und die Diagnose wird angezeigt. Zusatzaufruf kann zusätzliche API-Kosten verursachen.

Branch `fix/vocal-assignment-repair-test8`. Kandidat noch nicht gebaut oder getestet; keine Veröffentlichung.

Die Testfassung ergänzt nach bestätigter Silben- und Phrasenzuordnung einen zweiten KI-Auftrag für eine Synthesizer-V-Performance. Die bestehende Anbieter-, Modell- und Denkstufenauswahl gilt auch für diesen Auftrag. Der Validator hält Noteinsätze und geschriebene Tonhöhen fest, beschränkt Notendaueränderungen auf ±18 %, schützt Phrasegrenzen und prüft Wertebereiche der unterstützten SynthV-Parameter.

Das Synthesizer-V-Studio-2-Lua-Brückenskript liest den kopierten Plan, vergleicht Notenzahl, Tonhöhen und Einsätze mit der aktuell geöffneten Gesangsgruppe, fragt vor der Änderung nach und legt Änderungen im Undo-Verlauf ab. Unterstützte Parameterkurven einschließlich Vocal Modes werden nur angewendet, soweit die aktive Stimme sie meldet. Phonemzeiten und alle stimmspezifischen Parameter sind nicht vollständig abgedeckt.

**Automatisierte Prüfung:** GitHub Actions Kandidatenbuild 47844088613 und Vocal Alignment Regression 47844088673 bestanden auf Quellcommit `f9d4ffbf3c4a486e9f7e9c6f46051dc331300813`; einschließlich Lua-Tests, Syntaxprüfung und vollständiger Python-Regressionssuiten. Runtime, Updater und Offline-Installer wurden anschließend erfolgreich gebaut und in Commit `6db419e4a6a5250269d3ea92d7e6ad91e9964c51` gesichert.

**Offen:** Keine Live-KI-Qualitätsprüfung und kein nativer Synthesizer-V-2.3.1-Test mit Amara oder Liam. Die Testfreigabe erfolgt auf ausdrückliche Nutzeranweisung; musikalische Abnahme bleibt mit einer Projektkopie und einem kurzen Abschnitt nach der Installation erforderlich. Dies ist keine Bestätigung vollständiger SynthV-Parameterabdeckung.

## 07.12.2026 – Vocal Alignment 1.7-test6-Kandidat (NICHT VERÖFFENTLICHT)

Auf Entwicklungszweig `feat/synthv-performance-test6`, aufgebaut auf dem offenen 1.7-test5-Lyric-Export: bestätigte Gesangslinien schließen im MIDI-Export kurze Lücken zwischen Silben desselben Wortes oder Melismanoten derselben Silbe. Der Grenzwert beträgt 0,20 Viertel; ein Restabstand von 1/64 Viertel bleibt. Phrasenenden, getrennte Wörter, Noteinsätze und Tonhöhen bleiben unverändert. REAPER-Originalitems und Begleitung werden nicht bearbeitet. GitHub Actions 47839168633 (Commit e31476c): modularer Build, Vocal-Alignment-Lua-Regression, Lua-Syntaxprüfung sowie 22 Python-Suites und 3 Lua-Dateien bestanden; Runtime, Updater und Offline-Installer in GitHub Actions neu gebaut. Native Synthesizer-V-Prüfung steht aus.

Dies ist noch keine vollständige KI-Performanceplanung. Die offiziellen Synthesizer-V-Skriptschnittstellen unterstützen Änderungen an Noten, Phonemattributen, Pitch-Kurven und Automationen; die Anwendung pro Stimme und ein KI-generierter Werteplan fehlen. Kein Testupdate, kein Merge nach `main`, keine Veröffentlichung. Vor einer weiteren Freigabe müssen native Wiedergabe mit Amara und Liam und die Parameterprofile geprüft werden.

# Projektstand – Composition-Studio

## 07.12.2026 – Vocal Alignment MIDI-Liedtext für Synthesizer V

Der MIDI-Export kodiert nun ein mehrsilbiges Wort als vollständiges Wort auf der ersten Silbe und `+` für weitere Silben desselben Wortes. `-` kennzeichnet die Fortsetzung derselben Silbe bei Melismen. Das folgt der Liedtexteingabe von Synthesizer V. Die MIDI-Notenpositionen waren im Nutzerprojekt bereits synchron zur Begleitung. Geprüft werden muss noch, ob Synthesizer V die Lyric-Metaevents aus diesem Export wie erwartet interpretiert und ob die Aussprache musikalisch überzeugt.

## 07.12.2026 – Composition Studio 1.7-test4 (Testupdate)

REAPER-MIDI-Auswahl priorisiert ausdrücklich ausgewählte Items. Bei einer geänderten Stimmenzahl oder gescheiterten Auftrennung werden alte Stimmen ausgeblendet. Überlappungsfehler zeigen Takt, Zählzeit und MIDI-Ton. Nach Installation über **Studio-Menü → Update** bitte The First Noel erneut mit genau einem ausgewählten Treble-MIDI-Item prüfen.

## Vocal Alignment 0.1.14-dev – Stimmtrennung

Explizit markierte MIDI-Items haben Vorrang vor allen Items markierter Spuren. Die Ansicht zeigt die eingelesene Quelle und meldet Überlappungen mit Takt und Zählzeit direkt bei der Stimmtrennung. Bei einer geänderten Stimmenzahl oder gescheiterten Auftrennung kann das vorherige Ergebnis der Gruppe nicht analysiert oder exportiert werden. Ursache der Überlappung im REAPER-Projekt noch offen.

## 07.12.2026 – Composition Studio 1.7-test3 (Testupdate)

Vocal Alignment zeigt und kopiert konkrete Fehlerdiagnosen. Das Liedtextfeld hat einen Ziehgriff zur Höhenänderung. Installation über **Studio-Menü → Update** nach Merge. Native Prüfung beider Funktionen in REAPER steht aus.

## Vocal Alignment 0.1.13-dev – Verstellbares Liedtextfeld

Der Ziehgriff unter dem Liedtextfeld ändert seine Höhe innerhalb der laufenden Studio-Sitzung. Der Liedtext und die vorhandene Zuordnung bleiben beim Ziehen erhalten. Entwicklung zusammen mit der Fehlerdiagnose auf `fix/vocal-alignment-diagnostics`.

## Vocal Alignment 0.1.12-dev – Fehlerdiagnose

Meldet bei ungültigen Phrasen den konkreten Prüfgrund, soweit vorhanden mit Takt und Liedtextzeile. Diagnose je Stimme kopierbar, ohne Liedtext, Rohantwort oder API-Schlüssel. Kein erneuter KI-Aufruf. Entwicklungszweig `fix/vocal-alignment-diagnostics`.

## 07.12.2026 – Composition Studio 1.7-test2 (Testupdate)

Piano-Roll zur Kontrolle und Korrektur der Silbeneinsätze pro Phrase. Installation nach Merge über **Studio-Menü → Update**, dann Studio neu starten. Automatisierte Release-Prüfungen laufen in GitHub Actions. Native Prüfung der Vorschau und musikalische Abnahme mit The First Noel bleiben offen.

## 07.12.2026 – Vocal Alignment 0.1.11-dev (VISUELLE KONTROLLE)

Rückmeldung zur Testversion: Interne Notennummern eignen sich nicht zur musikalischen Kontrolle. Die Ergebniskontrolle zeigt pro Phrase eine Piano-Roll-Vorschau mit Taktmarken, Tonhöhe und klingender Dauer. Silben stehen unter ihren Einsätzen, Melismen sind als Fortsetzung markiert. Ein Klick auf einen Notenbalken ändert den vorgeschlagenen Silbeneinsatz; erst „Korrektur übernehmen“ validiert und speichert die Änderung wie bisher ausschließlich in der gewählten Phrase. Diese Änderung befindet sich auf `fix/vocal-alignment-preview`. Native Bedienprobe und Veröffentlichung stehen aus.

## 07.12.2026 – Composition Studio 1.7-test1 (TESTUPDATE)

Vocal Alignment in der hellen Studioansicht: MIDI-Auswahl und Stimmtrennung, Liedtext pro Stimme, KI-Analyse, bestätigte Phrasen, lokale Korrektur und gemeinsamer MIDI-Export mit Liedtext. Kein Synthesizer V. Der modulare Build erzeugt Studio-Runtime, Rescue-Updater und Offline-Installer. Installationsweg nach Merge: **Studio-Menü → Update**, dann Studio neu starten.

[Release-Build und Offline-Prüfungen](https://github.com/wibem1/Composition-Studio/actions/runs/47777997673) bestanden, einschließlich 33 Vocal-Alignment-Prüfgruppen und bestehender automatisierter Update-/Rücksicherungstests. Native REAPER-Gegenprobe, Live-KI-Blindtests mit Twinkle und The First Noel (beide Strophen/Refrains) sowie Update/Rücksicherung im echten Host bleiben offen. LilyPond-Kompilierung mangels Compiler ausgelassen. Testupdate auf ausdrücklichen Veröffentlichungsauftrag nach Mitteilung der offenen Prüfungen. Die musikalische Abnahme erfolgt in REAPER mit The First Noel.

## 07.12.2026 – Vocal Alignment 0.1.10-dev (STUDIO-ARBEITSBEREICH IN CI GEBAUT)

Die helle Studioansicht enthält einen eigenen Arbeitsbereich. Ausgewählte REAPER-MIDI-Spuren oder MIDI-Items werden eingelesen, nach Spur und MIDI-Kanal gruppiert und in bis zu vier Stimmen je Gruppe aufgetrennt. Zuordnungen bleiben beim Wechsel zwischen Gruppen im Arbeitsbereich erhalten. Pro Stimme gibt es eigenen Liedtext, Phrasenbestätigung und Silbenzuordnung. Eine Phrase lässt sich anhand der Notennummern ihrer Silbeneinsätze korrigieren. Exportiert werden alle zugeordneten Gesangslinien mit MIDI-Text-Events auf gemeinsamer Zeitachse. Der bestehende Speicherdialog schreibt die MIDI-Datei. Der Workflow schreibt keine Daten in REAPER-Quellspuren.

[GitHub Actions 47774581549](https://github.com/wibem1/Composition-Studio/actions/runs/47774581549): 33 Lua-Prüfgruppen einschließlich REAPER-Lesemock, lokaler Phrasenkorrektur und tickgenauem MIDI-Export ohne Rundung. Modularer Build und Syntaxprüfung erfolgreich. Die Smoke-Prüfungen ersetzen keinen nativen REAPER-Test. Export unterstützt diskrete Tempo-/Taktwechsel und verweigert kontinuierliche Tempostrecken oder nicht exakt darstellbare Positionen. Geloopte MIDI-Items werden vom Quelladapter nicht expandiert. Gesang wird per MIDI-Liedtext exportiert; ein Gesangssynthesizer ist nicht angebunden. Erneutes Einlesen startet einen neuen Arbeitsstand; Alignment-Zustand bleibt noch nicht über einen REAPER-Neustart erhalten.

**Offen:** native REAPER-Prüfung mit echten MIDI-Items, Prüfung mit Live-Provider und unabhängiger Sollzuordnung für Twinkle und The First Noel (beide Strophen/Refrains), Update und Rücksicherung im Host. Die vollständige Offline-Regression in [GitHub Actions 47774750643](https://github.com/wibem1/Composition-Studio/actions/runs/47774750643) bestand am Commit `bccce5c01faf91da4af6be678bf53efe2c0c6cd0` mit 22 Python-Suiten, 3 Lua-Testsuites und 33 Vocal-Alignment-Prüfgruppen. Der erste Gesamtlauf scheiterte am historischen Bytevergleich. Dieser entfernt jetzt gezielt die separat geprüften Vocal-Alignment-Module für die historische Vergleichsrechnung. Die eigentliche LilyPond-Kompilierung wurde mangels Compiler ausgelassen. Kein Release, kein Merge nach `main`.

## 07.12.2026 – Vocal Alignment 0.1.7-dev (STUDIO-JOBPFAD IN CI GEPRÜFT)

Die modularen Studio-Quellen enthalten nun die vorhandene Text-, Phrasen- und Zuordnungsvalidierung. Der Adapter nutzt `launch` und `poll_job` für Silbenanalyse, Vorschlag fester Phrasenanker und bestätigungspflichtige Notenzuordnung. Er übernimmt die im Studio gewählte Provider-/Modell-/Denk-Konfiguration und die bestehende Kosten- und Verbrauchserfassung. Der musikalische Projektkontext anderer Studio-Arbeitsbereiche wird bei diesen Aufträgen nicht angehängt. Modellantworten werden als Daten gelesen und strukturell validiert.

[GitHub Actions 47716633821](https://github.com/wibem1/Composition-Studio/actions/runs/47716633821) am Commit `a59e1deca37bd83f8e998c162b65775849f48add`: isolierte Lua-Regression mit 30 Prüfgruppen einschließlich Jobadapter-Mock, modularer Build der drei Standalone-Dateien im CI-Runner und Syntaxprüfung der erzeugten Studio-Runtime bestanden. Die Toolchain hat keine Installationsdateien im Updatekanal veröffentlicht. Gesamtregression, echter Provider, REAPER und Update/Rücksicherung wurden in diesem Schritt nicht geprüft.

**Nächster Schritt:** Den lesenden REAPER-MIDI-Quelladapter und die Stimmwahl mit dem Jobadapter im hellen Studio-Arbeitsbereich verbinden. Danach folgen interaktive Korrektur und Anschluss des vorhandenen MIDI-Exports. `1.7-test1` bleibt unveröffentlicht.

## 07.12.2026 – Vocal Alignment 0.1.6-dev (ISOLIERT IN CI GEPRÜFT)

Der Entwicklungsbranch war bei Auftragsbeginn gegenüber `main` 48 Commits voraus und enthielt die Vorarbeiten für Vocal Alignment sowie getrennte Probe-Dateien aus Vocal Composition. Das vorhandene Alignment-Protokoll und die Stimmtrennung wurden weiterverwendet. `midi_export.lua` erzeugt Standard-MIDI Format 1 für validierte Gesangslinien mit gemeinsamer ganzzahliger PPQ-Zeitachse, vorgegebener Tempo-/Taktkarte, Lyric-Metaevents und `+` für Melismanoten. Der Baustein erzeugt Bytes im Speicher. In 0.1.6-dev stellt der Runner separat aufrufbare Schritte für die asynchrone Jobwarteschlange bereit; der Transportadapter in Studio steht noch aus. Er schreibt keine REAPER-Items und exportiert nur die ausgewählten Gesangslinien; die Quellbegleitung bleibt im Projekt. Die Host-Abbildung auf exakte MIDI-Ticks und ein Exportdialog fehlen.

[GitHub Actions 47715161560](https://github.com/wibem1/Composition-Studio/actions/runs/47715161560) am Commit `0e7082df63b9792b0704072e54a30f58e7d34e2f`: 29 Lua-5.4-Prüfgruppen bestanden, einschließlich unabhängiger Request-Zustände für zwei Stimmen. Darunter Bestätigungsgrenze im mehrstufigen Provider-Mock, Auftrennung eines mehrstimmigen Ausschnitts mit überschüssigem Unisono, Auftakt, Melisma, zweite Stimme mit anderer Silbenzahl, MIDI-Text-/Notenereignisse und unveränderte zweite Exportspur nach lokaler Korrektur. Keine native REAPER- oder Live-Provider-Prüfung. Das frühere Twinkle-Ergebnis kannte die Sollfassung. Für The First Noel wurden in diesem Schritt weder die Originaldatei erneut geprüft noch beide Strophen mit Refrains blind zugeordnet.

**Offen:** Anschluss an die asynchrone Studio-KI mit Anbieter-/Modellwahl, Denkstufe und Kostendiagnose, REAPER-Quelladapter, heller Arbeitsbereich, interaktive Kontrolle/Korrektur und Dateiausgabe. Live-Providerzugang und native REAPER-Prüfumgebung stehen in dieser Sitzung nicht zur Verfügung. Kein modular gebautes Paket, keine Update-/Rücksicherungsprüfung für 1.7-test1, kein Merge und keine Veröffentlichung. `main` und sein Updatekanal wurden nicht verändert.

**Nächster Schritt:** Den stufenweisen Alignment-Auftrag an `launch`/`poll_job` anschließen und mit dem vorhandenen UI-/Transport-Mock prüfen. Für einen späteren Release-PR die Vocal-Composition-Probe-Dateien aus dem Alignment-Diff heraushalten.

## 07.12.2026 – Vocal Alignment: Mehrstimmigkeit eingeplant (KONZEPT)

Nutzer wünscht mehrstimmigen Gesang bei auftrennbaren MIDI-Stimmen. [Zielsetzung erweitert](docs/VOCAL-ALIGNMENT.md): gemeinsame Zeitachse, stabile Stimm-IDs, unabhängige Text-/Silben-/Phrasenanker, wählbare Gesangs-/Instrumentalrollen, stimmbezogene SynthV-Ziele und Korrekturschutz. Solo zuerst, dann Duett und SATB-Noel; Datenmodell von Anfang an auf mehrere Stimmen auslegen. Keine Softwareänderung, kein Release; aktueller Solo-Test und vollständiger Melodievergleich bleiben nächster Schritt. Mehrstimmige SynthV-Anbindung und musikalische Abnahme offen.

## 06.12.2026 – MIDI Voice Separation 0.1.1-dev (LUA-ORIGINALDATENTEST)

Aus GitHub gelesene Funktionen von voice_separation.lua (Blob e6366fc3663fad5e60eca586460c9f4c7279df88, ohne Kommentare/abschließendes return für Testharness übernommen) in liblua5.4 per ctypes im Speicher ausgeführt. MIDI aus Chat mit mido, FIFO-Paarung gleicher Pitch/Kanal-Ereignisse; Zeit in Vierteln. Beide Spuren mit k=2, split_with_unisons: Treble 72/59 plus ein separat erfasstes Unisono (Index 36, Referenz 35), Bass 69/69. Assertions auf vollständige eindeutige Indexpartition und Nichtüberlappung aller vier Linien bestanden; Lua Rückgabecode 0. Erste 25 Sopran-Tonhöhen entsprechen der Mutopia-basierten Liste auf https://notenames.app/pieces/the-first-noel-letter-notes (erste acht Zeilen), vollständiger rhythmischer Referenzvergleich noch offen. Keine Hörprüfung, keine Veröffentlichung der Nutzerdatei, kein lokaler Work-Checkout. Nächster Schritt: vollständige Melodie-Referenz und anschließend Silben-/Melismen-Zuordnung für erste und zweite Strophe prüfen. Keine Softwareänderung, keine neue Versionsnummer.

## 06.12.2026 – MIDI Voice Separation 0.1.1-dev (PYTHON-NACHBILDUNG GEPRÜFT, LUA OFFEN)

Eigenständiger Baustein `experiments/vocal-alignment/voice_separation.lua`, Beam-Suche für bis zu vier monophone Linien pro Quellspur/Kanal. Nutzer bestätigt notwendige Stimmtrennung. Originaldatei The_First_Noel.mid aus Chat per mido gelesen (256 PPQ, Treble 132 Noten Kanal 0, Bass 138 Kanal 3, 3/4, 100 BPM). Python-Nachbildung des Algorithmus: Treble mit zwei Stimmen scheitert an drei gleichzeitig aktiven Noten bei Tick 4864 (D4 doppelt, H4); Bass gelingt. Nach gesonderter Erfassung eines überschüssigen exakten Unisono-Ereignisses: Treble-Kandidaten 72/59 Noten (62–74/57–69), Bass 69/69 (54–66/45–62), 1 separates Ereignis, Summe 270. Keine Quelldaten verändert oder hochgeladen. Lua-Wrapper `split_with_unisons` implementiert, aber nicht ausgeführt; Python-Nachbildung ist kein Lua-Test und musikalische Stimmenidentität noch nicht belegt. Nächster Schritt: tatsächlichen Lua-Code mit synthetischen und Originaldaten testen, anschließend Sopran gegen unabhängige Notenreferenz prüfen. Keine Freigabe, main unverändert.

## 06.12.2026 – Vocal Alignment: Twinkle-Referenztest

[Fixture](experiments/vocal-alignment/fixtures/twinkle-input.json) mit 42 Melodienoten, 12 Takten in C-Dur, 4/4 bei 100 BPM, sechs Textzeilen; [MIDI-Generator](experiments/vocal-alignment/fixtures/generate_twinkle.py) erzeugt Melodie und eigene Klavierbegleitung ohne Lyric-Metaevents. Binärdaten in Speicher erzeugt und Melodie zurückgelesen; Binärcommit nicht möglich, da Commit-API keinen Basistree lieferte. Generator/JSON gesichert, keine lokale Work-Datei. Chat-Modell-Zuordnung (nicht blind, Sollfassung bekannt) gegen separate Referenz per JS verglichen: 42/42 Silben und 6/6 Phrasenanker korrekt, [Ergebnis](experiments/vocal-alignment/fixtures/twinkle-chat-result.json). Keine Ausführung des Lua-Moduls oder externen Providers, keine Hörprüfung. Nächster Schritt: tatsächliche KI-Provideranbindung mit ausschließlich MIDI-Daten und ungeteiltem Text testen, Sollfassung erst nach Antwort vergleichen. Kein Release und keine Versionsänderung der Software.

## 06.12.2026 – Vocal Alignment 0.1.3-dev (UNGETESTET)

Liedtextaufbereitung in `experiments/vocal-alignment/lyrics.lua` mit Wort-/Zeilenreferenzen, KI-Silbenantwortprüfung auf unveränderten Wortlaut, Reihenfolge, Vollständigkeit und Betonungswerte; sechs neue Assertions (25 insgesamt), nicht ausgeführt. Provideranschluss und tatsächliche musikalische Zuordnung offen. Interpunktion und Abschnittslabels für Gesangstransfer noch zu behandeln. Nächster Schritt: echte Regression des aktuellen Quellstands, anschließend Anschluss an vorhandene KI-Schnittstelle. Main und Vocal Composition unverändert; keine Freigabe.

## 06.12.2026 – Vocal Alignment 0.1.2-dev (UNGETESTET)

Zweistufiger, providerneutraler KI-Datenvertrag in `experiments/vocal-alignment/protocol.lua`: zunächst Phrasenanker plus explizite instrumentale Noten, danach nach Bestätigung Silben-/Melisma-Zuordnung gegen feste Anker. Strukturprüfung und Unsicherheitsmarkierungen; noch keine echte KI-Anfrage oder Textsilbentrennung. Sieben neue Assertions, insgesamt 19; neuer Stand nicht ausgeführt. Nächster Schritt: Regression des tatsächlichen Quellstands ausführen, anschließend Textaufbereitung und vorhandenen Provider anbinden. Main, Vocal Composition und veröffentlichte Software unverändert.

## 06.12.2026 – Vocal Alignment 0.1.1-dev (ISOLIERTE TESTS)

`experiments/vocal-alignment/phrases.lua` liefert musikalische Grenzhinweise aus Pausen, langen Noten und Taktwechseln samt stabilen Notenreferenzen; Taktwechsel allein erzwingen keine Phrase. KI-Instruktion vorbereitet, kein Provideraufruf. 12 Assertions der aus GitHub-Quellen übernommenen Funktionen und Tests in Lua 5.4 im Speicher erfolgreich; kein Checkout, Dateiladepfade und kompletter Repository-Testlauf nicht geprüft. Keine echte KI-Silbenzuordnung, MIDI-Hostanbindung, UI oder SynthV-Integration. Nächster Schritt: strukturierter KI-Auftrag für Text-/Notenanker und Referenzzuordnungen. Main und Vocal Composition unverändert; keine Freigabe.

## 06.12.2026 – Vocal Alignment 0.1.0-dev (UNGETESTET)

Nutzer bestätigt Vorrang von Vocal Alignment vor Vocal Composition. Eigener Zweig `feat/vocal-alignment` vom dokumentierten Probe-Stand; bestehende Runtime unverändert. [Isolierter Lua-Kern und Testvertrag](experiments/vocal-alignment/README.md): feste Phrasen-/Silbenanker, Validierung von Reihenfolge, Vollständigkeit, Melismen, Grenzen und lokaler Korrektur. Acht synthetische Assertions vorhanden, nicht ausgeführt (texlua akzeptiert stdin nicht; keine lokalen Work-Dateien). Noch keine musikalische Zuordnung durch KI, MIDI-Import, UI oder SynthV-Integration. Nächster Schritt: Tests des tatsächlichen Quellstands ausführen, anschließend musikalische Ankerermittlung. Keine Veröffentlichung.

## 06.12.2026 – Vocal Alignment (EIGENSTÄNDIGES MODUL, KONZEPT)

Nutzer beschließt unabhängige Entwicklung von Vocal Composition und Vocal Alignment. [Zielsetzung](docs/VOCAL-ALIGNMENT.md), mit Vocal-Studio-Konzept und Roadmap verknüpft. Bestehende MIDI-Melodie und Begleitung unverändert; Textzuordnung mit festen Phrasenankern, lokaler Korrektur und Kontrolle gegen fortschreitenden Textversatz. Keine Audio-/YouTube-Analyse. Vorgesehener eigener Implementierungszweig `feat/vocal-alignment`; Dokumentation zunächst auf `feat/vocal-composition-probe-0.1.0`. Nächster eigener Schritt: Alignment-Datenvertrag und synthetische Testfälle; gemeinsamer nativer SynthV-Hosttest bleibt offen. Keine Softwareänderung, kein Release.

## 06.12.2026 – Vocal Studio (KONZEPT VERBINDLICH DOKUMENTIERT)

[Fach- und Entwicklungskonzept](docs/VOCAL-STUDIO.md) mit musikalischen Zielen, Bedienung der hellen Studioansicht, gemeinsamem Lied-/Begleitworkflow, Prosodie, SynthV-Adapter, Projektgedächtnis, Revisionsschutz und Abnahmekriterien. Mit Roadmap verknüpft. Entwicklungszweig `feat/vocal-composition-probe-0.1.0`; Probe 0.1.1 bleibt unverändert. Nächster Schritt: nativer Hosttest gemäß Probe-Anleitung, danach Instanzbindung der Bridge. Keine Softwareänderung, kein Release; bestehende Prioritäten unverändert.

## 06.12.2026 – Vocal Composition Probe 0.1.1 (MOCK-GEPRÜFT)

REAPER-Schreibkontrolle, 64-Noten-Rücklesen, gezielte Undo-Rücknahme; SynthV-Probe unveränderte musikalische Fixture mit neuer Version. Sieben texlua-Mockfälle lokal bestanden, Test und Anleitung unter experiments/vocal-probe. SynthV Agent Bridge 0.3.2 laut Upstream Apache-2.0, lokale stdio/JSON-Architektur; REAPER-Plugininstanz nicht nachgewiesen. Keine Integration oder Installation der Bridge, keine KI-Aufrufe. Main unverändert. Nächster Schritt: native Probe mit beiden Skripten in leerem REAPER-Projekt, dann bei Erfolg Bridge-Verbindung zur Plugininstanz prüfen. Keine Freigabe.

## 06.12.2026 – Vocal Composition Probe 0.1.0 (UNGETESTET)

Nutzer bestätigt Liedvertonung als Arbeitsbereich der hellen Studioansicht. Separater Branch `feat/vocal-composition-probe-0.1.0`, [Testskripte und Abnahme](experiments/vocal-probe/README.md). Festes acht­taktiges MIDI-Klavier und 24 Gesangsnoten mit englischen Silben; SynthV-Skript liest eingefügte Daten zurück und verweigert nichtleere Zielspuren. Noch keine native oder automatisierte Ausführung; keine Bridge und keine KI-Integration. Main/Updatekanal 1.6-test8 und Mix-Intelligence-Arbeit bleiben unverändert. Nächster Schritt: beide Skripte in separatem REAPER-Testprojekt mit SynthV-Plugin ausführen, gemeinsame Wiedergabe und Positionssprung prüfen. Keine Freigabe.

## 05.12.2026 – Mix Intelligence (NEUER ENTWICKLUNGSAUFTRAG, PLANUNG)

Projektinhaber bestätigt automatische Klangoptimierung statt bloßer Empfehlungen. Als eigenständiges, später integrierbares Modul der bestehenden Roadmap 1.10.0 vorziehen; laufende 1.6-test8-Gegenprobe bleibt offen, main-Runtime unverändert. Erstes isoliertes Funktionspaket: Post-FX-Stereoanalyse während Wiedergabe, zeitgleich erfasste Bandenergie und Pegel, geschützte Leadspur, begrenzte automatische EQ-/Pegelkorrektur, erneute Messung, lautheitsangepasster A/B-Vergleich, Rücknahme. Keine Presetwechsel oder proprietären Synthparameter im ersten Paket, keine bezahlten Aufrufe. Native ReaEQ/JSFX bevorzugen; vorhandene Saike MultiSpectralAnalyzer und native REAPER-Analyser als Referenzen prüfen, keine ungeklärte Codeübernahme. Keine Verbesserung aus bloßer Spektraltrennung ableiten; musikalische Abnahme anhand Synthwave-Projekt. Siehe [Mix Intelligence](docs/MIX-INTELLIGENCE.md). Nächster Schritt: isolierten Mess-/Korrektur-Prototyp mit synthetischen Testsignalen und realem REAPER-Host prüfen. Keine Softwareversion veröffentlicht.

## 05.12.2026 – 1.6-test8 (TESTUPDATE VERÖFFENTLICHT)

Diagnose Neon Pulse aus 1.6-test7: gültige eigenständige engine_json-Antwort wurde durch projektweiten SOURCE_CHANGED-Guard blockiert. Neue JSON-Kompositionen ohne Quellenbindung verwenden beim Anwenden nur die Ready-/Einmaligkeitsprüfung; auch gespeicherte Altvorschläge werden berücksichtigt. Quellengebundene Bearbeitungen behalten den bisherigen Guard. Bei vorhandenen Items oder Tempo-Markern muss die globale Tempo-/Taktkarte ausdrücklich zum Ersetzen freigegeben werden; Nein behält die vorhandene Karte, Abbrechen den Vorschlag. Keine bezahlten KI-Aufrufe. Regressionen ergänzt. CI ec5e331: Artefaktgleichheit und Proposal-Guard-Test bestanden, zwei historische Tests scheiterten (Launcher-Bytevergleich und abgelaufener Argon-Testtarif). Historische Vergleichsnormalisierung gezielt ergänzt, Abrechnungsfixture mit festem Testtarif versehen; produktive Preise unverändert. Alle vier CI-Prüfläufe am finalen Kandidaten 6232ef53a32b6dbff6f4052cfa0e11d0f2f9398b erfolgreich (47519626933, 47519626942, 47519626928, 47519626931). Auf Nutzerauftrag PR #31 gemergt (026b7886308e82e68eb7ef65e70526dbea0f5ee2); Runtime und Offline-Installer auf main per Blob-SHA identisch zum geprüften Kandidaten. Updatekanal main enthält 1.6-test8. Native REAPER-Prüfung offen. Nächster Schritt: einmalige native Gegenprobe mit gespeichertem Neon-Pulse-Vorschlag ohne erneute KI-Anfrage.

## 30.11.2026 – Eingabecursor 1.6-test7 (TESTUPDATE)

Nutzer bestätigt unter macOS test6: direkte Tastatureingabe funktioniert; kein Flackern mehr beim Verschieben. Eingabecursor jedoch weiß und kaum sichtbar. Studio-Palette erhält dunklen InputTextCursor (optionale ReaImGui-API), kontrastreiche Textauswahl und Rahmen des Auftragsfeldes. Fokus, Fenstergeometrie und Kompaktansicht bleiben unverändert. Vier Regressionen am Kandidaten 1cc4c3953983896370e5b59d27a5006f18033cb4 erfolgreich (46434510552, 46434510808, 46434510496, 46434510541). Lua-Syntax unter Ubuntu erfolgreich; macOS-Job abgebrochen (46434461738). Auf ausdrücklichen Nutzerauftrag als Testupdate veröffentlicht: PR #30, Merge 45d414d20efc1a7a6bc4e324fd797b4bee8c1843. Runtime und Download auf main identisch zum Kandidaten. Native visuelle Abnahme und macOS-Syntaxjob offen. Nächster Schritt: Cursor in REAPER prüfen.

## 30.11.2026 – Studio-Fokus und Fensterbewegung 1.6-test6 (TESTUPDATE)

Nutzer bestätigt test5: Eingabefeld sichtbar, Tastatur nur in Kompaktansicht funktionsfähig; Studiofenster flackert beim Verschieben. Positionskorrektur nur bei Wiederherstellung gespeicherter Geometrie, nicht bei laufender Bewegung. Studio-Auftragsfeld fordert bei Klick/aktivem Editor die Tastaturweiterleitung von ReaImGui an, bei fehlender Aktivierung gezielt Fokus setzen; APIs optional. Zusätzlicher Nutzerbefund: Eingabe im kleinen Fenster erscheint im großen. Beide Modi verwenden deshalb nun dieselbe native Fenster-ID (bisherige Kompakt-ID); Dock-ID der Kompaktansicht wird beim Umschalten gesichert/wiederhergestellt. Fokus beim Umschalten nur einmal anfordern. Native Prüfung des Dockings und der Tastatur bleibt offen. Regressionen für Geometrie ohne wiederholtes Setzen und bedingte Capture-/Fokusaufrufe ergänzt. CI am Kandidaten 6d3d71ff7373ba7469018c762ed869572e973777: vier Prüfläufe erfolgreich (46433702918, 46433703016, 46433702948, 46433703060); Syntaxprüfung des Runtime-Commits bf3be012b5a77d3c55b06418a3988b9b9cf7b79c erfolgreich. PR #29 nach main gemergt (df4c1843b6d227d3fcd4189215e84d9d43014835). Updatekanal liefert test6; Runtime auf main und Download identisch zum Kandidaten. Native macOS-Ursache nicht bewiesen; REAPER-Abnahme offen. Nächster Schritt: native Eingabe-/Drag-Prüfung und Rückkehr zur Kompaktansicht.

## 30.11.2026 – Updater 1.6-test5 (TESTUPDATE)

Nutzer meldet unter macOS trotz veröffentlichtem 1.6-test4 die Meldung „Bereits aktuell: 1.6-test3“. Tatsächlicher GitHub-Raw-Download liefert bei externer Prüfung test4. Der alte Updater überspringt bei einer syntaktisch gültigen, aber nicht neueren Versionsantwort den API-Fallback. Korrektur: auch bei gleicher oder älterer Version einmal den alternativen API-Pfad prüfen; keine Downgrades. Rescue-Updater und Offline-Installer synchronisiert; Tests für gleiche/ältere Antwort und Windows-Transport ergänzt. CI am Kandidaten 30dccdff1d78139db41512c54441b4d4c9d445e9: vier Prüfläufe erfolgreich (46431811816, 46431811818, 46431811812, 46431811906). PR #28 nach main gemergt (00658af76af2632592c7665632492e6106571df5). Native REAPER-Prüfung offen. Updatekanal liefert test5. Bereits betroffene alte Installationen benötigen gegebenenfalls einmalig den Offline-Installer.

## 30.11.2026 – Studio-Eingabefeld 1.6-test4 (TESTUPDATE)

Nutzer meldet fehlendes Eingabefeld in der Studioansicht. Code korrigiert die Wiederherstellung außerhalb des REAPER-Arbeitsbereichs liegender Fenster und reserviert den Eingabebereich vor der Chat-Höhe. Regressionstest für außerhalb liegende und übergroße Fenster ergänzt. Header, Laufzeit und Offline-Installer auf 1.6-test4 vorbereitet. CI am Kandidaten e76088609a3526314127cd49221116cd62a34e8b: vier erfolgreiche Prüfläufe (46430328796, 46430328948, 46430328738, 46430328894). PR #27 nach main gemergt (542b5c9f48efbcefc5fa1e5ee9dfa9c24473e447); Runtime-Blob auf main mit Kandidat identisch. Updatekanal liefert 1.6-test4. Native Ursache noch nicht nachgewiesen; reale REAPER-Prüfung offen. Nächster Schritt: Update installieren und Eingabefeld in beiden Ansichten prüfen.

## 27.11.2026 – Lokale KI-Integration 1.6-test3 (ENTWICKLUNGSFASSUNG)

[PR #26](https://github.com/wibem1/Composition-Studio/pull/26) wurde als Commit `71431658f1b4569e8c00381782dc8ca2226403cd` nach `main` übernommen; der Entwicklungsbranch [feat/local-ai-manager-ddsp-1.6.0](https://github.com/wibem1/Composition-Studio/tree/feat/local-ai-manager-ddsp-1.6.0) enthält den geprüften Code-Commit `640f6102646f3da4a9f5609e59405ca18e5e9e1b`. Composition Studio startet Python und den manuell ausgewählten MIDI-DDSP-Worker direkt; AI Music Studio und sein Server werden nicht benötigt. MIDI-Originale bleiben unverändert. Ein bestätigtes WAV wird auf eine neue REAPER-Spur importiert. Fehlgeschlagene/abgebrochene Renderdateien werden entfernt. Die KI-Komponentenansicht exportiert auf ausdrücklichen Klick eine JSON-Diagnose über den REAPER-Dateidialog.

**Version:** 1.6-test3; als ausdrücklich gekennzeichnetes Testupdate über die eingebaute Updatefunktion auf `main` verfügbar. Keine endgültige 1.6.0-Freigabe.

**Updateweg:** Der bestehende Updater lädt `Composition Studio.lua` von `main`; dieser Download enthält jetzt 1.6-test3. Installation in Composition Studio über **… → Update**.

**Prüfungen am Code-Commit `640f6102646f3da4a9f5609e59405ca18e5e9e1b`:** [Local AI component regression #23](https://github.com/wibem1/Composition-Studio/actions/runs/45982948803) einschließlich Lua-Mocktest des Diagnoseexports, [Modular Studio regression #48](https://github.com/wibem1/Composition-Studio/actions/runs/45982948881), [Notation selection #114](https://github.com/wibem1/Composition-Studio/actions/runs/45982948950) und [Score workspace bridge #84](https://github.com/wibem1/Composition-Studio/actions/runs/45982948943) bestanden. Das belegt Offline-/CI-Verhalten, keinen echten PC-Render.

**Noch offen:** Windows-/REAPER-Diagnose mit den installierten Pfaden, MIDI-DDSP-Inferenz, hörbare Audio-/Timingkontrolle, WAV-Import und Nutzerabnahme. Außerdem vollständige Verwaltung eigener isolierter Komponenten (Katalog mit Lizenz-/Versionspins, Installieren, Aktualisieren, Entfernen, Speicherbedarf und Rückfall). 1.6.0 ist daher nicht freigabefähig.

**Nächster Schritt:** 1.6-test3 in REAPER mit der installierten Windows-DDSP-Umgebung prüfen. Erst mit dessen Diagnose können kompatible Installations-/Updatepfade für eigene Komponenten abschließend festgelegt werden.

## 27.11.2026 – Prioritätskorrektur: lokale KI-Integration zuerst (PLANUNG)

Projektinhaber entscheidet, den vorherigen Integrationsauftrag zuerst abzuschließen. [Roadmap und konkreter Auftrag](docs/DEVELOPMENT-ROADMAP.md), Plan-Commit `db38fae351b936b8a747ccb1426eefd3b8ec25ae`. Ziel 1.6.0: lokale Komponenten erkennen, eigenständig nutzen und verwalten; erste reale MIDI-DDSP-Inferenz ohne laufendes AI Music Studio nachweisen. Plugin-Datenbank nun 1.7.0, KI-Pluginsteuerung 1.8.0, Pattern Studio 1.9.0. Der unmittelbar folgende frühere Planungseintrag ist hinsichtlich der Priorität überholt.

**Nächster Schritt:** isolierten Entwicklungsbranch vom aktuellen main anlegen, tatsächliche Engine-Schnittstellen prüfen und lesende lokale Erkennung plus erste unabhängige MIDI-DDSP-Anbindung gemäß Roadmap implementieren. Ohne Zugriff auf den Windows-PC gezielte Diagnose und native Gegenprobe bereitstellen. Keine neue Version oder Codeänderung durch diesen Planungseintrag. 1.5-test1 bleibt Ausgangspunkt; native UI-Abnahme offen.

## 27.11.2026 – Plugin-Datenbank als neue Entwicklungspriorität (PLANUNG)

Der Projektinhaber hat die universelle Plugin-Parameter-Datenbank für Composition Studio bestätigt. [Aktualisierter Entwicklungsplan und Implementierungsauftrag](docs/DEVELOPMENT-ROADMAP.md), Plan-Commit `5dd2ae2d295b1f7d80058bfe1945db3498f6eb9d`. Ziel 1.6.0: installierte Plugins inventarisieren, geladene Instanzen lesend analysieren, persistenten durchsuchbaren Katalog mit Diagnoseexport und Studio-Integration entwickeln. Ziel 1.7.0: kontrollierte KI-Steuerung und Handbuchintegration. MIDI Pattern Studio folgt als 1.8.0; weitere bisherige Ziele bleiben im Plan erhalten.

**Belegter Ausgangspunkt:** 1.5-test1 auf main über Update verfügbar; native REAPER-Abnahme bei 150 % Windows-Skalierung und endgültige 1.5.0-Freigabe offen. Diese Dokumentationsänderung implementiert keinen Scanner, verändert keinen Softwarecode und veröffentlicht keine neue Version.

**Nächster konkreter Schritt:** Neuen Entwicklungsbranch vom aktuellen main erstellen und das erste lesende Scanner-/Datenbankpaket gemäß Roadmap implementieren und prüfen. Bestehende Update-/Chatfunktionen schützen; keine kostenpflichtigen KI-Aufrufe oder automatische Pluginänderungen. Native Gegenprobe separat dokumentieren.

## 26.11.2026 – 1.5-test1 über Studio-Update bereitgestellt

Der Projektinhaber hat die Bereitstellung als Testfassung über den gemeinsamen Updatekanal ausdrücklich bestätigt. [PR #25](https://github.com/wibem1/Composition-Studio/pull/25) wurde mit `abcd6eab2b524a510211aa59f1209e6ca23d3c2e` in `main` übernommen. Der tatsächliche Download des Updaters liefert `1.5-test1` und stimmt bytegenau mit dem geprüften Studio-Artefakt überein. Der Offline-Installer stimmt ebenfalls mit dem geprüften Artefakt überein. Der vorige [1.4.2-Stand](https://github.com/wibem1/Composition-Studio/tree/62f869672c32cbf52fa7fc2b56ced8f7f87f45a5) bleibt reproduzierbar.

**Installation:** Studio-Menü → Update. Der Updater sichert beim Installieren die vorige Skriptdatei. Studio nach Abschluss erneut öffnen, sofern es nicht automatisch neu startet.

**Nächster Schritt:** Native REAPER-Abnahme bei 150 % Windows-Skalierung. Die endgültige Freigabe von 1.5.0 bleibt offen.

## 26.11.2026 – 1.5.0: Kompakt- und Studioansicht in Entwicklung

**Kandidat:** `1.5-test1` auf [`feat/studio-mode-1.5.0`](https://github.com/wibem1/Composition-Studio/tree/feat/studio-mode-1.5.0). Basis `62f869672c32cbf52fa7fc2b56ced8f7f87f45a5`. `main` liefert weiterhin den veröffentlichten Stand 1.4.2.

**Umgesetzt:** Über **Studioansicht** und **Kompaktansicht** dieselbe laufende Sitzung umschalten. Die Kompaktansicht verwendet die bisherige Fensterkennung und das native REAPER-Docking. Die helle Studioansicht ist frei skalierbar. Die zuletzt gewählte Ansicht und der normale Studio-Fensterrahmen bleiben gespeichert. Im Menü **…** lässt sich das Studiofenster über dem REAPER-Arbeitsbereich maximieren und auf seine vorige Größe zurücksetzen. Nach einem Neustart öffnet es im normalen Fensterrahmen. Chat, Entwurf, Job, Modell, Verlauf und Anwenden nutzen weiterhin dieselben Funktionen. Der bestehende Updateweg zeigt auf `main`. Der Kandidat enthält die Studio- und Offline-Artefakte aus dem modularen Generator.

**Prüfstatus:** Am Code- und Teststand `cc79c4bbae4daddb8d23ac7a6c614518e0cd01cd` waren alle fünf GitHub-Prüfjobs grün. Der [vollständige Offline-Runner](https://github.com/wibem1/Composition-Studio/actions/runs/45832133200) bestand 21 Python-Suiten und drei Lua-Prüfskripte. Abgedeckt sind 112 Dear-ImGui-Layouts, beide Ansichtswechsel mit erhaltenem Entwurf und Vorschlag, Fensterwiederherstellung, Workflow, Modellauswahl, bytegenaue Artefakte und das Offline-Upgrade vom exakten 1.4.2-Stand mit bytegenauer Sicherung. [Lua-Syntax unter Linux und macOS](https://github.com/wibem1/Composition-Studio/actions/runs/45832122870) bestanden. Der native LilyPond-Compilerlauf ist mangels Compiler übersprungen. Native REAPER-Abnahme bleibt offen. Keine Freigabe.

**Nächster Schritt:** Kandidaten nach bestandener GitHub-Regression in einer separaten REAPER-Testumgebung bei 150 % Skalierung prüfen. Kompaktansicht andocken, mit Entwurf und gespeichertem Vorschlag hin- und herschalten, Studiofenster verschieben und skalieren, maximieren und zurücksetzen sowie nach Neustart Ansicht und Fensterrahmen prüfen. Anwenden und Undo an einer Projektkopie gegenprüfen.

## 26.11.2026 – Neue Entwicklungsrichtung vereinbart (Planung)

**Verbindlicher Plan:** [Entwicklungsplan ab 1.4.2](docs/DEVELOPMENT-ROADMAP.md). REAPER bleibt DAW; umschaltbarer heller Studiomodus, MIDI Pattern Studio mit hoher Priorität, eigenständige lokale KI-Modellverwaltung und spätere Spezial-Engines. Keine Laufzeitabhängigkeit von AI Music Studio. Vorhandene Modelle nur nach Prüfung weiterverwenden. Zielversionen 1.5.0 bis 1.11.0 sind Planung, nicht implementiert.

**Aktueller Stand:** 1.4.2 bleibt unverändert veröffentlichte Testfassung. Nutzer hat lokale API-Erreichbarkeit, DDSP-Status und Stimmenkatalog von AI Music Studio bestätigt; unabhängige Modellnutzung und Rendering noch ungeprüft. Keine Softwareänderung, kein Build, kein Release im Rahmen dieser Dokumentation.

**Nächster Schritt:** 1.5.0 – Kompakt-/Studiomodus mit gemeinsamem Chat, heller Studioansicht und persistenter Fensterverwaltung auf separatem Entwicklungsbranch; bestehende Funktionen und Updateweg schützen. Danach Pattern Studio (1.6.0).

## 06.11.2026 – Testfreigabe 1.4.2 veröffentlicht: Spurplatzierung

**Veröffentlichungsauftrag:** Nutzer fordert Veröffentlichung von PR #21. Alle fünf bisherigen CI-Jobs am Featurestand `0b381835429590a575d272b04d66170a78aa0d66` bestanden. Header und Laufzeit auf 1.4.2 synchronisiert, Artefakte neu erzeugt und exakte Installation aus dem veröffentlichten 1.4.1-Stand `b1eadfbc9589d5df4667562c02595826e1ddf503` mit Backup ergänzt. Vollständiger lokaler Release-Runner mit 21 Python-Suiten und drei Lua-Dateien bestanden, einschließlich exaktem Upgrade/Backup aus 1.4.1. Alle fünf CI-Jobs am finalen Kandidaten `0330065ae875ff4b08725417f90029a36f5b43d3` erfolgreich, einschließlich [vollständigem Runner](https://github.com/wibem1/Composition-Studio/actions/runs/42229077772). [PR #21](https://github.com/wibem1/Composition-Studio/pull/21) regulär gemergt: `b0368233bf4be23f5214dcf8266bdf3e9c4fcb33`. Studio und Offline-Installer auf main byteidentisch zum geprüften Kandidaten; tatsächlichen Update-Download ebenfalls bytegenau verifiziert.

**Bedienung:** Studio-Menü → Update, Studio neu starten. Fertigen Vorschlag anwenden: eigener, scrollunabhängiger Dialog. Ja = Varianten einzeln hinter Originalen (zusätzliche Stimmen ohne Quelle ans Projektende); Nein = neue Spuren als Block hinter der letzten gebundenen Quelle; Abbrechen = gespeicherten Vorschlag behalten. Keine erneute KI-Generierung nötig. [Details und Grenzen](docs/TRACK-PLACEMENT.md).

**Grenzen:** Weiterhin Testfreigabe ohne native REAPER-/Windows-Abnahme; keine kostenpflichtigen Anbieteraufrufe. Kein Umbau bereits eingefügter Spuren. Engine, Notations-PR #12 und pausierte Abschnittssteuerung unverändert.

## 06.11.2026 – Wahl der Spurplatzierung vorbereitet (noch nicht veröffentlicht)

**Auftrag:** Neue KI-Spuren wahlweise einzeln hinter ihren Originalspuren oder als zusammenhängenden Block dahinter einfügen; Auswahl ohne Scrollen zum Gesprächsanfang erreichbar.

**Implementiert auf `feat/track-placement-choice-20261106`, Basis main `b1eadfbc9589d5df4667562c02595826e1ddf503`:** Nach **Änderungen anwenden** erscheint im gemeinsamen MIDI-Commit ein nativer Ja/Nein/Abbrechen-Dialog. Ja behält Varianten bei ihrer jeweiligen Quelle; zusätzliche Stimmen ohne Quelle kommen ans Projektende. Nein fügt alle neuen Spuren in Antwortreihenfolge direkt hinter der letzten gebundenen Originalspur ein. Mehrere Varianten derselben Quelle behalten auch beim einzelnen Einfügen ihre Antwortreihenfolge. Der Dialog erscheint unabhängig von der Chat-Scrollposition; die Anwenden-Schaltfläche bleibt außerhalb des Chat-Scrollbereichs. Abbrechen erzeugt keine Spuren/Noten/Tempoänderungen und keinen Undo-Block; der bezahlte Vorschlag bleibt ready, gespeichert und wieder anwendbar. Keine Abfrage bei rein bestehenden Zielen oder Neuanlage ohne Quellkontext. [Bedienung und Abgrenzung](docs/TRACK-PLACEMENT.md).

**Prüfung:** Vollständiger Offline-Runner: 21 Python-Suiten und drei Lua-Dateien bestanden. Neue Produktionsfunktionstests mit tatsächlich verschobenen Mock-Spuridentitäten für beide Modi, Lücken zwischen Quellen, Antwortreihenfolge, wiederholte Quelle, reine Spurauswahl, Abbruch/Wiederaufnahme, bestehende Ziele und Undo-Rollback. Workflow-Abbruch mit gespeichertem Vorschlag und Reload geprüft; 60 bestehende differentielle Plan/Commit-Fälle und 64 echte Dear-ImGui-Layouts weiterhin grün. Zwei HTTP-Tests benötigen lokale Mockserver außerhalb der Socket-Sandbox; vollständiger Lauf dort erfolgreich. Keine kostenpflichtigen KI-Aufrufe, keine native REAPER-/Windows-Abnahme.

**Status/nächster Schritt:** Zur Prüfung auf separatem Branch; keine Versionsänderung, kein Merge und keine Veröffentlichung. Native Gegenprobe an Projektkopie mit beiden Einfügearten, Abbrechen und Undo vor einer Freigabe. Bestehende Spuren werden nicht nachträglich umgeordnet; LilyPond-Importpfad, Engine, Notations-PR #12 und pausierte automatische Abschnittssteuerung unverändert.

## 06.11.2026 – 1.4.1-Patch für gespeicherte Ergebnisübernahme veröffentlicht

**Veröffentlichung der Reparatur:** [PR #20](https://github.com/wibem1/Composition-Studio/pull/20) regulär gemergt, Merge `4ee614b5202bede74dda930a53f1221cb3c043a6`. Header/Laufzeit 1.4.1 auf main. Studio-Blob `200636d8000f318a3cfdde167c5c31ccb824cab0`, Offline-Installer-Blob `c7080eb08c8b4511afcb28249964d5681c542db1`, identisch mit Kandidaten `c12d05d20d7d3f3d263807b712819c7693ffd1f7`. Tatsächlichen Update-Download nach Merge bytegenau verglichen.

**Nachweis:** 20 Python-Suiten und drei Lua-Dateien lokal bestanden, alle fünf CI-Jobs am finalen Kandidaten grün, einschließlich [Gesamtbuild und vollständigem Runner](https://github.com/wibem1/Composition-Studio/actions/runs/42212738082). Produktionsfunktionstest mit altem 1.4.0-Guard, reiner Item-Auswahländerung, Wiederöffnung und einmaligem Apply ohne Provideraufruf; echte Datenänderungen bleiben blockiert. 64 echte Dear-ImGui-Layouts einschließlich sichtbarer Apply-Schaltfläche bestanden. Exaktes Upgrade aus 1.4.0 mit Backup geprüft. Keine bezahlten KI-Aufrufe und keine native REAPER-/Windows-Abnahme: weiterhin Testfreigabe.

**Nutzerweg:** Aktuelles Projekt speichern, Studio-Menü → Update, Studio neu starten. Vorhandenen gespeicherten Vorschlag wiederverwenden; bei Bedarf über Verlauf auswählen und **Änderungen anwenden**. Den Kompositionsauftrag nicht erneut an die KI senden. Bei weiterer Sperre Diagnose nach dem Anwenden-Versuch exportieren: Apply-Status und erste abweichende Feldart sind nun vorhanden. Der exakte damalige native Unterschied war nicht in der alten Diagnose gespeichert; die Korrektur behebt den reproduzierten Auswahl-Fehlalarm, ohne unbekannte tatsächliche Änderungen zu übergehen. [Details](docs/RELEASE-1.4.1.md).

**Nächster Schritt:** Native Gegenprobe mit dem erhaltenen Vorschlag. Guard-Rohdaten, bisherige Ergebnisse, Quell-/Notenschutz und Undo bleiben erhalten. Engine, Notations-PR #12 und pausierte Abschnittssteuerung unverändert.

## 06.11.2026 – Patch 1.4.1: Auswahlwechsel blockiert gespeichertes Ergebnis

**Nutzerfehler:** Screenshot zeigt „Das Original wurde verändert“ nach Medien-Item-Auswahl und keine Ergebnisübernahme. Codeprüfung: Guard speichert rohe Itemchunks einschließlich top-level `SEL 0/1`; eine reine Auswahländerung löst reproduzierbar einen Fehlalarm aus. Das Ergebnis/Apply liegt außerdem im scrollbaren Chat und kann unsichtbar sein. Konkrete alte native Guard-Differenz ist im vorhandenen Diagnoseexport nicht enthalten.

**Korrektur auf `fix/proposal-selection-guard-20261106`:** Nur oberstes Item-SEL für neue und alte Guards normalisieren; andere Source-/MIDI-/Timing-/Identitäts-/Tempodaten weiterhin prüfen. Neueste fertige gespeicherte Antwort nach Laden wieder anzeigen; Apply außerhalb des Chat-Scrollbereichs, adaptive kleine Layouts, bereits angewendete Ergebnisse ohne Apply-Button. Übernahme und erste abweichende Feldart in Diagnose protokollieren. Vorhandene Antwort bei Auswahlwechsel ohne neuen KI-Aufruf wiederverwenden. Header/Laufzeit als Patch-Testfreigabe 1.4.1 vorbereitet. [Wiederaufnahme und Grenzen](docs/RELEASE-1.4.1.md).

**Prüfung:** Fix mit 20 Python-Suiten und drei Lua-Dateien lokal bestanden; vorhandener 1.4.0-Guard im Produktionsfunktionstest, Wechsel der Item-Auswahl, frische Lua-Sitzung und einmaliges Apply ohne Provideraufruf. Echte Änderungen bleiben blockiert. Alle 64 Dear-ImGui-Layouts geprüft; zusätzliche explizite Bounds-Prüfung der Apply-Schaltfläche ergänzt. Exakten 1.4.0-Update-/Backup-Ausgangspunkt `4da4862a10223ca6255f57ffb5c28aac4c1c925b` ergänzt; Release-Runner mit 20 Python-Suiten und drei Lua-Dateien inklusive Upgrade aus 1.4.0 und Backup bestanden; danach reine Feldnamen-Diagnose gezielt erneut geprüft. CI am finalen Kandidaten vor Veröffentlichung prüfen. Keine kostenpflichtigen KI-Aufrufe, keine native REAPER-/Windows-Abnahme. Engine/Notations-PR #12 und pausierte Abschnittssteuerung unberührt.

## 06.11.2026 – 1.4.0 mit kompaktem Musikformat und korrigierter Diagnose veröffentlicht

**Veröffentlichung auf ausdrücklichen Auftrag:** [Release-PR #19](https://github.com/wibem1/Composition-Studio/pull/19) regulär gemergt, Merge `7b68db39ecf57149996396f07bfd6fe2362bee25`. Enthält die exakten Heads aus PR #17/#18 als Vorfahren. Header und Laufzeit 1.4.0 auf main. Studio-Blob `d1f735a23f954c35863bc1371422dfd037998641`, Offline-Installer-Blob `9318e5e7cdd903c18fac424391112eaf83e87bd9`, identisch mit geprüftem Kandidaten `a327b4beaf3f02c7a4226af7824bd45179a9e244`. Tatsächlichen raw.githubusercontent.com-Update-Download nach Merge bytegenau abgeglichen.

**Prüfgrundlage:** Alle 19 Python-Suiten und drei Lua-Dateien lokal sowie alle fünf CI-Jobs am exakten Release-Kandidaten bestanden, einschließlich [Gesamtbuild und vollständigem Runner](https://github.com/wibem1/Composition-Studio/actions/runs/42189790294). Exakte Offline-Installation aus 1.3.0 mit bytegenauem Backup bestanden. Keine kostenpflichtigen Anbieteraufrufe und keine native Windows-/REAPER-/Hörabnahme. Weiterhin Testfreigabe; reale Modellantworten, Tokenersparnis und musikalische Qualität nicht zugesichert.

**Jetzt verfügbar:** Studio-Menü → Update und Studio neu starten. Vollständige Quell-MIDI-Items auswählen und den Bearbeitungsauftrag normal eingeben. Der normale Weg nutzt kompakte vollständige Eingabe und optionale lokal expandierte Figuren, ohne feste Taktgruppen oder zusätzliche KI-Übersetzung. Übernahme weiterhin über **Änderungen anwenden** und bestehende Schutzregeln. Diagnose zeigt für künftige Aufrufe Antwort-/Denktokens, soweit gemeldet, sowie verfügbare sichtbare Teilantworten bei Abbruch; verlorene Altdaten bleiben nicht rekonstruierbar. [Bedienung und Grenzen](docs/RELEASE-1.4.0.md).

**Nächster Schritt:** Native Gegenprobe an Projektkopie mit normalem vollständigem Trackauftrag, Diagnoseexport und Apply/Undo/Neuladen. Pausierte automatische Routing-/Abschnittssteuerung nicht integriert. Engine und Notations-PR #12 unverändert.

## 06.11.2026 – Gemeinsame Testfreigabe 1.4.0 vorbereitet

**Veröffentlichungsauftrag:** Nutzer fordert „veröffentlichen“; nach Infrastrukturfehler jetzt in wieder verfügbarer Umgebung fortgesetzt. PR #17 (`16079791e8c745bb789eacad44991aa424958bc5`) und #18 (`3e09d148b26a7a3b530880dbf16acc1ebc72e438`) jeweils mit allen fünf CI-Jobs grün. Beide Implementierungsstände auf isoliertem `release/1.4.0` zusammengeführt; Quellen/Manifeste gemeinsam abgeglichen, Artefakte regeneriert. Keine Übernahme der lokal pausierten automatischen Routing-/Abschnittssteuerung und keine Änderung von Engine/Notations-PR #12.

**Prüfung:** Gemeinsame Integration mit 19 Python-Suiten und drei Lua-Dateien lokal vollständig bestanden. Header und Laufzeit für Release 1.4.0 synchronisiert, exakter letzter veröffentlichter Stand 1.3.0 (`9a339b90f7a4dfb8b58f27268efc66e7c18ff93b`) als Offline-Update-/Backup-Ausgangspunkt ergänzt. Endgültiger Release-Kandidat lokal ebenfalls vollständig bestanden: 19 Python-Suiten und drei Lua-Dateien, einschließlich exakter Offline-Installation aus 1.3.0 mit Backup. Vor Merge CI am endgültigen Commit prüfen und danach veröffentlichte Dateien samt tatsächlichem Update-Download bytegenau vergleichen. [Releaseumfang und Bedienung](docs/RELEASE-1.4.0.md).

**Grenzen:** Testfreigabe ohne bezahlte Anbieteraufrufe und ohne native Windows-/REAPER-/Hörabnahme. Kompaktes Format spart gemessene Zeichen; reale Tokenersparnis und Modellqualität nicht zugesichert. Diagnose macht künftige Antwort-/Denkanteile überprüfbar, rekonstruiert keine verlorenen Altdaten. Für den kompakten Bearbeitungsweg den normalen Auftrag verwenden; gesamtes Material bleibt Kontext, keine feste Taktgruppensteuerung.

## 05.11.2026 – Token-Diagnose korrigiert, separate Antwort-/Denkzahlen

**Anlass:** Nutzer beanstandet, dass die Diagnose trotz vorhandener Anbieterfelder nicht erkennen lässt, ob Denken oder Antwort den Verbrauch verursacht. Fix unabhängig vom kompakten Format aus PR #17 auf `fix/token-diagnostics-20261105`; keine Übernahme der pausierten Routing-/Abschnittssteuerung, keine neue Version/Veröffentlichung.

**Implementiert:** Getrennte Antwort-/Denktokens mit anbieterabhängiger Definition, ursprüngliche Usage-Metadaten, Kostenanteile und Aufrufstufe/tatsächlich angeforderte Limits. Google getrennt übernehmen; OpenAI-Denken ist Teil der Gesamtausgabe und wird nicht doppelt addiert; fehlende Werte/Anthropic-Aufteilung bleiben unbekannt. Kommunikationslog enthält die Aufteilung pro Aufruf. Bei Tokenabbruch/Timeout sichtbaren Teiltext vor Transportbereinigung für Diagnose sichern, bis 262144 Bytes mit ausdrücklichen Längen-/Trunkierungsangaben; keine Thinking-Blöcke, keine MIDI-Übernahme/Retry. Gemeinsame Feldliste für Export/Neustart; Steuerzeichen sicher als JSON exportieren. [Felder und Grenzen](docs/TOKEN-DIAGNOSTICS.md).

**Prüfung:** 18 Python-Suiten und drei Lua-Dateien im vollständigen Offline-Runner bestanden. Tatsächliche Produktionsfunktionen mit Google/OpenAI/Anthropic-Fixtures, identischer Gesamtausgabe bei unterschiedlichen Denkanteilen, unveränderter Kostensumme, Teilantworten, Unicode/Steuerzeichen, Neustart und Altdateien geprüft. Keine kostenpflichtigen Anbieteraufrufe, keine native REAPER-/Windows-Abnahme. Bereits verlorene historische Aufteilungen bleiben nicht rekonstruierbar.

**Nächster Schritt:** PR/CI prüfen, danach mit dem Format-Prototyp abgestimmt zur Releaseprüfung vorlegen. Engine und Notations-PR #12 unverändert. Die Diagnose verbessert Messbarkeit; sie ist keine Zusage niedrigerer Kosten oder erfolgreicher Komposition.

## 05.11.2026 – Kompakte Ein-/Ausgabe prototypisch implementiert

**Auftrag:** „versuche ein kompakteres Format für Eingabe und Ausgabe.“ Umsetzung separat auf `feat/compact-music-format-20261105`, ausgehend vom dokumentierten Tokenaudit. Die zuvor pausierten Routing-/Abschnittsänderungen wurden nicht übernommen. Keine neue Version oder Veröffentlichung.

**Implementiert:** Gruppierte MIDI1-Eingabe mit Itemreferenz einmal je Quelle und unveränderten fünf Dezimalstellen ohne redundante Nullen. CS2-1-Ausgabe mit Stimmendeklarationen, expliziten Noten und optionalen exakten Figurenreferenzen. Komplette Quelle bleibt als Kontext erhalten; keine Taktgruppensteuerung. Decoder expandiert lokal in den vorhandenen CS-Verarbeiter. Normaler Freitext-Bearbeitungsweg für vollständige MIDI-Items angeschlossen; zusätzliche KI-Übersetzung entfällt. Andere JSON-/Ganztrack-/LilyPond- und gezielte Editorwege behalten ihre Verfahren. Rohantwort und expandierter Payload getrennt gespeichert; bestehende Quell-/Apply-/Undo-Schutzregeln wiederverwendet. [Format und Grenzen](docs/COMPACT-MUSIC-TRANSPORT.md).

**Nachweis:** Vollständiger Offline-Runner mit 18 Python-Suiten und drei Lua-Dateien bestanden. Testweise tatsächliche normale Controller→Komposition→Vorschlag→Save/Reload→Apply-Route mit Anbietermocks; ungültige/abgeschnittene Antworten ohne Teilübernahme. Synthetischer kompletter 72-Takte-Dreistimmer: 10719→268 Zeichen bei identischen expandierten Planeroperationen; 500 nicht wiederholte expressive Noten: 16473→15690 Zeichen. Bei den realen 549 Quellnoten sinkt der gesamte Prompt rechnerisch von 39144 auf rund 16000 Zeichen (etwa 59 %). Keine behauptete exakte Token-/Kosteneinsparung, keine realen Anbieteraufrufe, keine native REAPER-/Windows-/Hörabnahme. Engine und Notations-PR #12 unverändert.

**Nächster Schritt:** PR und CI prüfen; dann Prototyp bewerten, bevor eine Releasefreigabe erfolgt. Reale Generierungsqualität sowie getrennte Antwort-/Denktokens bleiben für spätere Abnahme offen; geringere Zeichenzahl garantiert keine kürzere Denkzeit oder erfolgreiche Antwort.

## 05.11.2026 – Tokenverbrauch geprüft; Konzeptarbeit vor weiterer Umsetzung

**Nutzerentscheidung:** Automatische Steuerung zunächst diskutieren. Die zuvor lokal begonnenen Routing-/UI-Änderungen sind auf `fix/automatic-workload-routing-20261105` pausiert und nicht veröffentlicht. Jetzt ausschließlich Verbrauchsanalyse auf getrenntem Dokumentationsbranch; main-Version 1.3.0 bleibt unverändert. Nachträglich bestätigt: auch der verzögerte fünfte Release-CI-Job aus PR #16 ist erfolgreich beendet.

**Beleg:** Letzte Diagnose 1.3.0: 33932 Eingabetokens, 32768 Ausgabe einschließlich Denken. Geschätzte Kompositionskosten 0,067864 USD Eingabe + 0,327680 USD Ausgabe/Denken (82,84 %); Controller zusätzlich 0,003298 USD. Eingabe enthält 549 Noten, deren lange Quellkennung pro Note wiederholt wird: 20862 von 39144 tatsächlich gesendeten Promptzeichen. Verlustfreie lokale Formatprobe reduziert Promptzeichen rechnerisch um 51,65 % (kurze Quellenreferenzen), mit entfallenden Dezimalnullen um 56,53 %; keine behauptete exakte Tokenersparnis. Zahlen-/Herkunftsgleichheit aller Ereignisse geprüft. Quellformat und Kompositionsprompt unverändert gegenüber 1.1.10.

**Messlücke:** Google-Kandidaten- und Denktokens werden im Code addiert; Export verliert die Aufteilung. Bei MAX_TOKENS wird die unvollständige Antwort gelöscht, bevor Text-/Notenstatistik gesichert wird. Zwei synthetische, mit Produktionsfunktionen geprüfte Verteilungen ergeben denselben Diagnoseexport. Deshalb ist die konkrete Ausgabeverteilung rückwirkend nicht rekonstruierbar. Keine bezahlten API-Aufrufe, keine funktionale Änderung. [Analyse und belegte Grenzen](docs/TOKEN-CONSUMPTION-AUDIT-2026-11-05.md).

**Nächster Schritt zur Diskussion:** Diagnostik getrennt messbar machen und sichtbare Teilantworten erhalten; verlustfreie Eingabedarstellung bewerten. Keine weitere Abschnitts-/Routingimplementierung vor geklärtem Konzept. Erfolgreiche 72-Takte-Läufe ohne damalige Diagnose nicht exakt vergleichbar.

## 05.11.2026 – 1.3.0-Testfreigabe veröffentlicht

**Veröffentlichung auf ausdrücklichen Auftrag:** [PR #16](https://github.com/wibem1/Composition-Studio/pull/16) regulär ohne Admin-Option gemergt, Merge `f603dcd9eecae34ddeb05d39229d99d9da1d474e`. Header/Laufzeit 1.3.0 auf main. Studio-Blob `fbd6a04afb5fded6a2f847294e40175125e7a40d`, Offline-Installer-Blob `b88cd212032a3f414b1805400b09e0b2e746b59f`, identisch mit geprüftem Kandidaten `ca2d85d009d537b35dd6f8adf1a7e4dd0c77c43f`. Tatsächlichen raw.githubusercontent.com-Update-Download nach Merge bytegenau abgeglichen.

**Nachweis und offene Grenzen:** 17 Python-Suiten und drei Lua-Dateien lokal sowie [Gesamtbuild und vollständiger CI-Runner](https://github.com/wibem1/Composition-Studio/actions/runs/42093664773) am exakten Release-Kandidaten bestanden, einschließlich Installation aus 1.2.1 mit Backup. Vier von fünf CI-Jobs zum Downloadabgleich grün (Runner, Linux-/macOS-Syntax, Notenauswahl); [zusätzlicher Score-Bridge-Job](https://github.com/wibem1/Composition-Studio/actions/runs/42093664796) zu diesem Zeitpunkt noch bei Lua-Installation. Dessen Lua-Regression ist bereits im bestandenen vollständigen Runner enthalten. Am Implementierungsstand waren alle fünf Jobs grün. Kein bekannter Testfehler und keine Schutzregel umgangen. Keine native Windows-/REAPER-/Hörabnahme und keine kostenpflichtigen Anbieteraufrufe: weiterhin Testfreigabe, keine behauptete vollständige Produktreife.

**Jetzt verfügbar:** Nach Studio-Menü → Update und Neustart ganze MIDI-Items auswählen; Menü **Ganzer Track: Auftrag vorbereiten** oder `Ganzer Track: Erstelle eine Techno-Version mit Synthie, Bass und Drums.` eingeben. Lokale Aufwandsvorschau, danach ausdrückliche geschätzte Kostenfreigabe, etwa `Track-Aufbau starten: 2 USD`. Gültige Abschnitte bleiben bei späterem Fehler erhalten; `Track-Aufbau fortsetzen` zeigt den Zwischenstand. Keine automatischen Wiederholungen, keine garantierte Preis-/Zeitersparnis oder Rechnungsobergrenze. Nur vollständiges Ergebnis nach **Änderungen anwenden** auf neuen Spuren. [Bedienung und Grenzen](docs/WHOLE-TRACK-WORKFLOW.md).

**Nächster Schritt:** Zusatz-CI-Job nachverfolgen und gezielte native Abnahme an Projektkopie: vollständiger Track, Kostenanzeige, Abbruch/Fortsetzung, Apply/Undo und Neuladen. Engine und Notations-PR #12 unverändert.

## 05.11.2026 – 1.3.0 zur ausdrücklich beauftragten Veröffentlichung vorbereitet

**Auftrag:** „veröffentlichen!“ autorisiert den Ganztrack-Ablauf aus PR #16 als Testfreigabe. Neue Funktion, daher Minor-Version 1.3.0; Header und Laufzeit synchronisiert, Installer neu aus Quellen erzeugt. Letzter veröffentlichter Stand 1.2.1 bleibt unter `d9610ae22dfa26e4ec55dab0b65805fdee8f87f9` reproduzierbar; Offline-Installertest ergänzt diesen exakten Stand mit Backup.

**Nachweis:** Implementierungscommit `82bc716fa00ec43d48a33ba9136b832cecc77b57` mit fünf erfolgreichen CI-Jobs, einschließlich [vollständigem Runner](https://github.com/wibem1/Composition-Studio/actions/runs/42092481764). Release-Kandidat lokal vollständig bestanden: 17 Python-Suiten und drei Lua-Dateien, einschließlich exakter Offline-Installation aus 1.2.1 mit Backup. Vor Merge CI prüfen; danach main-Artefakte und tatsächlichen Update-Download bytegenau vergleichen. Keine bezahlten KI-Aufrufe, keine native Windows-/REAPER-/Hörabnahme. Kosten-/Zeitersparnis und harte Rechnungsobergrenze nicht zugesichert. [Releaseumfang](docs/RELEASE-1.3.0.md). Engine und Notations-PR #12 unverändert.

## 05.11.2026 – Vollständiger Track: begrenzte Aufrufe und gesicherte Zwischenstände

**Auftrag:** Nutzer lehnt Verkürzung des Tracks ab, bestätigt Ganztrack-Ablauf und bemängelt lange, kostenpflichtige Aufrufe ohne verwertbares Ergebnis. Zweite Diagnose 1.2.1: Google Argon beendet mit MAX_TOKENS nach 4:27 Minuten, 33961/32768 Tokens, geschätzte 0,395602 USD. Google-Einzelaufruf enthält kein appseitiges Ausgabelimit; höhere Modellkapazität hier nicht belegt.

**Implementiert auf `feat/whole-track-workflow-20261105`:** Neuer ausdrücklich gewählter Ganztrack-Ablauf mit kostenfreier Vorbereitung, Aufruf-/Tarifvorschau, geschätztem Ausgabenbudget, einem gemeinsamen Werkplan und gespeicherten technischen Fenstern für den gesamten Track. Neue Aufrufe maximal 2048/8192 Ausgabetokens und 120 Sekunden HTTP-Limit; kein automatischer Retry. Gültige Ergebnisse bleiben bei späterem Fehler erhalten und lassen sich nach ausdrücklicher neuer Kostenfreigabe fortsetzen, auch nach Neustart. Unbekannter Verbrauch stoppt Folgeaufrufe. Nur ein technisch vollständiger Vorschlag wird über vorhandene JSON-/CS-/Commit-/Undo-Schnittstellen angeboten; Originale und Tempokarte bleiben erhalten. Keine Kosten-/Zeitersparnis oder harte Rechnungsobergrenze behauptet. [Bedienung, Verträge und Grenzen](docs/WHOLE-TRACK-WORKFLOW.md).

**Prüfstand:** Neuer Produktionsfunktions-Test für kompletten 36-Takte-Umfang, drei Stimmen, spätes Scheitern und Wiederaufnahme mit erhaltenen Ergebnissen, Budget-/Quell-/Projekt-/Abbruchschutz, Persistenz und einmaliges Apply bestanden. Requestparameter und Tokenabbrüche aller drei Anbieter geprüft. Vollständiger finaler Offline-Runner: 17 Python-Suiten und drei Lua-Dateien grün. Anschließend minimale Toleranz für serialisierte Fenstergrenzen ergänzt und gezielt erneut geprüft; CI am gesicherten Commit vor PR-Abschluss prüfen. Keine kostenpflichtigen KI-Aufrufe, keine native Windows-/REAPER-/Hörabnahme. Engine und Notations-PR #12 unverändert.

**Status:** Entwicklungsbranch, keine neue Version oder Veröffentlichung; installierte 1.2.1 unverändert. Nächster Schritt: finalen Runner und PR prüfen, danach gezielte native Abnahme an Projektkopie. Musikalische Kohärenz ist promptgestützt, nicht durch eine unabhängige Qualitätsbewertung belegt.

## 05.11.2026 – 1.2.1-Testfreigabe veröffentlicht

**Veröffentlichung:** [PR #15](https://github.com/wibem1/Composition-Studio/pull/15) gemergt, Merge-Commit `2754871b5e32909cdc0baf263103ece9faf75b0c`. Header und Laufzeit 1.2.1 auf main. Studio-Blob `33764f8200c01d12a77292346bdafc7d30417797`, Offline-Installer-Blob `5a8e4343b6964f24f337914734103e59de2ce871`; beide identisch mit geprüftem Kandidaten `97bc5e88ef6596c59bfd8458c9fa1da3533c9980`. Tatsächlichen raw.githubusercontent.com-Update-Download nach Merge bytegenau abgeglichen.

**Prüfgrundlage:** Alle 16 Python-Suiten und drei Lua-Dateien lokal bestanden, fünf CI-Jobs am exakten Kandidaten erfolgreich; [Gesamtbuild und vollständiger Runner](https://github.com/wibem1/Composition-Studio/actions/runs/42057974341). Exakte Offline-Installation aus 1.2.0 mit Backup bestanden. Unix-HTTP-Erfolg/Timeout real lokal getestet, Windows-Transport nur generiert/statisch geprüft. Keine native Windows-/REAPER-/Liveprovider-Abnahme, keine bezahlten Aufrufe. Daher Testfreigabe, keine bestätigte vollständige Produktreife.

**Nächster Schritt:** Studio-Menü → Update und Studio neu starten. Native Gegenprobe an Projektkopie: längerer Auftrag mit unverändertem Denkaufwand; bei Timeout klare Meldung, kein Retry/Teilimport und keine übernommenen Verbrauchswerte des vorherigen Aufrufs. Zehn Minuten Clientlimit garantieren keine Anbieterantwort. Engine und Notations-PR #12 unverändert.

## 05.11.2026 – Patchfreigabe 1.2.1 vorbereitet

**Fortsetzung auf Nutzerauftrag:** „weiter“ nach dem geprüften Fehlerfix; Veröffentlichung als Testfreigabe über PR #15. Header und Laufzeitkennung 1.2.1, alle Installer aus dem Gesamtbuild. Letzter veröffentlichter Stand 1.2.0 unter `31b5849af27b67dab488bda72c07c9a2d83e3166` bleibt reproduzierbar; Offline-Installertest ergänzt diesen exakten Ausgangsstand mit Backup.

**Umfang:** 600 Sekunden KI-HTTP-Zeitlimit, 620 Sekunden Watchdog, eindeutige Timeoutdiagnose und getrennte Verbrauchswerte pro Aufruf. Keine musikalische Verhaltensänderung oder automatischen Wiederholungen. Fix-CI auf `39e3edc` vollständig grün. Release-Kandidat lokal geprüft: alle 16 Python-Suiten und drei Lua-Dateien bestanden, einschließlich exakter Offline-Installation aus 1.2.0. Vor Merge CI am Release-Kandidaten prüfen, danach veröffentlichte Updatebytes vergleichen. Native Windows-/REAPER-Abnahme bleibt offen; keine bezahlten Anbieteraufrufe. [Releaseumfang](docs/RELEASE-1.2.1.md).

## 05.11.2026 – Diagnose: 180-Sekunden-Abbruch bei Techno-Überarbeitung

**Beleg aus vom Nutzer bereitgestellter Diagnose, Version 1.2.0:** Google/Gemini 3.8 Flash, Denkaufwand high. Controller antwortet nach ca. 9 Sekunden erfolgreich mit NEED_MUSIC. Kompositionsaufruf beginnt 15:04:14 und scheitert 15:07:16 (ca. 182 Sekunden) im Windows-HttpClient `SendAsync(...).GetAwaiter().GetResult()` mit TaskCanceledException. Das korreliert mit dem hart gesetzten 180-Sekunden-Clientlimit; keine Kompositionsantwort, kein Import/Apply dieses Auftrags. Warum die Gegenstelle nicht rechtzeitig antwortet, ist damit nicht weiter belegt. Keine Rohdiagnose oder Nutzernoten ins Repository übernommen.

**Korrektur auf `fix/ai-timeout-diagnostics-20261105`:** KI-HTTP-Zeitlimit auf 600 Sekunden, Lua-Watchdog passend auf 620 Sekunden. Update-/Kataloglimits unverändert kurz. Windows erkennt verschachtelte Cancellation-/Timeout-Ausnahmen als TIMEOUT, Unix klassifiziert curl-Exit 28 und veröffentlicht Status erst nach Abschluss. Fehlermeldung ohne automatische Wiederholung und ohne unvollständige MIDI-Übernahme. Pro-Call-Diagnose löscht alte Token-/Preiswerte; Gesamt-/Auftragssummen bleiben erhalten. So werden beim Fehlschlag nicht mehr die Controllerwerte als Verbrauch der Komposition angezeigt. Tatsächlich vorhandene Verbrauchsdaten werden auch bei Timeout weiter erfasst, sonst bleibt der Verbrauch unbekannt.

**Prüfung:** Vollständiger Offline-Runner mit 16 Python-Suiten und drei Lua-Dateien bestanden; ergänzender gezielter Test auch für gemeldeten Verbrauch trotz Timeout bestanden. Tatsächlicher Unix-curl gegen lokalen Server mit kurzer Zeitlimit-Fehlerinjektion: Erfolg/Timeout, genau ein Request je Versuch, keine Retry-Schleife. Generierter PowerShell-Code und 600/620-Kopplung geprüft; kein natives Windows/PowerShell/REAPER und kein bezahlter Anbieteraufruf. Der Fix behebt das vorzeitige lokale Limit, garantiert aber keine Antwort der Gegenstelle innerhalb von zehn Minuten.

**Status:** Implementierter Fix zur PR-Prüfung, noch nicht veröffentlicht; installierte 1.2.0 unverändert. Musikalische Prompts, Denkaufwand, Routing, Notenauswahl und MIDI-Verhalten bleiben unverändert. Nächster Schritt: CI am Fix prüfen; danach gesonderte Patchfreigabe/native Gegenprobe.


## 05.11.2026 – 1.2.0 mit musikalischen Erweiterungen veröffentlicht

**Veröffentlicht auf ausdrücklichen Nutzerauftrag:** [PR #14](https://github.com/wibem1/Composition-Studio/pull/14) gemergt, Merge-Commit `738288d5c00d32630cd541bf5dedfe094b5092a1`. Header und Laufzeit **1.2.0** auf `main`; Studio-Blob `a6fdab607e1dcbebb5ee475f37d512263c8cf497`, Offline-Installer-Blob `660437d39b95cd7b71ba804c6bd61569b43af3bb`, identisch mit dem geprüften Kandidaten `f306a56570cfc6ffe6ae2f3b25c68349cc97738b`. Regulären raw.githubusercontent.com-Update-Download nach Merge gelesen und bytegenau verglichen.

**Prüfgrundlage:** Alle 15 Python-Suiten und drei Lua-Dateien lokal bestanden; alle fünf Release-CI-Jobs erfolgreich, darunter [Gesamtbuild und vollständiger Runner](https://github.com/wibem1/Composition-Studio/actions/runs/42037984537). Exakte Offline-Installation aus 1.1.11 mit Backup bestanden. Keine Liveprovider-/Hör-/native REAPER-/Windows-/macOS-/Update-Neustartabnahme; echter LilyPond-Compiler SKIP. Weiterhin **Testfreigabe**, keine bestätigte vollständige Produktreife. Engine und Notations-PR #12 unverändert.

**Jetzt benutzbar nach Update:** `Merke musikalisch: …`, `Zeige Musikgedächtnis`, `Lösche Musikgedächtnis`, `Analysiere den Werkzusammenhang`, `Prüfe den musikalischen Gesamtzusammenhang`, `Entwickle die Auswahl zu einem vollständigen Song`. Song erst nach `Änderungen anwenden` auf neuen Spuren; Original und Tempo-/Taktkarte bleiben erhalten. Gedächtnis zunächst Nutzerentscheidungen, Songpfad ein begrenzter Aufruf statt mehrstufigem Agenten. [Befehle und Grenzen](docs/MUSIC-WORKSPACE.md).

**Nächster Schritt:** Studio-Menü → Update, Studio neu starten und native Gegenprobe an Projektkopie durchführen. Neue Songspuren für den Hörvergleich solo schalten; Projekt speichern, um Gedächtnis/Verlauf dauerhaft zu behalten. Veröffentlichung ersetzt die lokale Nutzerinstallation nicht automatisch.

## 05.11.2026 – 1.2.0 zur ausdrücklich beauftragten Testveröffentlichung vorbereitet

**Nutzerfreigabe:** „veröffentlichen!“ autorisiert die Veröffentlichung der neuen musikalischen Funktionen aus PR #14 über den bestehenden main-Updater. Wegen neuer Fähigkeiten Minor-Version **1.2.0**; Header und Laufzeitkennung in den modularen Quellen synchronisiert, Installer aus Gesamtbuild erzeugt. Letzter veröffentlichter Stand 1.1.11 bleibt unter `2742b497de4e2e15c95d86972bb8c6617fd4a3fd` reproduzierbar. Der Offline-Installertest prüft jetzt auch exakt diesen Ausgangsstand mit bytegenauem Backup.

**Freigabeart:** Testfreigabe. Die Funktionstests nutzen simulierte Anbieter/native Schnittstellen; keine musikalische Hör-/Liveprovider-/native REAPER-Abnahme. Vor Merge vollständigen Release-Runner und CI am endgültigen Kandidaten prüfen; danach veröffentlichte Skript-/Installerbytes und tatsächlichen Update-Download abgleichen. [Releaseumfang und Grenzen](docs/RELEASE-1.2.0.md). Keine Änderung an Composition-Engine oder Notations-PR #12, keine automatische Verbesserungsschleife und kein kostenpflichtiger Live-Test.

**Release-Kandidat lokal geprüft:** Alle 15 Python-Suiten und drei Lua-Dateien bestanden, Gesamtbuild aktuell und Offline-Installation aus exakt 1.1.11 mit Backup erfolgreich. Die endgültige CI wird am anschließend gesicherten Release-Commit geprüft.

## 05.11.2026 – Musikalische Erweiterung: Projektgedächtnis, Werkzusammenhang und erster Song-Aufbau

**Auftrag:** Nach Veröffentlichung der Quellmodularisierung fordert der Nutzer neue musikalische Funktionen und bestätigt die Fortsetzung. Umsetzung auf `feat/music-workspace-20261105`, Basis `main` `2742b497de4e2e15c95d86972bb8c6617fd4a3fd`. Keine Veröffentlichung, keine neue Versionsnummer und keine Integration von Notations-PR #12.

**Implementiert:** `Composition-Music-1` als reines Performance-Modell mit Quellenreferenzen und unveränderten expressiven Zeiten; `Composition-Memory-1` für explizite musikalische Nutzerentscheidungen pro Projekt. Kostenfreie Befehle `Merke musikalisch: …`, `Zeige Musikgedächtnis`, `Lösche Musikgedächtnis`. Entscheidungen ergänzen musikalische Folgeaufträge, aber keine Controller-/Titelanfragen; der aktuelle Auftrag hat Vorrang. `Analysiere den Werkzusammenhang` und `Prüfe den musikalischen Gesamtzusammenhang` nutzen die bestehende Analyse mit strukturiertem mehrstimmigem Kontext. `Entwickle die Auswahl zu einem vollständigen Song` erzeugt mit genau einem Anbieteraufruf eine vollständige JSON-Fassung samt validierten Abschnitten, Stimmenrollen und Formbeziehungen. Vorschlag inklusive Quell-/Präferenzsnapshot wird gespeichert, nach explizitem Apply ausschließlich auf neuen Spuren geschrieben; Projekttempo/-taktkarte bleiben erhalten. Die bestehende Engine-JSON-Übersetzung und Commit-/Undo-/Originalschutzlogik werden wiederverwendet.

**Prüfung:** Vollständiger Offline-Runner: 15 Python-Suiten und drei Lua-Dateien bestanden. Neuer Funktionstest nutzt tatsächliche Modell-/Gedächtnis-/Routing-/Launch-/Poll-/Store-/Applyfunktionen mit Provider- und nativen Schreibmocks: Projekttrennung, Präferenzübergabe, präzise Auswahl, expressive Zeitwerte, Übergröße, ungültige Formreferenzen/Noten/Controller, offene Pedale, Save/Reload, stale Quelle, einmalige Freigabe, Fehler und Projektwechsel ohne Teilübernahme/Retry. Alle bisherigen Regressionen und der gezielt isolierte Legacy-Rückvergleich bleiben grün; Source-/Artefaktsynchronität geprüft. Kein bezahlter KI-Aufruf, kein Live-/Hör-/nativer REAPER-Test; echter LilyPond-Compiler SKIP.

**Grenzen:** Das Gedächtnis speichert zunächst Nutzerentscheidungen, keine automatisch erkannten Motivgraphen. Form-/Rollenbezüge sind gespeicherte KI-Interpretationen, keine unabhängig bestätigte Qualität. Erster Songpfad mit einem begrenzten Aufruf, noch kein mehrstufiger Song-Agent oder automatische Verbesserungsschleife. Tempo-/Taktwechsel und Pitch Bend im neuen Songpfad sind nicht freigegeben. [Befehle, Datenverträge und Grenzen](docs/MUSIC-WORKSPACE.md). Composition-Engine main `8b062ea6deea9e7421c62b0dd415cf652b47828a` erneut geprüft und unverändert.

**Nächste Abnahme:** Feature-PR prüfen und native Gegenprobe an Projektkopie mit repräsentativer Anbieterantwort, Hörvergleich sowie Apply/Undo/Neuladen. Erst nach gesonderter Freigabe neue Versionsnummer und Veröffentlichung; installierte 1.1.11 bleibt bis dahin unverändert. Weitere musikalische Ausbauschritte werden auf Basis dieser tatsächlich benutzbaren Schnittstellen eingegrenzt.


## 05.11.2026 – 1.1.11 als Testfreigabe veröffentlicht

**Veröffentlicht auf ausdrücklichen Nutzerauftrag:** [PR #13](https://github.com/wibem1/Composition-Studio/pull/13) gemergt, Merge-Commit `4bae6c519dee0eb45501eee8b30db4740f5b6b0f`. Header und Laufzeit **1.1.11** auf `main`. Studio-Blob `9da856d5fe70140e9298d95483ce91b71aa2d363`, Offline-Installer-Blob `6f3783aa3863b3a536e4485c0dfc384362f5843a`; beide unverändert gegenüber dem geprüften Release-Commit `913ce95139fc5a691319238c5f1bbf2bcbd71a73`. Die tatsächliche raw.githubusercontent.com-Updateadresse nach Merge heruntergeladen und bytegenau mit dem Kandidaten verglichen.

**Nachweis:** Alle 14 Python-Suiten und drei Lua-Dateien lokal bestanden; alle fünf CI-Jobs am Release-Commit erfolgreich, darunter [vollständiger Runner und Artefaktprüfung](https://github.com/wibem1/Composition-Studio/actions/runs/42029643115). Exakte 1.1.10→1.1.11-Offline-Installation mit Backup geprüft. Keine native REAPER-/Windows-/macOS-/Hör-/Liveprovider-/Update-Neustartabnahme; echter LilyPond-Compiler SKIP. Daher weiterhin **Testfreigabe**, keine behauptete vollständige Produktreife. Engine und getrennte Notationsarbeit bleiben unangetastet.

**Nächster Schritt für die installierte App:** Studio-Menü → Update, danach Studio neu starten. Veröffentlichung aktualisiert die lokale Nutzerinstallation nicht automatisch. Erste native Gegenprüfung an gesicherter Projektkopie: Auswahl-/Referenzschutz, Apply/Undo, Reload und Update/Rückfall.

## 05.11.2026 – 1.1.11 zur ausdrücklich beauftragten Veröffentlichung vorbereitet

**Nutzerauftrag:** „veröffentlichen!“ autorisiert jetzt die Veröffentlichung des Refactoringstands über den bestehenden main-Updater. Dies ersetzt die frühere Merge-/Versionssperre für diesen Stand, nicht die Sperre der getrennten Notationsarbeit. Header und Laufzeitversion in den modularen Quellen auf **1.1.11**, alle Artefakte durch Gesamtbuild synchronisiert. [Releaseumfang und Grenzen](docs/RELEASE-1.1.11.md).

**Freigabeart:** Testfreigabe, keine behauptete native Produktreife. Vor Merge Release-Kandidat mit vollständigem Offline-Runner und aktueller CI prüfen; erst danach PR #13 mergen und veröffentlichte main-/Updatebytes abgleichen. Letzter Produktionsstand 1.1.10 bleibt unter `4743491d7081cf009f144a88b70c373047febeab` reproduzierbar. Offline-Installertest ergänzt diesen exakten 1.1.10→1.1.11-Pfad mit bytegenauem Backup. Keine Engineänderung, keine Integration von PR #12, keine neuen musikalischen Module oder bezahlten Provideraufrufe. Native REAPER-/Windows-/macOS-/Hör-/Neustartabnahme bleibt ausstehend.

**Release-Kandidat lokal geprüft:** Gesamtbuild aktuell; alle 14 Python-Suiten und drei Lua-Dateien bestanden. Exakte Offline-Installation aus 1.1.10 samt Backup bestanden; der erste Lauf deckte lediglich eine hart auf 1.1.10 gebundene Argon-Testassertion auf, die nun konsistente Versionsangaben ab 1.1.10 prüft. Keine App-Verhaltenskorrektur für diesen Release-Schritt. CI und Merge werden am anschließend gesicherten Kandidaten durchgeführt.

## 05.11.2026 – Quellmodularisierung und CS-Plan-/Commit-Grenze umgesetzt

**Aktueller Umfang:** 50 registrierte Quellen unter `src/`, davon 17 eigenständig ladbare portable Module/Factories. KI-Requestparameter, musikalische Prompts, JSON-/CS-Datenverarbeitung und Operationsplanung haben explizite portable Schnittstellen. Hostzugriff, Persistenz, Freigabe, Undo, UI und Jobsteuerung sind nach Verantwortung gegliedert. REAPER-Sitzungszustand bleibt bewusst über deklarierte lexikalische Bindungen verknüpft; keine Behauptung einer vollständigen Laufzeitentkopplung oder neuer musikalischer Zukunftsmodule.

**Tatsächliche neue Grenze:** `music/cs_plan` validiert und plant ohne REAPER/IO; `host/reaper/commit` führt den gültigen Plan mit bestehendem Undo/Rollback aus. Keine geänderten musikalischen Regeln oder Prompts. Struktureller Test rekonstruiert nach Rücksetzen dieser mechanischen Extraktion exakt den separat geprüften M2-Code; 60 Differentialfälle vergleichen Ausgaben und Host-Aufrufreihenfolge mit M2, inklusive Fehler/Rollback.

**Prüfung:** Gesamtbuild/Artefaktsynchronität und deterministische Wiederholung, 14 Python-Suiten sowie drei Lua-Dateien bestanden; darunter alle bisher vorhandenen Tests, Unicode-/Transportfehlerabsicherung, portable Modulgrenzen und die neue Plan-/Commit-Differentialprüfung. Compiler ohne `LILYPOND_EXE` ausdrücklich SKIP, kein installierter REAPER, kein nativer Windows-/macOS-/Hör-/Liveprovider-Nachweis. [Build und aktuelle Grenzen](docs/MODULARIZATION-DEVELOPMENT.md), [Modulkarte](docs/MODULARIZATION-SOURCE-MAP.md). CI führt nun den vollständigen Runner aus.

**Übergabe:** Umsetzung wird im bestehenden Review-PR #13 gesichert. `main`, Produktversion 1.1.10, Engine und Notations-PR #12 unverändert; kein Merge/Release. Nächste Abnahme: Review des Refactoring-Diffs und eine gebündelte native REAPER-Gegenprüfung an Projektkopie (Auswahl/Referenzschutz, Apply/Undo, Reload und Update/Rückfall), bevor eine Produktfreigabe behauptet wird. Neue Engine-/Musikmodell-/Memory-/Songfunktionen sind keine Voraussetzung dieses Bestandsrefactorings.

## 05.11.2026 – Bestehende Entwicklungsquellen vollständig aufgegliedert

Alle 43 Quellbereiche des bestehenden Studios liegen jetzt in `src/`, mit versioniertem Manifest für Bindungen, Import-/Exportverträge, externe Abhängigkeiten und Hostzugriffe. Zwölf portable Module sind ohne REAPER/IO/Netz ladbar; Host-/Workflow-/UI-Einheiten bleiben geordnet in derselben Sitzung verknüpft. `tools/build_studio.py` erzeugt alle drei eigenständigen Laufzeit-/Installerartefakte, `--check` schreibt nichts. Der erzeugte Gesamtcode ist bytegleich zu M2 `b35301c`. Nicht mit einer vollständigen Entkopplung des veränderlichen Hostzustands oder bereits implementierten Zukunftsmodulen verwechseln.

Vollständiger Offline-Runner: 13 Python-Suiten und drei Lua-Dateien bestanden, inklusive reparierter HTTP-Fixture, portablem Kontext-/JSON-/CC-/Tempo-/Sustain-/Scopevertrag, Originalschutz, UI, Installer und Rollback. Echter Compiler ausdrücklich SKIP; REAPER nicht installiert. [Build-/Schnittstellenanleitung](docs/MODULARIZATION-DEVELOPMENT.md), [Quellkarte](docs/MODULARIZATION-SOURCE-MAP.md). Keine Version, Veröffentlichung, Engineänderung oder Notationsintegration. Nächster interner Schritt vor Abschluss des Refactoring-PR: reine CS-Operationsplanung aus dem nativen Commit herauslösen und gegen die bisherige Ausführung differenziell prüfen.

## 05.11.2026 – M2: zwei Auditbefunde gezielt abgesichert

Transporttest erhält explizite lokale Fixture-Schlüssel; der Test für fehlende Schlüssel entfernt sie gezielt. Fünf lokale HTTP-Seiten, Authheader, Pagination, Filter, Cache und Fehlerpfade bestanden. Keine echten Providerzugänge. JSON-Decoder verwendet ausdrücklich die Lua-Standardbibliothek `_G.utf8.char`, statt die gleichnamige lokale Antworthelper-Funktion zu indizieren. Regression im realen lexikalischen Umfeld: literales/escaped Unicode, Surrogatpaar und ungültige Escapes bestanden. Versions-Differentialtest weiterhin bestanden; Offline-Payload synchronisiert. Diese Fehlerkorrektur ist getrennt von den folgenden Quellenextraktionen. Keine Änderung von Prompts, musikalischen Algorithmen, Version oder main. Nächster Schritt: bestehende Entwicklungsquellen vollständig nach Audit-Verantwortlichkeiten aufteilen und gemeinsame portable Module sowie Ein-Datei-Build absichern.

## 05.11.2026 – Modularisierung begonnen: Versionsvergleich isoliert (M1)

**Auftrag:** Nutzer beauftragt jetzt die Umsetzung der Modularisierung. Erster begrenzter Schritt gemäß Audit auf `refactor/version-module-20261105`, ausgehend vom Auditbranch und produktivem `main` `4743491d7081cf009f144a88b70c373047febeab`. Produktversion bleibt **1.1.10**, kein Merge/Release, keine Engineänderung oder Übernahme aus PR #12.

**Implementiert:** `src/core/version.lua` mit `parts`/`is_newer`; `tools/build_version_module.py` bettet es in den bisherigen lokalen Versionsvergleich ein. Studio bleibt eine eigenständige Laufzeitdatei ohne `require`. Rescue-Updater und Offline-Installer regeneriert; vorhandene Generatorgrenzen übernehmen das Modul ohne Generatorumbau. Drei Testharness-Dateien nur an die neue Abschnittsmarkierung angepasst. [Entwicklungs-/Buildanleitung](docs/MODULARIZATION-DEVELOPMENT.md). CI um Modul-Parität und vorhandene Import-/Updaterprüfungen ergänzt.

**Nachweis:** Neuer Differentialtest vergleicht Modul, Studio, Updater und Offline-Installer jeweils mit dem ursprünglichen Produktionsvergleich: 27 Parserfälle + 729 Versionspaare pro Kopie bestanden. Vollständige Studioquelle außerhalb des Modulblocks nachweislich byteinhaltlich unverändert; alle drei Lua-Artefakte syntaktisch gültig. Alle drei Generatoren erneut ausgeführt, Ausgaben byteidentisch. Neun bisher grüne Python-Suiten und drei Lua-Dateien erneut bestanden, einschließlich Start-/Import-/Undo-/Rollbackmocks, 64 Layouts, 6 Picker-Interaktionen, Kosten-/Reasoning-/Persistenz-/Installerprüfungen. Zusammen mit neuer Suite zehn Python-Suiten bestanden. Transporttest erneut mit Socketberechtigung ausgeführt: derselbe bekannte Fixturefehler bei Zeile 77, nicht behoben. Echter LilyPond-Compiler SKIP; keine native REAPER-/Liveprovider-/Hörprüfung und keine vollständige Produktfreigabe.

**Nächster einzelner Schritt:** Die bereits diagnostizierte Transport-Fixture mit fehlenden Testschlüsseln separat korrigieren und den tatsächlichen lokalen HTTP-/Pagination-/Fehlerpfad absichern (M2); danach Unicode-Scopefehler separat behandeln und erst anschließend weitere Formatmodule extrahieren. M1 ist implementiert und offline regressionsgeprüft; die Gesamtmodularisierung ist noch nicht abgeschlossen.


## 05.11.2026 – Architektur-Audit und konkreter Modularisierungsplan (nur Dokumentation)

**Basis:** GitHub `main` `4743491d7081cf009f144a88b70c373047febeab`, Studio **1.1.10**. Zentrale Standards vollständig gelesen; Engine `main` `8b062ea6deea9e7421c62b0dd415cf652b47828a` lesend geprüft. Separater Branch `docs/modularization-audit-20261105`; kein Merge, keine Version, keine Quell-/Installeränderung, keine Integration oder Änderung von PR #12.

**Ergebnis:** [Architektur-Audit und Plan](docs/MODULARIZATION-AUDIT-2026-11-05.md) mit [Funktionsinventar](docs/MODULARIZATION-FUNCTION-INVENTORY-2026-11-05.md), Modulverantwortungen, Aufrufketten, Host-/Musikgrenzen, Daten-/Portverträgen, Engineabgrenzung, Risiken und messbaren Zwischenzielen. Studio nutzt einen Lua-JSON-Kompatibilitätsadapter und den bereits gemeinsamen Workflow-Kern; keine aktive JavaScript-Engine im Standardpfad. Engine-Docs/Manifest/Runtime und Studioabläufe divergieren; kein stilles Upgrade. Ein-Datei-Update-/Repairvertrag muss erhalten bleiben.

**Aktuell geprüft:** 9 von 10 vorhandenen Studio-Python-Suiten bestanden (u. a. 64 Dear-ImGui-Layouts, 6 Picker-Interaktionen, 32 Kostenprüfungen, 28 Reasoning-Fixtures); drei Lua-Dateien unter Lua 5.4 via lupa bestanden; Engine-Node-Regression bestanden. Echter LilyPond-Compiler ausdrücklich SKIP. `test_model_transport.py` nach Aufhebung des Sandbox-Socketblocks weiterhin fehlgeschlagen: leere Schlüssel-Fixture, 0 HTTP-Requests; bestätigt, nicht repariert. Zusätzlich Unicode-Bestandsfehler isoliert reproduziert: lokale Funktion `utf8` verdeckt `utf8.char` im JSON-Decoder bei `\u`-Escapes; extrahierte Tests übersehen den Scope. Keine neuen REAPER-/Liveprovider-/Hörtests, keine vollständige Produktfreigabe. Details und Grenzen im Audit.

**Nächster einzelner Entwicklungsschritt (erst nach Folgeauftrag):** Nur `version_parts`/`version_is_newer` als internes Modul mit unveränderter Semantik und weiterhin einer ausgelieferten Datei isolieren; Differentialtests sowie bestehende Update-/Offline-/Rollbackprüfungen. Transport-Fixture und Unicodefehler als getrennte Folgeaufgaben, nicht nebenbei beheben. Die eigentliche Modularisierung ist noch nicht begonnen.

**Übergabe:** Auditbranch nach GitHub gepusht. PR-Anlage noch blockiert durch Proxy-HTTP-403 für `api.github.com` (Git-Zugriff funktioniert). Domain sowie wiederverwendbare Setup-/Startanweisungen im Cloud-Entwurf gespeichert; erst nach Aktivierung der Netzfreigabe PR gegen `main` anlegen. Kein bestehender Notations-PR verändert.


## 05.11.2026 – Verbindliche Zielsetzung: modularer, hostübergreifend nutzbarer Kompositionskern (nur Dokumentation)

**Entscheidung:** Composition Studio wird im bestehenden Repository weiterentwickelt, **kein neues Repository**. Ziel ist die verhaltenserhaltende Modularisierung des bestehenden REAPER-Skripts und anschließend die Ergänzung von Music Model, Music Memory, übergreifender musikalischer Analyse, Arrangement, Workflow, Qualitätsprüfung sowie Song Construction/Musical Form & Development. Dieselbe Architektur soll künftig sinngemäß oder durch kompatible Module in MuseScore und Maestro verwendbar sein. Bestehende `wibem1/Composition-Engine` vor technischer Duplizierung prüfen. Die laufende Notationsentwicklung (PR #12) bleibt vorerst getrennt.

**Verbindliches Konzept:** [docs/MODULAR-ARCHITECTURE-VISION.md](docs/MODULAR-ARCHITECTURE-VISION.md). **Status:** Zielsetzung dokumentiert; keinerlei neue musikalische Module implementiert oder getestet. Keine Versionsnummer, keine Quellcode-/Updater-/MIDI-Änderung und keine Testfreigabe.

**Nächster einzelner Entwicklungsschritt:** Architektur-Audit des tatsächlichen Produktionscodes, Tests, Abhängigkeiten und Composition-Engine-Schnittstellen mit einer konkreten, kleinen ersten Extraktionsaufgabe. Erst danach isolierter Refactoring-Branch und Regressionstests; `main` und die bestehende Notationsarbeit bleiben dabei geschützt.


## 04.11.2026 – Gemini 4 Argon, Testkandidat 1.1.10 (PR #11)

**Ausgangslage:** `main` v1.1.9, Gemini 4 Argon fehlte in `MODELS.google`. Verbindliche Standards, Projektanweisungen, Projektstand und betroffenen Code erneut von GitHub gelesen. Separater Branch `fix/google-argon-featured-20261104` und [PR #11](https://github.com/wibem1/Composition-Studio/pull/11).

**Änderung:** Gemini 4 Argon als erstes Google-Hauptmodell mit der offiziellen Kennung `gemini-4-argon` ergänzt. Die bestehende Google-API-Route, `thinkingLevel` (low, medium, high) und Modellkatalog-Abfrage bleiben unverändert. Kostenansatz aus Googles offiziellen Unterlagen: 2/10 USD je 1 Mio. Input-/Output-Tokens und 0,1 USD Cached Input bis 30.11.2026, danach 4/20/0,2 USD. **Kein Free-Tier-Zugang**; API-Abrechnung separat vom Google-Abonnement. Die bestehende Update-Versionsprüfung benötigt eine neue Version: Skript-Header und Laufzeit 1.1.10. Offline-Installer synchronisiert, identische vollständige Skript-Bytes im Payload geprüft. Keine Migration oder Änderung der gespeicherten Einstellungen, API-Schlüssel, MIDI-Daten oder Projekte.

**Prüfung:** Der erste PR-CI-Lauf deckte eine veraltete Offline-Installer-Payload auf, nach Synchronisierung behoben. Zusätzlicher Produktionscode-Test für Argon-Modell-ID, Vorauswahl, Denkmodus (low/medium/high/auto) und Kostensätze ergänzt. [Modellauswahl/64 Layouts/Offline-Installations-Regression (Run 41876804873)](https://github.com/wibem1/Composition-Studio/actions/runs/41876804873) **success**. [Score-Workspace (Run 41876804942)](https://github.com/wibem1/Composition-Studio/actions/runs/41876804942) **success**. [Notenauswahl (Run 41876804889)](https://github.com/wibem1/Composition-Studio/actions/runs/41876804889) zuletzt in Ausführung; vor Merge Abschlussstatus erneut kontrollieren. **Kein** Live-Google-API-Test, keine vollständige App-/Neustart-/REAPER-7.83-Prüfung. Nur Testfreigabe.

**Veröffentlicht als Testfreigabe:** [PR #11](https://github.com/wibem1/Composition-Studio/pull/11) auf `main` gemergt, Merge-Commit `15a80193b9a119a9a3bc36b89081ce2e1b496351`. Anschließend Skript und Offline-Installer erneut direkt aus `main` gelesen: Header und Laufzeit **1.1.10**, Skript-Blob `4b207125a7b68d1110aeb5cc2e51ce95adf459d8`; Installer-Blob `4aaa8b8b428641a145cff37e698abd0e1c402c79`, enthaltener Code vollständig identisch mit dem `main`-Skript. Letzte funktionale Tests: Modellauswahl/Layout/Installer [Run 41876946939](https://github.com/wibem1/Composition-Studio/actions/runs/41876946939) mit sämtlichen Jobschritten erfolgreich; Score-Workspace [Run 41876947084](https://github.com/wibem1/Composition-Studio/actions/runs/41876947084) Job erfolgreich; Notenauswahl [Run 41876804889](https://github.com/wibem1/Composition-Studio/actions/runs/41876804889) erfolgreich am identischen Produktionscode vor reinen Dokumentations-/Teständerungen. Finaler Notenauswahl-Run 41876947014 zuletzt noch queued. Kein echter REAPER-Neustart- oder Google-API-Livetest. **Nächster Schritt:** Im Studio-Menü → Update auf 1.1.10 wechseln, Studio neu starten, Google → Gemini 4 Argon auswählen. Die installierte Nutzerfassung wird nicht automatisch aktualisiert.

## 04.11.2026 – Modellauswahl korrigiert, Testfreigabe 1.1.9 veröffentlicht

**Auftrag und Ursache:** Globale Standards, AGENTS, Projektstand, README und Produktionscode gelesen; TODO.md existiert nicht. `main`/installierter Header 1.1.8. Im echten REAPER 7.83 beobachtet: 86 OpenAI-Modelle in einer überlangen Liste, Google und Anthropic erst darunter; automatischer Katalogabruf bei jedem Öffnen. Nutzer wünscht kompakte Hauptmodellauswahl, keine starre Dreiergrenze und keine 20 Einträge.

**Implementiert:** Anbieter fest oberhalb der scrollbaren Liste, kurze bestehende Projekt-Vorauswahl plus abweichendes gespeichertes Modell, vollständiger Katalog nur optional mit Suche. Stabile Modell-IDs unabhängig vom Anzeigenamen. Öffnen/Anbieter ansehen ohne Netzwerk oder Persistenzänderung; manuelle Aktualisierung des angesehenen Anbieters ohne Wechsel der aktiven Auswahl. Modellauswahl während laufender Aufträge gesperrt. Keine Migration, kein Zurücksetzen von Einstellungen, Katalogen, Schlüsseln, Verlauf oder Projektdaten.

**Nachweise:** Gesamtsyntax Lua 5.4, sechs echte Dear-ImGui-Interaktionsfälle plus gezielte Katalogabfrageprüfung, 64 Layouts, beide Lua-Editor-/Notenauswahltests, 34 Start-/Import-/Updateprüfungen inklusive echtem LilyPond, Updatehelfer und Offline-Installation aus 1.1.8 sowie fünf älteren Ständen mit exakter Sicherung/Fehlererhalt bestanden. Direkter REAPER-7.83-Test der unveränderten Produktions-Auswahlfunktion im isolierten Fenster: Anthropic/Google sichtbar und Claude-/Gemini-Auswahl korrekt. Keine Einstellungen oder MIDI dabei geschrieben. Vollständige Abgrenzung und Windows-lupa-Testgrenzen: [docs/RELEASE-1.1.9.md](docs/RELEASE-1.1.9.md).

**GitHub-Nachweis:** [PR #10](https://github.com/wibem1/Composition-Studio/pull/10), getesteter Quellcommit `eb9f34ab9744312d5a7ee1bcd916a352a9846013`. Alle drei PR-Runs erfolgreich: [Modellauswahl](https://github.com/wibem1/Composition-Studio/actions/runs/41823481960), [Editor-Brücke](https://github.com/wibem1/Composition-Studio/actions/runs/41823481948), [Notenauswahl](https://github.com/wibem1/Composition-Studio/actions/runs/41823482009). GitHub-Blob-SHAs mit lokalen getesteten Bytes abgeglichen: Skript `99a15280235daf3ce8d2d781dacf71117b0bac0a`, Offline-Installer `5650d110290aea5168c8da5d643612249381eebb`. Veröffentlichung und Byteabgleich siehe unten.

**Veröffentlicht auf Nutzerfreigabe „weiter“:** [PR #10](https://github.com/wibem1/Composition-Studio/pull/10) ist gemergt, Merge-Commit `dee9ec31a277d12584c94dab05e5a2fb591e56dc`. Nach Merge direkt aus GitHub `main` erneut gelesen: Header und Laufzeit jeweils 1.1.9; Skript-Blob `99a15280235daf3ce8d2d781dacf71117b0bac0a`, Offline-Installer `5650d110290aea5168c8da5d643612249381eebb`, unverändert gegenüber den geprüften Bytes. Zusätzlich echte reguläre raw.githubusercontent.com-Updateadresse heruntergeladen und identischen Skript-Blob bestätigt. **Studio-Menü → Update** liefert damit 1.1.9. Vorheriger Stand 1.1.8 bleibt unter `e9d857267be47dfab9bb3bb78aa154e1614508ca` reproduzierbar. Updater/Backup/Repair unverändert. Kein realer Update-/Neustart-/Live-KI-Gesamttest; installierte Benutzerfassung durch Veröffentlichung nicht automatisch ersetzt. Nächster Schritt: vorhandene Studio-Updatefunktion ausführen und die kompakte Anbieterauswahl im Dock bestätigen.

## 03.11.2026 – Abschlussprüfung und beauftragte Testfreigabe 1.1.8 (PR #9)

**Aktueller Auftrag:** Vorhandene Arrangement-/Notations-/Piano-Roll-Integration abschließen und über den bestehenden Updater veröffentlichen; fehlende Praxis ausdrücklich dokumentieren. Diese aktuelle Nutzerfreigabe ersetzt die früheren Merge-Sperren weiter unten. Globale Standards und aktuelle Repo-Anweisungen/Quellen von GitHub gelesen; keine Neuentwicklung.

**Gezielte Korrekturen:** Analyse-Folgeauftrag bewahrt den gespeicherten Editor-/Einzelnotenscope und read-only Referenztext, statt unbemerkt alle Items der Spuren einzubeziehen. Einzelnoten-Fortsetzung wird nicht zu Vollitem-Fortsetzung erweitert. Editorbezogene Neuanlagen behalten ihren Kontext. Produktionsfunktions-Regressionen ergänzt; veraltete Testmocks und JSON-Quelltextassertionen an den bestehenden Adapter angepasst.

**Nachweis lokal:** volle Lua-5.4-Syntax, alle drei Lua-Testdateien und alle neun Python-Testsuiten bestanden. Darunter 33 Start-/Import-/Updateprüfungen, 64 Dear-ImGui-Layouts, 32 Kostenprüfungen, 28 Denkmodusfixtures, Auswahl-/KI-Patch-/Quellschutz, gespeicherte Analyse → Revision, direkter Referenzschutz, Installation echter 1.1.7-Bytes mit bytegenauer Sicherung unter Unix-/Windows-Transportmocks. Echter LilyPond-Compiler ausgelassen. [Vollständige Testmatrix und Wiederherstellung](docs/RELEASE-1.1.8.md).

**Versions-/Updateweg:** Header und Laufzeitversion 1.1.8, weiterhin `Studio-Menü → Update` aus `main`; bestehender Offline-Installer aus denselben Bytes regeneriert, bestehender Updater unverändert. Ausgangsstand 1.1.7: `9dfebaeb2b2cda7fc562aee693162b9aada7801b`, vor Merge zusätzlich als Branch `recovery/v1.1.7` gesichert. Keine Konfigurations- oder Projektdatenmigration.

**Evidenzgrenze:** ausschließlich automatisierte Tests; kein laufendes REAPER, kein Live-KI-Test, keine native Windows-/macOS-Abnahme und kein Menü-/Netzwerk-/Neustart-End-to-End-Nachweis. **Testfreigabe, nicht SAFE / nicht vollständig praxiserprobt.** Nächster Schritt: ein gebündelter Praxisvergleich an Projektkopie (beide Editoren, markierte Melodie plus Referenzstimmen, bestätigte Änderung und Undo).

**Veröffentlicht:** [PR #9](https://github.com/wibem1/Composition-Studio/pull/9) ist nach `main` gemergt, Merge-Commit `9277c72649ec7314e9e9d7724ae8f559539a0cbd`. Alle vier automatischen Runs für den getesteten Quellcommit `793167c41c7a5144dc6686e7bec1ba38941261f8` sind `success`: [Lua-Syntax/JSON (Linux und macOS)](https://github.com/wibem1/Composition-Studio/actions/runs/41651628072), [Notenauswahl](https://github.com/wibem1/Composition-Studio/actions/runs/41651641082), [Editor-Brücke PR](https://github.com/wibem1/Composition-Studio/actions/runs/41651640951), [Editor-Brücke Push](https://github.com/wibem1/Composition-Studio/actions/runs/41651628480). Nach Merge aus GitHub `main` neu eingelesen: Header und Laufzeitversion jeweils **1.1.8**, Quellbytes identisch mit der lokal getesteten Fassung (Git-Blob `a103b2438b7684eaf509c475cf9b3188e7d42dec`). Die vorhandene Updatefunktion lädt weiterhin genau diese Datei aus `main`. Branch `recovery/v1.1.7` wurde auf den unveränderten 1.1.7-Commit geprüft. Keine Behauptung eines realen REAPER-Update-/Neustarttests.


## 03.11.2026 – Piano-Roll und Notationseditor gleichberechtigt, harmonischer Referenzkontext (Draft-PR #9)

**Nutzerauftrag:** „weiter! Dasselbe sollte übrigens auch im Pianoroll Editor möglich sein.“ Auf Grundlage der erneut aus GitHub gelesenen Entwicklungsstandards sowie `AGENTS.md`, `PROJECT_STATE.md`, `Composition Studio.lua` und der Tests des aktuellen Branches `feat/score-workspace-bridge-20261103` (keine Annahme aus Chats) umgesetzt.

**Implementierung auf Draft-PR #9, `main` weiterhin v1.1.7:**
- Die Editor-Arbeitskontexte gelten für **REAPER-Piano-Roll UND REAPER-Notenansicht**, denn beide bearbeiten dieselben MIDI-Takes. Neue Erkennung ausdrücklicher Arbeitsaufträge: `Piano-Roll`, `Pianoroll`, `Piano Roll`, `MIDI-Editor` ebenso wie `Partitur`/`Notenansicht`. Bei explizitem Gesamteditor-Auftrag werden alle im geöffneten MIDI-Editor enumerierten sichtbaren Takes als *read-only Kontext* benutzt; bei ausdrücklicher Notenauswahl nur die ausgewählten Noten als *Bearbeitungsziel*.
- `Zeige Piano-Roll` und Studio-Menü `Piano-Roll öffnen` wechseln über die native MIDI-Aktion `View: Mode: piano roll` in die Piano-Roll-Darstellung. Keine Ausführung des separaten Notations-Shortcuts und keine automatische Veränderung von Schlüssel, Zoom, Noten oder Item-Auswahl. Wenn REAPER die Aktion nicht anbietet, verständliche Rückmeldung und manuelle Möglichkeit `Alt+1`.
- **Harmonischer Referenzkontext** für ausgewählte Noten: `editor_reference_excerpt(selection)` ermittelt ein QN-Fenster der Note-Selection ±2 Viertel, sammelt höchstens **160** Noten aus den im Editor sichtbaren Stimmen (inklusive nicht editierbarer Referenz-Takes), und markiert sie unmissverständlich als **nicht editierbare Referenz**. Der Ausschnitt ergänzt Controller-Prompt, nachfolgende KI-Analyse/Komposition sowie direktes `notation_patch_prompt`. Originalspuren, Quell-GUIDs/Notenindices und Freigabemechanismus bleiben getrennt; das Referenzmaterial erweitert **nicht** den Übernahmebereich. Zu große Partitur (>2500 Note-Events) => Referenzauszug ausdrücklich als nicht verfügbar gemeldet, kein stilles Auslassen.
- **Schutz:** „markierte/ausgewählte MIDI-Noten“ ohne vorhandene editierbare Einzelnotenauswahl führt zu Abbruch statt versehentlicher Auswahl ganzer Items. Controller-`ACTION|` auf vollständige MIDI-Items aus dem read-only-Gesamteditor-Kontext sind explizit gesperrt. Bestehende Freigabe-/Undo-Schutzfunktion für Einzelnotentransposition und eingeschränkte KI-Note-Patches bleibt unverändert.

**Nachweis:** [GitHub Actions Run 41639625177](https://github.com/wibem1/Composition-Studio/actions/runs/41639625177) und [41639625193](https://github.com/wibem1/Composition-Studio/actions/runs/41639625193) beide `success`: Lua-5.4-Syntax und Produktionsfunktions-Mocks für beide Editoransichten, getrennte Markierung/Referenz, zwei Instrumentalspuren, native Ansicht-Piano-Roll (ohne Notationsskript), unveränderte MIDI-/CC-/Item-Auswahl, fehlende Selektion, Vollitem-Sofortaktion-Sperre sowie fortbestehende v1.1.7-Auswahl-/KI-Notenpatch-Regressionen. **Keine** realen grafischen REAPER-7.83- oder Live-KI-Tests. Die Version 1.1.7 bleibt vorerst verfügbar und unverändert; PR #9 ist nicht freigegeben.

**Nächster einzelner Schritt:** In einer gesicherten REAPER-Projektkopie mit 2–3 Instrumental-MIDI-Takes zunächst Piano-Roll-/Notenansicht-Wechsel (`Zeige Piano-Roll`, `Zeige Partitur`) real prüfen; danach dieselbe markierte Melodie jeweils im Piano-Roll und Notationseditor mit `Analysiere die markierten Noten` testen (Referenzstimme soll einbezogen, aber nicht verändert werden). Erst nach dieser Gegenprobe Merge/Updatefreigabe erwägen. Keine automatische Partitur-/Piano-Roll-Umschaltung bei jeder KI-Änderung.

**Details:** [docs/SCORE-WORKSPACE-INTEGRATION-2026-11-03.md](docs/SCORE-WORKSPACE-INTEGRATION-2026-11-03.md).

## 03.11.2026 – Partitur als gleichwertiger Composition-Studio-Arbeitsbereich (Draft-PR #9)

**Nutzerziel:** Arrangement und native REAPER-Notenansicht sollen gleichwertige Arbeitsorte für Komposition, Analyse, Fortsetzung und Bearbeitung sein; keine eigene Notationsengine, keine zweite Composition-Studio-Oberfläche. Zentrale Standards und das aktuelle Repo-`AGENTS.md`, `PROJECT_STATE.md`, Hauptskript 1.1.7, separates Notation-Studio-Skript 0.1.24 sowie das kompakte Notations-Shortcut-Skript aus `feat/reaper-notation-one-shot-20261102` wurden direkt auf GitHub geprüft. Das alte Notation Studio v0.1.24 ist wegen bekannter unkontrollierter Anzeigeaktionen **nicht** Grundlage der Integration.

**Ein überschaubarer, umgesetzter Entwicklungsschritt:** auf `feat/score-workspace-bridge-20261103`, [Draft-PR #9](https://github.com/wibem1/Composition-Studio/pull/9), v1.1.7 auf `main` **nicht verändert**.
- Zusätzlicher **Notations-Workspace-Kontext** aus `MIDIEditor_EnumTakes(editor,i,false)` (alle im Editor geführten MIDI-Takes, statt nur in REAPER editierbarer ausgewählter Noten), inklusive Spur-/Item-GUIDs, Tonhöhen, PPQ-Positionen/-Dauern und Kanälen. Read-only Scope (`score_context=true`) für musikalische Analyse bzw. als Quelle für Varianten/zusätzliche Instrumente; schreibende CS|target-/CS|track-Übernahmen werden im Partiturscope abgewiesen. Über 2500 sichtbare MIDI-Noten: expliziter Abbruch statt stiller Kürzung teurer KI-Kontexte.
- `Analysiere die sichtbare Partitur`: nutzt unmittelbar die schon vorhandene Analyse und deren Vorschlags-/Speicherverfahren; auch ohne markierte MIDI-Noten oder Arrangement-Items. `Ergänze eine neue Cellostimme zur Partitur`: Controller-/Kompositionspfad bekommt genau den Partiturscope, unabhängig von einer anderen Arrangement-Auswahl. Ausdrücklich „markierte Noten“ bewahrt Vorrang vor einem gleichzeitig genannten Partiturbezug. Fortsetzung mit ausdrücklichem Partiturbezug nutzt die im Editor geführten Items und ihre Spuren.
- `Zeige die Partitur` und vorhandener Menüpunkt `Notenansicht vorbereiten`: arbeitet mit dem bestehenden nativen REAPER-MIDI-Editor; wenn nötig nur aus zuvor markierten MIDI-Items mittels REAPER-Aktion `40153` öffnen. Das separate kompakte Vier-Takte-/Schlüssel-/Zoom-ReaScript wird **nur dann** über REAPERs dynamisch ermittelte MIDI-Aktions-ID aufgerufen, wenn es bereits in der MIDI-Aktionsliste registriert ist. Kein Duplikat des schwierigen SCORE-/Zoom-Codes; keine Media-Item-Selection-Änderung oder MIDI-Note/CC-Schreiboperation durch die Brücke. Wenn das Skript fehlt, meldet Composition Studio dies im bestehenden Gespräch. Ein Notationsmodus-Befehl wird nur nach bekannter Aktionsbezeichnung ausgelöst; sonst manuell über REAPER-Ansicht/Alt+4.
- Keine neue UI, keine Versionsnummer, keine Änderung an den separaten Notation-Skripten und keine automatische Ansicht-Umstellung nach jeder KI-Übernahme, damit der bearbeitete Ausschnitt nicht ungewollt springt.

**Objektive Prüfung:** [GitHub Actions Run 41609149240](https://github.com/wibem1/Composition-Studio/actions/runs/41609149240) und [Run 41609149276](https://github.com/wibem1/Composition-Studio/actions/runs/41609149276) beide `success`. Lua-5.4-Syntax des gesamten `Composition Studio.lua` sowie Tests **echter Produktionsfunktionen** für den neuen Partitur-Scope (zwei MIDI-Spuren, nicht editierbare Referenzspur, muted/unmuted, 2500-Noten-Grenze, read-only, keine Änderung der Media-Item-Auswahl), natives Öffnen und Schalten von MIDI-Aktionen inklusive fehlendem Shortcut. Bestehende Tests für REAPER-Einzelnotenauswahl, KI-Patch, Transposition, Undo und Quellschutz sind unverändert grün. **Keine reale REAPER-Notationsansicht, keine Live-KI-Analyse oder -Komposition nachgewiesen.** Keine Produktionsfreigabe.

**Einziger nächster Schritt:** Mit gesicherter REAPER-Projektkopie zwei MIDI-Instrumentalspuren sichtbar machen, Notationsskript als MIDI-Aktion registrieren, in laufendem Composition Studio `Zeige die Partitur` ausführen; prüfen, ob beide Items sichtbar sind; danach `Analysiere die sichtbare Partitur` und `Ergänze eine neue Cellostimme zur Partitur` kontrolliert testen. Ein Ausbleiben der Ansicht oder falsche Auswahl ist ein REAPER-spezifischer Diagnosebefund, kein Grund für ungeprüftes Herumprobieren. Falls die Aktion zweimal nicht funktioniert, Aktions-ID/Editor-Fokus/Contents-Einstellungen prüfen.

**Detailliertes Design, Nachweise und Grenzen:** [docs/SCORE-WORKSPACE-INTEGRATION-2026-11-03.md](docs/SCORE-WORKSPACE-INTEGRATION-2026-11-03.md).

## 03.11.2026 – Anwenderfreigabe: Composition Studio 1.1.7 über bestehende Updatefunktion

**Ausdrückliche Nutzerentscheidung:** Trotz noch ausstehender grafischer REAPER-Praxistests soll die neue Notenauswahl-Integration über **Studio-Menü → Update** bereitstehen. Diese Freigabe wird klar als **Testfreigabe** bezeichnet, nicht als nachgewiesen stabile Produktionsversion. Vor Umsetzung wurden die globalen Entwicklungsstandards und das Repo-`AGENTS.md`, `PROJECT_STATE.md`, aktueller Quellcode, README und bestehender Updatecode von GitHub eingelesen.

**Veröffentlichungsweg:** Der reguläre Updater bezieht `Composition Studio.lua` aus `wibem1/Composition-Studio/main` per `UPDATE_URL`. Seine `version_is_newer`-Prüfung akzeptiert `1.1.7` als neuer als `1.1.6`. Im Quellcode des PR #8 wurden Header `-- @version` und `local VERSION` einheitlich auf **1.1.7** gesetzt. Keine Änderung der Updater-Routine, Konfiguration oder Datenmigration; ihre bestehende Sicherungsfunktion bleibt erhalten. Nach abgeschlossener CI-Prüfung erfolgt Merge von [PR #8](https://github.com/wibem1/Composition-Studio/pull/8) nach `main`; erst dieser Schritt macht den neuen Stand für die reguläre Updatefunktion verfügbar.

**Funktionsumfang:** Markierte MIDI-Noten mehrerer editierbarer Takes als Analyse-/KI-Auftragskontext, gesicherte Transposition mit Benutzerbestätigung und Undo, eingeschränkte direkte KI-Überarbeitung **nur von Tonhöhe und Velocity** mit exakter Notenreferenzierung, Kollisions-/Originalprüfung sowie separate Varianten bzw. neue Spuren aus bestehendem Kompositionspfad. Keine neuen Oberflächen oder Änderung an `Notation Studio.lua`.

**Grenzen:** Echte REAPER-Notationsoberfläche, Fokuswechsel und Live-KI-Integration weiterhin nicht praktisch bestätigt. Ersttest ausschließlich mit gesicherter REAPER-Projektkopie und wenigen markierten Noten. Keine Behauptung einer vollumfänglich geprüften stabilen Version.

## 03.11.2026 – Eingeschränkte direkte KI-Überarbeitung markierter Noten implementiert (Draft-PR #8)

**Anlass:** Auf Nutzerauftrag „weiter“ nach dem dokumentierten Auswahl-/Transpositions-Prototyp. Verbindliche globale `DEVELOPMENT_STANDARDS.md` und `AGENTS.md`, projektspezifische `AGENTS.md`/`PROJECT_STATE.md`, aktuelle Produktionsdatei und zugehörige Tests erneut aus GitHub eingelesen.

**Neue Funktion – Testkandidat, kein Release:** Auf `feat/notation-selection-integration-20261103` verarbeitet das **bestehende** Composition Studio ausdrücklich markierte MIDI-Noten mit einem gesonderten `notation_patch`-KI-Auftrag: „Verbessere die markierten Noten“/„Variiere die markierten Noten“. Die KI muss eine `CSNOTE|ITEM_GUID|NOTE_INDEX|PITCH|VELOCITY`-Zeile **pro** markierter Note zurückgeben. Als sicherer erster Schritt sind ausschließlich **Tonhöhe und Anschlagstärke** bearbeitbar. Kein eigenes Fenster, kein MIDI-Renderer, keine Neuanlage von Spuren für diesen Modus. Rhythmus-/Längenänderungen, Einfügen/Löschen werden im direkten Editiermodus ausdrücklich zurückgewiesen, nicht still ignoriert.

**Technische Sicherung:** Das schon vorhandene Workflow-Verfahren speichert den KI-Vorschlag und verlangt explizit `Änderungen anwenden`. Bei Freigabe werden gesamter `source_guard`, Source-GUIDs und jede einzelne Note anhand PPQ-Start/Ende, Kanal, Quelltonhöhe/Velocity, Quellindex erneut geprüft. Vollständigkeits-/Eindeutigkeitsprüfung der KI-Notenzeilen, Wertebereich und neu entstehende Überlappungen von gleicher Tonhöhe im selben Kanal. Fehler -> **keine** Teilübernahme; nur `MIDI_SetNote` für die ursprünglich markierten Noten, Sort pro Take, Undo-Block, keine CC/anderen Noten/Timingänderungen. Bestehende Funktionen Analyse, Fortsetzung, separate Varianten bleiben unangetastet.

**Nachweis:** [GitHub Actions Run 41594595244](https://github.com/wibem1/Composition-Studio/actions/runs/41594595244), `success`: volle Lua-5.4-Syntaxprüfung und durchgehende Offline-Mock-Regressionsprüfung des tatsächlichen Produktionscodes; zwei editierbare Takes, exakte Selektion, unmarkierte/gemutete Noten, ein-zu-eins-KI-Antworten, Ablehnung unvollständiger, doppelter, fremder, ungültiger, kollidierender und veralteter Vorschläge, Undo. **Echter REAPER-Test und echter KI-Provider-Test stehen weiterhin aus**, nicht als funktionsfähig im Musikeralltag freigeben. `main` bleibt bei Composition Studio v1.1.6; Draft-PR #8 bleibt Draft. Ausführliches Audit aktualisiert: [docs/COMPOSITION-STUDIO-NOTATION-INTEGRATION-AUDIT-2026-11-03.md](docs/COMPOSITION-STUDIO-NOTATION-INTEGRATION-AUDIT-2026-11-03.md).

**Nächster einzelner Schritt:** In **einer** gesicherten REAPER-Projektkopie mit dem Testscript aus Draft-PR #8 eine gebündelte Echtprüfung: Noten in zwei editierbaren Spuren markieren, Analyse der Selektion prüfen, danach `Transponiere die markierten Noten um 2 Halbtöne` per `Änderungen anwenden` freigeben und Undo kontrollieren; erst dann **ein** expliziter KI-Notenverbesserungsauftrag mit anschließendem Undo. Die Zahl manueller Tests klein halten; bei zweimaliger Fehlfunktion Ursache isolieren statt weitere Versionen zu entwickeln.

## 03.11.2026 – Composition Studio: native Notenauswahl und kontrollierte Einzelnoten-Transposition, Draft-PR #8

**Auftrag:** Vor Entwicklung vollständigen Stand von `Composition Studio.lua` (v1.1.6, `main`) anhand von GitHub statt Chat-Erinnerung beurteilen, anschließend die Notenauswahl aus REAPERs internem Noteneditor an das bestehende Composition-Studio-System anschließen – keine neue Oberfläche. Globale Entwicklungsstandards, `AGENTS.md`, `PROJECT_STATE.md`, README, Quellcode und frühere Notation-Audits gelesen.

**Audit:** [docs/COMPOSITION-STUDIO-NOTATION-INTEGRATION-AUDIT-2026-11-03.md](docs/COMPOSITION-STUDIO-NOTATION-INTEGRATION-AUDIT-2026-11-03.md) beschreibt belegten Funktionsumfang und Grenzen. Bisher kann der Hauptcode ausgewählte Arrangement-MIDI-Items/Tracks lesen, KI-Analyse/Komposition/Fortsetzung auslösen, neue MIDI-Spuren/Items erzeugen, Whole-Item-Transposition durchführen, Vorschläge persistieren und bei Freigabe übernehmen, mit Projekt-Originalprüfung und Undo. **Fehlend:** direkte Einzelnotenauswahl als Auftragsscope und sichere In-place KI-Teilüberarbeitung. Monolithischer Lua-Bestand mit gekoppelten UI-/KI-/MIDI-/Datei-Pfaden, nicht umfassend in echter REAPER-Engine getestet; daher kein belegtes Stabilitäts-Gesamturteil „produktionsreif“.

**Implementiert** auf neuem Branch `feat/notation-selection-integration-20261103`, [Draft-PR #8](https://github.com/wibem1/Composition-Studio/pull/8), **nicht auf main**: REAPER-`MIDIEditor_EnumTakes(...,true)` und `MIDI_EnumSelNotes` lesen einzelne **markierte editierbare MIDI-Noten** mehrerer Spuren; Instrument-/Item-GUID, Note-Index, PPQ, Kanal, Tonhöhe, Velocity werden referenziert. Gewählte Noten haben Vorrang vor Arrangement-Item-Auswahl für Analyse, KI-Varianten und Kontext; bei fehlender markierter Note erfolgt sichere Rückmeldung. Snapshot des Scopes plus `workflow_guard` wird bei Auftragseingabe eingefroren. Mit dem MIDI-Editor-Fokuswechsel umgehen: zuletzt fokussierten Editor während des bestehenden Deferred-UI-Loops merken, Handle durch `MIDIEditor_GetTake` und `ValidatePtr2` prüfen; kein weiteres Fenster oder Plugin. Keine unkontrollierten Whole-Item-`ACTION` bei Notenselektion, kein `CS|target`/`CS|track` im KI-Varianten-Anwenden.

**Neue echte Änderung mit Bestätigung:** Textauftrag z.B. `Transponiere die markierten Noten um 2 Halbtöne` erzeugt lokal und ohne KI-Gebühren einen gespeicherten Vorschlag; `Änderungen anwenden` validiert vorab Ursprungsprojektdaten und alle gespeicherten Note-Identitäten/Pitches sowie MIDI-Grenzen, schreibt mit `MIDI_SetNote` nur die betreffenden Noten in einem Undo-Block, sonst keine Änderung. Für freie KI-Änderungen des selektierten Ausschnitts gibt es bislang **nur separate Varianten/zusätzliche Spuren**; kein direktes „Ersetzen der markierten Noten durch beliebige neue KI-Noten“ im Original-Item. `Notation Studio.lua` und Draft-PR #7 (One-Shot-Notation) sind nicht verändert worden.

**Objektiver Nachweis:** [GitHub Actions Run 41593334412](https://github.com/wibem1/Composition-Studio/actions/runs/41593334412) `success`: volle Lua-5.4-Syntax von `Composition Studio.lua` und neuer Testdatei, simulierte Ausführung **der realen Produktionsfunktionen** mit zwei editierbaren Takes, markierten/unmarkierten und stummgeschalteten MIDI-Noten, nativer Selektionsevent-Enumeration, Fokusverlust/invalidiertem Editor, transponierten Einzelnoten, unberührten anderen Noten, Undo, veralteten Quellreferenzen und Pitch-Grenzen. **Kein** echter REAPER-/KI-End-to-End-Praxistest und **kein** produktiver Release; v1.1.6 bleibt erhalten.

**Nächster einzelner Schritt:** Ein einziger gebündelter REAPER-Praxistest an Projektkopie: in mehrspuriger Notenansicht konkrete Noten markieren, Composition Studio-Aktion `Analysiere die markierten Noten` verwenden; zusätzlich eine Halbtontransposition vorgeschlagen/mit explizitem `Änderungen anwenden` genehmigen und prüfen, dass unmarkierte Noten unverändert bleiben und Undo funktioniert. Danach über gezielte in-place KI-Teilüberarbeitung entscheiden. Bei zwei echten Fehlversuchen zunächst Ursache ermitteln statt weitere Experimente. Kein Merge oder Versionssprung ohne Praxisbestätigung.

## 02.11.2026 – Vollständige statische Bestandsaufnahme Notation Studio v0.1.24

**Nutzerentscheidung:** Das vorhandene Native-REAPER-Notation-/Notation-Studio-Skript wird **weiterentwickelt, nicht ersetzt**. Das Grundkonzept der direkt mit dem REAPER-MIDI-Noteneditor verbundenen ReaImGui-Palette inklusive KI-Anbindung bleibt erhalten. Der Nutzer berichtet, dass `Lesbarkeit verbessern` die Lesbarkeit verschlechtert.

**Quellprüfung:** Aktuelle Datei `Notation Studio.lua` v0.1.24 auf `main`, 729 Zeilen, 38 lokale Funktionsdefinitionen, Blob `48274e5767c8d756543bf7fa3a0b9108b639a272`. Vollständiger Bericht: [docs/NOTATION-STUDIO-0.1.24-CODE-AUDIT-2026-11-02.md](docs/NOTATION-STUDIO-0.1.24-CODE-AUDIT-2026-11-02.md). Quellcode, bestehende Notationsberichte und Anforderungen geprüft, keine neue REAPER-Laufzeitprüfung.

**Kernbefunde:** `cleanup_notation()` ist eine unkontrollierte Kombination von neun Einstellungen/Zoom-/Schlüsselmaßnahmen ohne musikalische Analyse, sichere Rücknahme oder garantierte Wirkung. Zusätzlich: unscharfe Aktionsauswahl, fehlende Behandlung unbekannter Toggle-Zustände, undokumentiertes `SCORE`-Chunk-Schreiben, problematische ImGui-Begin/End-Paarung, veralteter MIDI-Editor-Zeiger, nur heuristische Zoom-/Instrumentenwahl. KI sendet ausgewählte Noten an Anbieter und zeigt Text, **ändert keine Noten**; Provider-/Modellwahl in dieser Palette fehlt, Artikulation/Dynamik/SWAM-Gruppen sind nur Platzhalter. Update-/KI-Transporte benötigen robuste Plattform-, Fehler- und Sicherheitsbehandlung. Im Code werden keine direkten Note-on/off-Schreibfunktionen aufgerufen; unerkannte native REAPER-Aktionen sind trotzdem nicht automatisch sicher.

**Evidenzgrenze:** Alle neuen Ergebnisse sind statisch geprüft, nicht in der laufenden REAPER-Anwendung getestet. Keine neue Skriptversion, keine Programmänderung, kein kostenpflichtiger KI-Aufruf, keine GitHub Actions. `main`-Quellcode v0.1.24 bleibt unverändert.

**Nächster EINZELNER Entwicklungsschritt:** Lesbarkeitsfunktion isoliert entschärfen und mittels Mock-/Regressionstests absichern: sichere Action-Auflösung/Toggle-Behandlung, keine automatische `SCORE`-Chunk-Mutation, kein mehrfacher Zwangszoom, stabile ImGui-Begin/End-Paarung und gültigen Editorhandle beachten; danach **ein** gezielter Vorher-/Nachher-Praxistest (ggf. eine fokussierte Nachprüfung) ohne MIDI-Event-Änderungen. Umsetzung erst auf separatem Branch, v0.1.24 als unveränderte Referenz.

## 02.11.2026 – Schnittstellenprüfung: Welche Notationsanweisungen kann REAPER wirklich umsetzen?

**Anlass:** Der Nutzer weist zutreffend darauf hin, dass vor einer musikalischen Vorinterpretation zunächst genau geklärt sein muss, welche **Steuerungsmöglichkeiten und -grenzen** REAPERs interne Notationsengine hat.

**Neu erstellt:** [docs/REAPER-NOTATION-STEUERBARKEIT-2026-11-02.md](docs/REAPER-NOTATION-STEUERBARKEIT-2026-11-02.md). Quellgrundlage: REAPER User Guide v7.84 Kap. 14.5–14.9, offizielle ReaScript-API aus REAPER v7.83, ReaTeam/juliansader-Skripte, eigener `Notation Studio.lua` v0.1.24.

**Technisch abgesicherte Erkenntnisse:**
- **GUI-seitig belegbar:** Displayquantisierung und Mindestnotenlänge pro Track / Projekt, Default- und Wechsel-Schlüssel, High-/Low-Stimmen, Beaming / Tie-Minimierung, auto triplet, proportional spacing, MIDI-Trackliste und mehrspurig continuous layout.
- **ReaScript-seitig belegt:** Aufruf von MIDI-Editor-Aktionen, Steuerung der Editor-Horizontal-Skalierung (`pixels_per_timebase_unit`), Zugriff auf Takes/Tracks/MIDI-Events und Notationsmetadaten Typ 15, z. B. individuelles `disp_len` (als Offset zur MIDI-Länge), gespeicherte `staff`-/`voice`-Metadaten. **Keine** in `MIDIEditor_SetSetting_int` dokumentierte direkte pro-Track-Quantisierung/Schlüssel-Setter; native Aktionen/Chunk-Hacks sind nicht gleich verifizierte dauerhafte Steuerbarkeit.
- **Nicht direkt steuerbar:** Erzeugte grafische Pausen einzeln entfernen, horizontalen Engraving-/Kollisionsalgorithmus mit beliebigen X-Werten ersetzen, beliebige Mehrspur-Systemumbrüche durchsetzen; daher kein blindes Versprechen für Ziele 1/2.
- **Neue wichtige Sicherheitseinschränkung:** Manuell angelegte/edierte Tuplets können laut Handbuch echte MIDI-Note-On-/Note-Off-Positionen verändern! Nur automatische Anzeigeerkennung für unverändertes MIDI zulassen, ohne ausdrückliche Zustimmung zum echten Edit.
- **Eigene bekannte Problemstellen:** `cleanup_notation()` benutzt unscharfe Action-Textsuche, unterscheidet unbekannte Toggle-Zustände teilweise nicht, schreibt `SCORE` über undokumentierten Track-Chunk und beeinflusst keine internen Glyph-/Abstandsberechnungen.

**Entscheidung:** Die Notations-Vorinterpretation ist **bedingt technisch plausibel**, nicht bewiesen. Vorerst Dokumentation statt neuer Code; bei Umsetzung höchstens ein gebündelter kontrollierter REAPER-Praxistest der acht Takte (plus höchstens eine Nachprüfung); keine Serie manueller Experimente.


## 02.11.2026 – Kontrollierte 8-Takt-Referenz-MIDI erzeugt und offline geprueft

**Ausloeser:** Nutzer schlaegt statt zufaellig gewaehlter Musik eine gezielt aufgebaute Test-MIDI-Datei vor, um die vier Kriterien ohne lange Testserie objektiv zu pruefen.

**Konkretes Artefakt (Chat):** `REAPER_Notation_Gezielter_Machbarkeitstest_8_Takte.mid`, MIDI SMF Type 1, PPQ 960, g-Moll, 4/4, 96 BPM, 8 Takte, 1451 Byte, SHA-256 `f55ec9c9f2d8a18174959ef7acdfcb4e703a9fe69c657d5d0bf2d49de638fbbf`, 3 Instrumentalspuren mit 117 Noten: Violine (62, G-Schluessel), Bratsche (36, Alt-C-Schluessel), Violoncello (19, F-Schluessel), plus eine Metaspur. Dazu wurden `REAPER_Notation_Testanleitung.txt` und `REAPER_Notation_Testreferenz.json` erstellt; ein ZIP-Gesamtpaket `REAPER_Notation_Machbarkeitstest_Komplettpaket.zip` liegt ebenfalls im Chat.

**Testfaelle:** Takte 1–2 exakt gerasterte Kontrolle; 3–4 **exakt dieselben Onsets/Tonhoehen**, aber MIDI-Note-offs um 1–55 Ticks frueher (bewusst kunstliche Minipausen); 5–6 echte Achtel-/Sechzehntel-/Viertelpausen, die **nicht** entfernt werden duerfen; 7 exakt 320-Tick-Achteltriolen und leicht humanisierte Viola-Onsets; 8 echte Polyphonie in Violine/Bratsche. Bewusst ein *einziger* 8-Takt-Datensatz fuer alle vier Ziele.

**Nachweise:** Die erzeugte MIDI-Datei wurde unmittelbar mit einem getrennten mido-Datei-Parser wieder eingelesen; alle 117 Noten, ihre Start-/Endzeiten, Tonhoehen, Anschlagsstaerken und die spezifischen 1–55-Tick-Luecken, 320-Tick-Triolen und ueberlappenden Stimmen wurden gegen die vorgabeseitig gebildete Goldstandard-Referenz geprueft. Ebenso wurde ZIP-Integritaet/Dateigleichheit geprueft. **Dies belegt nur MIDI-Dateistruktur und Testfaelle, keinen REAPER-Grafiktest und noch keine Verbesserung.** Standard-MIDI speichert Schluessel nicht verbindlich; Zuordnung muss im nativen REAPER-Editor erfolgen.

**GitHub-Dokumentation:** [tests/fixtures/reaper-notation/README.md](tests/fixtures/reaper-notation/README.md) enthaelt Kurzspezifikation, Sollbedingungen, Pruefstatus und SHA. Die MIDI-Binaerdatei/JSON sind weiterhin **nur Chat-Artefakte**, nicht ins Repo hochgeladen. **Keine Veraenderung an Notation Studio 0.1.24, keine neue App-Version, kein Nutzer-Praxistest.**

**Naechster Schritt:** Die vier eigentlichen Darstellungsalgorithmen/Notationsmetadaten gegen diese kontrollierten Faelle offline absichern und erst danach **einen** gebuendelten REAPER-7.83-Praxistest fuer die native Notation organisieren. Keine neue Testserie.


## 02.11.2026 – Verbindliche Testdisziplin: Keine Testserien beim Nutzer

**Nutzerentscheidung:** Zur Ermittlung der REAPER-Notationsmachbarkeit und zu einer eventuellen kleinen Implementierung darf kein Prozess mit Dutzenden manuellen Versuchen und immer neuen Testpaketen entstehen. Der Assistent organisiert Quellenanalyse, präzise Hypothesen und sichere automatisierte Offline-Pruefungen; der Nutzer soll nur fuer die wenigen unvermeidbaren Beobachtungen der **echten REAPER-Notationsoberflaeche** einbezogen werden.

**Vorgehensweise ohne neue Entwicklungsfreigabe:**
1. **Vollstaendige Vorarbeit vor einem Praxistest:** Dokumentierte ReaScript-Metadaten (`disp_len`, `voice`, `staff`), gebundene Anzeigeaktionen und konkrete Auswirkung auf einen klein gewaehlten Problemfall abgleichen. Proprietäre Implementierungsdetails von REAPER-Notator nicht kopieren; sein öffentlich beschriebenes Funktionsprinzip darf nur als Ausgangspunkt fuer eine unabhängige Architektur dienen.
2. **Offline-Checks selbst:** An vorhandener Test-MIDI mit Fallbeispielen für Tiny-Gaps, echte Pausen, Polyphonie, Triolen und Instrumentenzuordnung Verhaltensmodell/Regeln pruefen. Statische Lua-Prüfung, deterministische Unit-/Mocktests, Beweis dass Note-on/-off, Velocity, CC und Tempo unberührt bleiben. Diese Tests beweisen **nicht** die reale grafische Wirkung des eingebauten REAPER-Editors.
3. **Höchstens ein gebündelter erster Nutzer-Praxistest:** Ein vorbereitetes, unverändertes/gesichertes REAPER-Projekt und ein kurzer konkreter Vorher-/Nachhervergleich im nativen Notationseditor mit den vier Qualitaetsmerkmalen. Bei Bedarf nur **eine weitere gezielte Nachprüfung** fuer eine klar benannte Ungewissheit; keine offene Folge neuer Testversionen. Laufzeit-/Plattformtests können nicht allein aus Lua-Mocks als nachgewiesen bezeichnet werden.
4. **Stopregel:** Nach spätestens zwei gezielten fehlgeschlagenen realen Versuchen keine neue Paketserie; technische Grenzen anerkennen und vorhandene Alternativen empfehlen bzw. REAPER-API-Grenze dokumentieren. `main` und der letzte bestaetigte Stand bleiben unangetastet, bis Tests gelingen.

**Status:** Nur Prozess-/Qualitaetsentscheidung dokumentiert, keine Softwareaenderung, keine neue Version, kein REAPER-Echttest. Entwicklungsrichtung weiterhin: musikalische Analyse -> native REAPER-Notationseigenschaften, nie eigenes Notenfenster.


## 02.11.2026 – Sieben ReaTeam-Notationsskripte vollständig quellengeprueft, Wiederverwendungskonzept

**Benutzerauftrag:** Zunaechst recherchieren und eine belastbare Uebersicht erstellen, **welche Teile welcher bereits existierenden Entwicklungen** unsere vier Ziele im nativen REAPER-Noteneditor unterstuetzen und wo konkrete Modifikationen erforderlich waeren. **Keine neue Testversion und keine Softwareprogrammierung.**

**Neuer Recherchebericht:** [docs/REAPER-NATIVE-NOTATION-REUSE-AUDIT-2026-11-02.md](docs/REAPER-NATIVE-NOTATION-REUSE-AUDIT-2026-11-02.md), anhand der **Quelltexte aller sieben** `js_Notation`-Skripte unter `ReaTeam/ReaScripts/MIDI Editor/` inkl. Git-Blob-SHAs, REAPER-Handbuch 7.84 und `Notation Studio.lua` 0.1.24. Einzelne Skripte gelten nicht als nachweislich an der Nutzer-Orgel getestet.

**Prioritaeten:**
- **A / zentral:** `Set displayed length ... custom value` (Notationsmetadata `disp_len` als Delta gegen originale MIDI-Laenge, Reset vorhanden); `Select all notes that have customized display lengths or positions` (Audit von `disp_len`, `disp_pos`).
- **A/B / relevant:** `Set beaming ... custom rhythm` (manuelle rhythmische Balkengruppen, aktuelle Selection zurueckstellen und Takt-/Stimmenkontext beachten).
- **B / Diagnose:** `Select notes by notation keywords` (vorhandene Staff-/Voice-Metadaten, keine eigene Stimmtrennung).
- **C / redundant bzw. eingeschraenkt:** `Select notes by user-supplied notation text` (weitgehend alternative Variante, nutzt aeltere Take-Ermittlung); `Set display length ... double + staccato` und `... quadruple + staccatissimo` (fuer musikalisch echte kurze Artikulation, nicht fuer pauschale Orgel-Legato-Mikroluecken; ueberschreiben vorhandene Artikulation).
- **Keines der sieben** ersetzt REAPERs horizontalen Engravingalgorithmus oder erzeugt automatisch Instrumentenzeilen; hier sind nur native REAPER-Funktionen/Track-Profile relevant.
- Drei getrennte nutzbare Ansatzgebiete: native Darstellungsprofile, punktuelle `disp_len`-Korrektur mit Audit, optionale Beaming-Gliederung; dazu native Track-/Clef-Zuordnung. Der **fehlende, riskante Baustein** waere musikalische Erkennung unnoetiger Kurzpausen je Stimme.
- **Lizenzvorsicht:** Der gepruefte Upstream `ReaTeam/ReaScripts`-Root enthaelt keine globale LICENSE-Datei, in den sieben Script-Headern keine explizite Lizenz. Vor Quellcode-Copying/Weiterverteilung Rechte klaeren; unabhängige ReaPack-Installation oder eigene Implementierung nur anhand dokumentierter ReaScript-APIs als Zwischenweg.

**Urteil:** Begrenzte Verbesserung des eingebauten Editors ist plausibel, **nicht bewiesen fuer alle vier Ziele zusammen**. Der bestehende Problemfall muss mit einem einzigen reversiblen `disp_len`-Eingriff die Wirkung im **echten** REAPER nachweisen, bevor automatisierte Pausenbearbeitung sinnvoll ist. Kein neues Fenster, kein Notator-Nachbau. Projektcode, Nutzer-MIDI und aktive App unveraendert; nur Dokumentation geaendert.


## 02.11.2026 – Machbarkeitsbewertung: Vier REAPER-native Notationsziele NICHT bereits erreicht

**Nutzerfeedback:** Die fruehere Schaltflaeche `Lesbarkeit verbessern` und unsere ersten Konfigurationsversuche haben Notenabstaende, Minipausen, Darstellung und Instrumentenzeilen **nicht gemeinsam auf ein arbeitsfaehiges Niveau** gebracht. Das ist als negatives reales Ergebnis zu respektieren. Keine erneute Schleife der bekannten Sammelaktion.

**Quellen:** Aktuelles offizielles REAPER-Handbuch v7.84 (Nov. 2026) als HTML https://dlx.reaper.fm/userguide/html/, Kapitel 14.5–14.7, aktueller `Notation Studio.lua` v0.1.24 auf main sowie bestehendes ReaTeam-/juliansader-Skript `js_Notation - Set displayed length of selected notes to custom value.lua` auf https://github.com/ReaTeam/ReaScripts/blob/master/MIDI%20Editor/js_Notation%20-%20Set%20displayed%20length%20of%20selected%20notes%20to%20custom%20value.lua.

**Einzelurteil:**
1. Notenabstaende: bedingt machbar durch REAPER `Proportional (musical) note spacing` und Zoom; keine bekannte ReaScript-Steuerung des internen Kollision-/Engravingalgorithmus, Erfolg bei dichter Mehrstimmigkeit offen.
2. Minipausen: **groesstes technisches Risiko**. Display quantization/minimum note length ist KEIN allgemeines musikalisch intelligentes Pausenkorrekturwerkzeug. Gezielte visuelle Notenlaengen-Aenderungen per `NOTE ... disp_len` sind durch existierendes ReaTeam-Skript real belegt und reversibel. Nur optische Darstellung, aber Metadaten im MIDI-Take werden geaendert; unveraenderte Note-on/-off-Ereignisse/Wiedergabe sind Bedingung. Bei mehreren Stimmen muss vorher die musikalische Zugehoerigkeit der kurzen Luecke klar sein.
3. Displayquantisierung: REAPER nativ und je Track vorhanden; MIDI-Performance bleibt bei reiner Anzeigequantisierung unveraendert. Technisch machbar, richtige Rasterwahl bei Triolen/kurzen Noten individuell.
4. Separate Notenzeilen und Schluessel: REAPER kann mehrere MIDI-Tracks mit je eigenem `Default clef` darstellen. Wichtige Grenze: Bei mehr als einem sichtbaren Track erfolgt nur horizontale kontinuierliche Ansicht, keine mehrzeilige Satzseite.

**Entscheidung:** Einfache und maessig polyphone Arbeitsnotation erscheint technisch plausibel, aber weder fuer dichte Orgelpolyphonie noch fuer alle vier Anforderungen gleichzeitig bisher nachgewiesen. Keine neue Version/keine neue App/kein weiterer Renderer. **Einzig sinnvoller naechster Test:** einmaliger enger Wirkungsnachweis der bestehenden `disp_len`-Funktion an einer problematischen Kurzpausenstelle der echten REAPER-Notation, mit Vorher/Nachher-Bild und identischen Note-on/-off-Ereignissen, reversibel und auf Kopie. Gegebenenfalls danach die dreispurige Ansicht gegenpruefen. Scheitert dies, ausdruecklich No-Go fuer weitere Eigenautomatik ohne neue REAPER-Schnittstelle und Nutzung bereits fertiger Alternativen erwägen.

**Ausfuehrlichere technische Einordnung:** `NOTATION-MODULE.md`, `Technische Machbarkeit der vier Ziele – 02.11.2026`. Stand ausschliesslich Quell-/Handbuchanalyse, KEIN neuer realer Nutzer-Praxistest.


## 02.11.2026 – Vier konkrete Qualitätskriterien vom Nutzer festgelegt

**Verbindlicher Schwerpunkt:** (1) Optimierung musikalischer Notenabstände, (2) Beseitigung **unsinniger** Minipausen bei Erhalt echter Pausen, (3) reine Displayquantisierung unabhängig von MIDI, (4) separate Notensysteme/Notenzeilen mit zum Instrument passenden Schlüsseln. Konkretisiert im dauerhaften `NOTATION-MODULE.md` unter `Vier verbindliche Qualitätsanforderungen – 02.11.2026`.

**Machbarkeitsbelege aus REAPER-Handbuch:** Proportional musical note spacing; Display quantization + Minimum note length getrennt von MIDI; mehrere sichtbare MIDI-Tracks als getrennte Notenzeilen; `Default clef` je Track/Staff. Mehrere gleichzeitig sichtbare Tracks erzwingen eine kontinuierliche links-rechts Notationsansicht; mehrzeilige Seitenansicht gilt nur beim einzelnen Track. Das ist eine reale Layoutgrenze, die wir mit dem Nutzer abgleichen muessen. Bereits vorhandenes `Notation Studio.lua` v0.1.24 bietet mehrere Aktionen, nicht jedoch einen verifizierten automatischen 4-Punkte-Modus.

**Erster Test:** Native REAPER-Notation der Orgelphantasie mit getrennten sichtbar geschalteten Spuren Manual I/II und Pedal, geeigneten Schlüsseln, proportionalem musikalischem Spacing und **nur** einer vorsichtigen Displayquantisierungs-Testeinstellung (z.B. 1/16, Mindestnotenlänge 1/32). Bildvergleich derselben Takte mit Originalansicht. Keine MIDI-Event-Bearbeitung, keine neue Version, kein eigener Renderer, kein Start von CI- oder API-Tests. Entscheidung erst nach sichtbarer REAPER-Praxis.


## 02.11.2026 – Erste Bestandsaufnahme REAPER-nativer Notationsfunktionen (ohne neuen Code)

**Nutzerziel bestaetigt:** Herausfinden, wie viel sich aus dem **vorhandenen REAPER-Noteneditor** als tatsaechlich lesbare Arbeitsnotation herausholen laesst. Vor Eigenentwicklung und weiteren Releases steht ein begrenzter A/B-Vergleich.

**Quellen:** REAPER User Guide Notation Editor Kapitel 14.5–14.8 (Cockos, https://www.reaper.fm/userguide.php; untersuchte Anleitung u.a. v7.40/v7.50), aktuelles Repository `Notation Studio.lua` v0.1.24 (main, Blob `48274e5767c8d756543bf7fa3a0b9108b639a272`).

**Native REAPER-Funktionen belegt:** proportional (musical) note spacing; Anzeigequantisierung (1/8, 1/16, 1/32, 1/64); Mindestnotenlaenge der Anzeige getrennt vom MIDI-Timing; automatische Erkennung von Triolen, automatische Stimmenzuordnung ueberlappender Noten, Optionen zur Minimierung von Bindungen und rhythmischer Balkensetzung; zoombare/mehrzeilige Darstellung und gezielte Notations-Eigenschaften. Reine Anzeigequantisierung/Mindestlaenge beeinflussen MIDI-Tonereignisse laut REAPER-Handbuch nicht.

**Kritischer Codebefund:** `Notation Studio.lua` besitzt den Button `Lesbarkeit verbessern`, dessen Funktion `cleanup_notation()` bereits ein Paket aus Anzeigeaktionen, Triolenerkennung, automatischer Voice-Umschaltung, Skalierung und Schluesselzuordnung ausfuehrt. **Nicht unkritisch einsetzen**: `set_default_clef_chunk()` ruft `GetTrackStateChunk` und `SetTrackStateChunk` auf, setzt bzw. ersetzt darin `SCORE`-Metadaten, also mehr als bloss den Zoom. Zudem aktiviert die Sammelfunktion ausnahmslos die Triolenerkennung und setzt die Mindestnotenlaenge 1/64, auch wenn das im konkreten Beispiel ggf. unerwuenschte winzige Notenreste sichtbar laesst. Der Button ist **nicht als harmloser A/B-Anzeigeschalter freigegeben**. Vermeide auch `Quantize MIDI notes`, `Correct overlapping notes` als Bearbeitung der eigentlichen Events.

**Empfohlene Testreihenfolge, klein und nachvollziehbar:** Die vorhandene REAPER-Orgelpartitur ist bereits als problematischer Lesbarkeitsfall im Nutzer-Screenshot dokumentiert. In Kopie des Projekts, **im nativen Noteneditor**, zuerst identischen 4-Takt-Ausschnitt anzeigen; dann `Proportional (musical) note spacing` EIN und Displayquantisierung 1/16, Mindestnotenlaenge probeweise 1/32 statt 1/64 vergleichen (nur wenn keine musikalischen 1/64-Noten vorliegen). Weitere aendernde Optionen wie automatische Stimme, Schluessel, Noten-Offsets erst nach diesem reinen Anzeigetest isoliert pruefen. Mit A/B-Bild und ggf. MIDI-Hash/Notenvergleich beurteilen. Nicht mit unserem experimentellen ReaImGui-Fenster verwechseln.

**Stand:** Dokumentations-/Code-Audit, KEIN Realtest dieser Einstellungskombination, keine neue Version, kein produktiver Code geaendert. Nächster Schritt ist genau **ein** A/B-Vergleich am echten REAPER-Notenbild; danach die konkrete darstellungsbedingte Engstelle priorisieren.


## 02.11.2026 – Verbindliche Prioritaet: Bestehenden REAPER-Noteneditor brauchbar machen (kein neuer Renderer)

**Entscheidung des Projektinhabers:** Zuerst klären, ob der bereits in REAPER 7.83 vorhandene Notationseditor mit vertretbarem Aufwand eine **hinreichend lesbare und korrigierbare Arbeitsnotation** liefern kann. Kein Nachbau von REAPER-Notator, kein monatelanges Eigenrendering, kein Anspruch an perfekte Druckpartitur. Ein erfolgreiches Ergebnis braucht nachvollziehbare Rhythmen und Stimmen, ausreichende Abstaende und unveraendertes MIDI.

**Korrektur bisheriger Entwicklungsrichtung:** Separater ReaImGui-Score-Preview `feat/notation-score-preview-20261101`/Draft PR #4 (v0.2.0–0.2.3-test) als Entwicklungsweg **angehalten/verworfener Ansatz**. Nach Nutzer-Screenshot war v0.2.2 zwar als eigenes Fenster unter Windows real sichtbar, aber noch kein brauchbarer Notensatz. Diese experimentellen Dateien werden nicht nach `main` uebernommen. GPL-Engraver-Audit `feat/notator-gpl-rhythm-audit-20261101`/Draft PR #3 bleibt isoliert; keine Entwicklungsverpflichtung, ihn zu einem Ersatzeditor umzubauen.

**Aktuelle Codebasis auf `main` (geprüft, nicht erneut unter Windows freigegeben):** `Notation Studio.lua` v0.1.24, Git-Blob `48274e5767c8d756543bf7fa3a0b9108b639a272`. Bereits implementiert sind REAPER-Aktionsaufrufe zur `Proportional (musical) note spacing`, Displayquantisierung 1/8–1/32, Zoom, Auswahl/Inhalt einpassen und `Lesbarkeit verbessern` inkl. Aktionen fuer Anzeige- und Mindestnotenlaengen. Das sind wichtige bestehende Ausgangspunkte, keine Garantie fuer die grafische Wirkung.

**Naechster einzelner Schritt:** Ein kurzer A/B-Machbarkeitstest auf denselben 2 exemplarischen Ausschnitten (eine Solo-/Melodiepassage, eine mehrstimmige Passage) **in REAPERs eigenem MIDI-Noteneditor**, mit geprueften Einstellungen fuer Darstellung/Abstand/Stimmen. Dokumentiere nur sichtbare Vorher-/Nachher-Verbesserung und unveraendertes MIDI. Danach Go/No-Go. **Keine neue Softwareversion, kein neues Testfenster** vor dieser sachlichen Entscheidung.

**Dauerhaftes Pflichtenheft und durch fruehere Architekturabschnitte nicht mehr aufgehobene Vorgabe:** `NOTATION-MODULE.md`, Abschnitt `Verbindliche Zielkorrektur – 02.11.2026`. Code oder bestehendes Benutzerprojekt wurde nicht veraendert.

Stand: 23.10.2026 · Übernahme des allgemeinen Entwicklungsstandards (Dokumentationsänderung)

## Projekt und belegter Dokumentationsstand
Kompositions-/Bearbeitungsebene in REAPER; README dokumentiert v1.1.6 vom 19.10.2026 als TEST CANDIDATE.
Diese Angaben basieren auf den verfügbaren Projektinformationen; bei dieser Umstellung wurden **keine** aktuellen End-to-End-Tests, Releases oder CI-Artefakte geprüft.

## Globale Regeln
https://github.com/wibem1/AI-Development-Standards/blob/main/DEVELOPMENT_STANDARDS.md

## Nächster Schritt
Vor erneuter Entwicklung Branch, letzten Commit, offene Aufgaben und reale Testnachweise ermitteln. Genau einen kleinen nachprüfbaren Arbeitsschritt auswählen. Bestätigte Testergebnisse mit Quelle/Version hier nachtragen. Bis dahin ist die aktuelle Gesamtfunktion **nicht neu verifiziert**.
