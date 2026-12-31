# Anweisungen für Composition-Studio

Vor jedem Entwicklungsauftrag [zentrale KI-Entwicklungsstandards](https://github.com/wibem1/AI-Development-Standards/blob/main/DEVELOPMENT_STANDARDS.md) lesen. Anschließend `PROJECT_STATE.md`, vorhandene README/TODO/Issues und den betroffenen Code auswerten. Bestehende fachliche/technische Regeln bleiben gültig. Nur überschaubare Aufgaben, geeignete Funktionstests, keine unbelegten Freigaben, keine unnötigen Builds/API-Kosten. Relevante Fortschritte mit Nachweisen in `PROJECT_STATE.md` sichern.
- Bei Entwicklungsaufträgen zuerst README.md, STATUS.md, ROADMAP.md und die relevante Architektur lesen. DEVELOPMENT.md und docs/ enthalten historischen Kontext.
- Wesentliche Entwicklungsschritte in CHANGELOG.md und DEVELOPMENT_LOG.md ergänzen. Dort Änderung, Prüfungen, Ergebnis und offene Punkte festhalten. STATUS.md an den verifizierten Stand anpassen. README.md, ARCHITECTURE.md und ROADMAP.md aktualisieren, sobald sich Nutzung, Architektur oder Planung ändern.
- Vor dem Commit die zum Schritt passenden Tests ausführen und den gestagten Diff überprüfen. Installation und Git-Arbeitskopie als getrennte Stände behandeln und die betroffenen Quellen gezielt versionieren.
- Nur freigegebene Projektquellen, Tests und Dokumentation stagen. Zugangsdaten, persönliche Daten, private Commit-Metadaten, lokale Konfigurationen, Projekte, Backups und Laufzeitprotokolle auslassen. Externe Beispiele auf sensible Inhalte prüfen.
- Pro abgeschlossenem Schritt einen aussagekräftigen Commit erstellen. Den konfigurierten Upstream prüfen, remote Änderungen berücksichtigen und regulär synchronisieren. Keine Historie überschreiben und kein Ersatz-Repository ohne vorherige Rücksprache einrichten. Bei fehlendem Zugriff den lokalen Commit und die genaue GitHub-Meldung berichten.
- Bei Abschluss Commit-ID und Sync-Status nennen, wenn versioniert wurde. Prüfungen und offene Punkte angeben, soweit sie das Ergebnis betreffen.

## Dauerhafte Arbeitsweise

Diese Regeln gelten für Composition Studio dauerhaft. Ausführliche Untersuchungen erfolgen auf ausdrücklichen Auftrag.

### Grundprinzip

Arbeite pragmatisch, zielorientiert, schnell und kontingentsparend. Der praktische musikalische Nutzen hat Vorrang vor technischer Perfektionierung.

### Aufwand

- Wähle die einfachste funktionierende Lösung und vermeide unnötige Architektur, Abstraktion und vorsorgliche Erweiterungen.
- Untersuche nur, was für die konkrete Aufgabe erforderlich ist. Nutze vorhandene Funktionen und Erkenntnisse. Wiederhole abgeschlossene Analysen nicht.
- Begrenze Kontext- und Tokenverbrauch.

### Tests

- Führe kurze, gezielte Funktionstests durch. Erweitere sie bei konkreten Fehlern oder Risiken.
- Umfangreiche A/B-Vergleiche und systematische Messreihen brauchen einen Auftrag. Audioanalysen brauchen einen konkreten Bedarf.
- Bei kleinen, klar abgegrenzten Änderungen reichen gezielte Prüfungen.

### Musikalische Arbeit

- Die ästhetische und musikalische Beurteilung übernimmt der Projektinhaber.
- Erstelle zuerst eine gute, unmittelbar spielbare Lösung. Warte vor weiteren Optimierungen auf Feedback.
- Automatische Klangoptimierungsschleifen und eigenständige Weiterentwicklung über den Auftrag hinaus entfallen.

### Kommunikation

- Antworte kurz und konkret auf Deutsch.
- Beschränke Abschlussberichte auf Ergebnis, relevante Änderungen und offene Probleme. Ausführliche technische Erläuterungen erfolgen auf Anfrage.

### Dokumentation

- Pflege die bestehende Entwicklungsdokumentation knapp und aktuell. Aktualisiere die für die Änderung relevanten Dateien.
- Dokumentiere wesentliche Änderungen auf GitHub. Vermeide redundante Dokumentationsdateien.

### Kontingent

- Behandle das Nutzungskontingent als begrenzte Ressource. Vermeide unnötige Tool-Aufrufe und wiederholtes Einlesen großer Dateien.
- Nutze lokale Skripte für repetitive Aufgaben.
- Frage vor außergewöhnlich aufwendigen Untersuchungen, Messreihen oder umfangreichen Testkampagnen nach.

### Sicherheit

Erhalte notwendige Sicherheitsprüfungen, Undo-Funktionen und den Schutz bestehender musikalischer Projekte.

## Abgeschlossener Arbeitsbereich

Die KI-gestützte EQ-Bearbeitung und Mix-Intelligence-Optimierung gelten bis einschließlich Phase 10 als abgeschlossen. In neuen Entwicklungsaufträgen dieses Thema nur bei ausdrücklichem Auftrag wieder aufnehmen. Belegten Testumfang und ausstehende Live-Prüfung in STATUS.md beachten.

Der Abschluss der messtechnischen Entwicklung ist vorläufig. Automatische EQ- und Mixoptimierung hat derzeit keine Priorität. Für den neuen Schwerpunkt zuerst den [musikalischen Workflow-Vorschlag](docs/MUSIKALISCHER-WORKFLOW-VORSCHLAG.md) lesen.
