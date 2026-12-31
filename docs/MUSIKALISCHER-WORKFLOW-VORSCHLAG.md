# Vorschlag für den musikalischen Workflow in REAPER

## Ausgangspunkt

Composition Studio ist die Oberfläche für Kontext, Vorschau und Freigabe. REAPER bleibt die Quelle für Arrangement, Noten, Instrumente und Playback. Der lokale MCP-Server und Revolt MCP sind bereits die zwei Schnittstellen für externe musikalische Arbeit. Die folgende Planung setzt auf diese Bausteine.

| Schwerpunkt | Heute möglich | Was für den integrierten Ablauf fehlt |
|---|---|---|
| KI-Komposition | Neue MIDI-Fassungen vorschlagen. Song-Aufträge in Studio erzeugen Abschnitte, Rollen und Formbeziehungen. | Einen Songentwurf in kleinen, nachvollziehbaren Schritten weiterentwickeln. |
| Motiv und Form | Die Werkzusammenhang-Analyse beschreibt Motive und Phrasen. Abschnitte lassen sich über Items und Regionen abbilden. | Bestätigte musikalische Bezüge zwischen einem Motiv und seinen Varianten für Folgeaufträge verfügbar machen. |
| Instrumentierung | Stimmenrollen entstehen im Song-Auftrag. Revolt-Instanzen können identifiziert und Spuren zugeordnet werden. | Rollen, Register und konkrete Preset-Empfehlungen im musikalischen Vorschlag gemeinsam anzeigen. |
| Individuelle Revolt-Klänge | Revolt MCP erzeugt und misst neue Patches. Klangänderungen können als neue Preset-Version gespeichert werden. | Klangauftrag aus der Stimmenrolle ableiten und das Ziel vor Ausführung bestätigen. Die bestehenden Werkzeuge laden erfolgreiche Patches direkt in die Zielinstanz. |
| Ausdruck | MIDI-Noten, Timing, Velocity und Controller können mit Freigabe bearbeitet werden. | Ausdrucksmittel passend zur Stimme und zum Patch auswählen. Im getesteten Vibraphon-Preset war für CC11 keine reproduzierbare Pegelwirkung nachweisbar. |
| Interaktive Überarbeitung | Notationsauswahl in Studio sowie revisionsgebundene MIDI- und CC-Vorschläge via MCP. | Eine gemeinsame Vorschau für Auswahl, musikalische Absicht und Änderung. Vorschläge bauen auf dem zuletzt übernommenen Stand auf. |
| REAPER-Integration | Auswahl, Vorschlag, Freigabe, MIDI-Änderung, Regionen, Undo und Ergebnisrückmeldung existieren bereits. | Eine durchgehende Bedienfolge vom markierten Motivausschnitt über die Rollenwahl bis zum Klangtest. |

Die technischen Möglichkeiten sind unterschiedlich weit erprobt. Noten- und CC-Bearbeitung, Arrangement und Revolt-Bindungen wurden im Projekt live verwendet. Für Song Construction dokumentiert der Upstream automatisierte Tests mit simuliertem Anbieter und simulierten Schreiboperationen. Die musikalische Qualität dieses Ablaufs muss im Host gehört und beurteilt werden.

## Schlanker Ablauf

1. **Auswahl als Auftrag.** Der Nutzer markiert in REAPER eine Phrase oder einen Abschnitt und beschreibt Ziel und Grenzen. Studio nutzt den vorhandenen Music-Workspace-Snapshot, die Tempo- und Taktkarte sowie bestätigte Entscheidungen aus Music Memory.
2. **Musikalische Vorschau.** Ein Auftrag liefert einen kurzen Plan mit Motivbezug, Formfunktion, Rollen und konkret betroffenen Passagen. Für Motive reichen Name, Quellbereich und die beschriebene Transformation. Projekt, Spur und Item werden über vorhandene Bindungen und Revisionen aufgelöst. Die Ansicht zeigt die erwartete Änderung vor der Freigabe.
3. **MIDI hören und überarbeiten.** Den vorhandenen Notations- oder MIDI-Vorschlagspfad nutzen. Für Hörvarianten möglichst den bestehenden Weg über zusätzliche Items verwenden. Gezielte Änderungen im Original erfolgen nach Freigabe mit Revisionsprüfung und REAPER Undo. Übernommene musikalische Entscheidungen fließen in den nächsten Auftrag ein.
4. **Instrumentierung und Klang darauf aufbauen.** Pro Stimme zunächst Rolle, Register, Artikulation und gewünschte Klangfunktion festlegen. Vorhandene Presets zuerst prüfen. Einen individuellen Patch erst auf ausdrückliche Freigabe in einer eindeutig zugeordneten Instanz erzeugen. Falls ein separater Hörvergleich nötig ist, kann eine Testinstanz verwendet werden. Erst danach das Preset im Zielprojekt übernehmen. Ausdruck zunächst mit Velocity, Notenlänge und Phrasierung gestalten. Controller und Makros gezielt dort einsetzen, wo ihre Wirkung überprüft wurde.

Die vorhandene Architektur reicht für einen ersten Durchlauf mit mehreren getrennten Freigaben. Als erste kleine Erweiterung bietet sich eine gemeinsame Vorschau im vorhandenen Studio-Dialog an. Sie kann vorhandene Daten zusammen anzeigen, ohne neue DAW-Engine, separaten Dienst oder komplexes Motivmodell. Ein zusätzlicher MCP-Befehl ist erst sinnvoll, wenn der konkrete Pilot eine Lücke an der Schnittstelle zeigt.

## Pilot und Abnahme

In einem kurzen vorhandenen Abschnitt ein Motiv auswählen. Daraus eine erkennbare Antwortphrase und eine kontrastierende Fortsetzung entwickeln. Die bestehende Begleitung dient als musikalischer Kontext. Danach eine Stimme instrumentieren, einen passenden Revolt-Klang ausprobieren und die Phrase mit hörbaren Variationen in Anschlag und Länge gestalten.

Die Abnahme erfolgt in REAPER. Der Nutzer kann die musikalische Verwandtschaft und die Formfunktion hören, die ausgewählten Änderungen nachvollziehen und sie übernehmen oder rückgängig machen. Ein einzelner bestätigter Ablauf ist die Grundlage für weitere Integration.

## Messverfahren als Bestand

Mix-Intelligence-Analyse, Frequenzband-, RMS- und Spitzenmessungen, Masterprüfung, A/B-Vergleich, Wiederholungsbestätigung, Rücknahme und gemeinsamer Undo bleiben in Phase 10 erhalten. Das gilt auch für die vorhandenen EQ-Werkzeuge der Phasen 8 bis 10 und die bisherige Revolt-Optimierung. Die selektive Testreihe wurde automatisiert geprüft. Live belegt ist die Originalmessung mit anschließendem Vorschlag. Der Vorschlag lief ohne Filtertests ab. Weitere automatische EQ- und Mixoptimierung ist vorläufig zurückgestellt.

Quellen im Projekt: [Music Workspace](MUSIC-WORKSPACE.md), [Bridge-Dokumentation](../Codex%20Bridge.md), [Projektstatus](../STATUS.md).
