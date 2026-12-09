# Event Modulation Studio 0.6.0-test1

Eigenständiges ReaScript für REAPER. Es erzeugt aus markierten MIDI-Noten native Automationskurven für FX-Parameter der Quellspur. Mehrere Noten können zur selben Kurve beitragen. Die Intensität lässt sich etwa von Anschlagstärke, Tonhöhe oder Notendauer ableiten.

## Installation

1. REAPER und ReaImGui 0.10 installieren. In REAPER über **Extensions → ReaPack → Browse packages** nach **ReaImGui** suchen, die Installation anwenden und REAPER neu starten. ReaImGui ist eine eigene Erweiterung.
2. Das Release-ZIP entpacken. Über **Options → Show REAPER resource path in explorer/finder** den REAPER-Ressourcenordner öffnen. Den entpackten Ordner `Event Modulation Studio` vollständig nach `Scripts` kopieren.
3. Unter **Actions → Show action list → New action → Load ReaScript** die Datei `Event Modulation Studio GUI.lua` aus dem kopierten Ordner laden. Die Aktion steht anschließend im Abschnitt **Main**. Bei Bedarf einen Shortcut vergeben.

## Erste Anwendung

1. Ein MIDI-Item mit einem Spur-FX verwenden. Bei einem geloopten Item zuerst **Loop source** deaktivieren. Die gewünschten Noten im MIDI-Editor markieren und die Wiedergabe stoppen.
2. Die Aktion starten und **Notenauswahl einlesen** wählen. Einen freien Parameter wählen und über **Ziel hinzufügen** übernehmen.
3. Intensität, Kurve und Quelle einstellen. Die Vorschau zeigt den erwarteten Parameterverlauf. **Alle Modulationen anwenden** erzeugt die Kurven. Ein Batch lässt sich über REAPER rückgängig machen und wiederherstellen.
4. Das REAPER-Projekt speichern. **Gespeicherte Ziele laden** zeigt die Einstellungen eines Takes nach erneutem Einlesen der Notenauswahl an.

## Grenzen der Testversion

- Das Skript schreibt ausschließlich auf freie Zielparameter. Vorhandene Kurven bleiben geschützt, auch wenn Event Modulation Studio sie angelegt hat. Zum Ändern eines frisch erstellten Batches kann zuerst die betreffende REAPER-Aktion rückgängig gemacht werden.
- Aktive oder unbekannte Parameterverknüpfungen und Modulationsquellen führen zur Ablehnung. Die Spur muss in **Trim/Read** oder **Read** stehen.
- Die Kurven sind zeitbasierte Automation für den gesamten Spur-FX. Nachträgliche Notenänderungen werden nicht verfolgt. Stimmenunabhängige Modulation, Take-FX und geloopte Quellitems werden nicht unterstützt.
- Die native Abnahme erfolgt unter Linux x86_64 mit REAPER 7.83 und ReaImGui 0.10.0.5. Windows und macOS wurden für diese Testversion nicht nativ geprüft.

Das Modul wird unabhängig vom Composition-Studio-Updater eingerichtet.
