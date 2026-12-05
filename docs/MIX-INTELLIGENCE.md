# Mix Intelligence – Entwicklungsauftrag

Stand 05.12.2026: [eigenständige veröffentlichte Testversion 0.3.0-test2](https://github.com/wibem1/Composition-Studio/releases/tag/mix-intelligence-0.3.0-test2). Installation, Bedienung und Einsatzgrenzen stehen in der [Testversions-Anleitung](../experiments/mix-intelligence/README.md). Zielversion der bestehenden Roadmap: 1.10.0.

## Ziel
Automatische, reversible Verbesserung des Zusammenspiels echter Instrumentensignale in REAPER. Der Nutzer wählt alle Spuren des Mixes und startet die gemeinsame Optimierung. Spurschutz bleibt optional. Keine Änderung der MIDI-Komposition. Synthwave mit Ultra-Lead, Pad, Bass, Drums ist der erste musikalische Abnahmefall.

## Erstes Funktionspaket
- Ausgewählte tatsächlich hörbare, nicht doppelt gezählte Instrumentenspuren analysieren; Stereoenergie getrennt statt Mono-Summe. Post-FX und Fader-/Routing-Einfluss explizit unterscheiden. Sends, Folder, Mute/Solo, Automation, Mehrkanal und Fremdprojekte bei fehlender sicherer Unterstützung ausschließen und melden.
- Native JSFX-Messung, Lua-Koordination über projekt-/sitzungsgebundenen gmem-Slots mit Sequenzkennung, Frischeprüfung und synchroner Wiedergabezeit. Frequenzbänder und zeitgleiche Energie; Stille ausnehmen. Keine reine Durchschnittskurven-Optimierung.
- Native ReaEQ oder eigener begrenzter Korrektur-Effekt ausschließlich in nicht geschützten Spuren, konservative Absenkungen (maximal 3 dB je Band), keine Bass-/Lead-Entkernung. Spurpegel nur innerhalb enger Grenzen, keine vorhandenen FX-Parameter oder Automation überschreiben. Identität per GUID prüfen. Keine automatische Presetänderung.
- Originalzustand und A/B erhalten, Abbruch/Fehler rollen eigene Änderungen zurück; kein automatisches Speichern des Projekts. Wiederholung desselben Abschnitts, gleiche Startposition und Vorlauf; keine Entscheidung aus veralteten Messdaten. Lautheitsangepasster Vergleich, Headroom und Transienten schützen; bei unzuverlässiger Messung keine Korrektur. Maximal drei Versuche, beste akzeptable Variante behalten oder Original wiederherstellen.
- Lokal deterministischer Optimierer zuerst, keine API-Kosten. Später freie Klangziele über vorhandene Provider und kontrollierte Pluginsteuerung. Rechenlast messen und begrenzen.

## Wiederverwendung
Cockos JSFX und ReaEQ sind native Bausteine (https://www.reaper.fm/sdk/js/js.php). Saike MultiSpectralAnalyzer (https://github.com/JoepVanlier/JSFX) und Cockos Spectrum Analyzer als Vergleichskandidaten; noch keine Lizenz-/Quellprüfung und keine Codeübernahme. Vor Eigenimplementierung konkrete Schnittstellen und vorhandene Algorithmen prüfen.

## Abnahme
1. Synthetische Fälle: überlappende und getrennte Frequenzen, zeitlich alternierende Signale, Stille, gegenphasiges Stereo, ungleiche Pegel, geschützte Spur, fehlende Messwerte; keine Korrektur bei erwünschter/unklarer Überlagerung ohne Zielvorgabe.
2. Mocktests: Spurwechsel, Projektwechsel, veraltete Daten, Abbruch, Fehler, Undo, keine Änderung bestehender FX/MIDI. Native REAPER-Gegenprobe zwingend, keine Freigabe aus Mocktests allein.
3. Ein gebündelter Hörtest mit Synthwave: künstlich Überlagerungen von Pad und Lead sowie von Bass und Kick im Gesamtmix, Original und Korrektur lautheitsangepasst vergleichen. Verbesserung der Verständlichkeit ohne Verlust von Drive und Klangcharakter; Nutzer entscheidet. Keine objektive Garantie musikalischer Verbesserung.

## Nächster Schritt
Nach dem [bestandenen nativen REAPER-Test](https://github.com/wibem1/Composition-Studio/actions/runs/47545675038) den musikalischen A/B-Hörtest mit allen ausgewählten Spuren durchführen. Eine spätere Integration in Composition Studio hat eigene Abnahmekriterien.
