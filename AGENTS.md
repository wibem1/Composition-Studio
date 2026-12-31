# Anweisungen für Composition-Studio

Vor jedem Entwicklungsauftrag [zentrale KI-Entwicklungsstandards](https://github.com/wibem1/AI-Development-Standards/blob/main/DEVELOPMENT_STANDARDS.md) lesen. Anschließend `PROJECT_STATE.md`, vorhandene README/TODO/Issues und den betroffenen Code auswerten. Bestehende fachliche/technische Regeln bleiben gültig. Nur überschaubare Aufgaben, geeignete Funktionstests, keine unbelegten Freigaben, keine unnötigen Builds/API-Kosten. Relevante Fortschritte mit Nachweisen in `PROJECT_STATE.md` sichern.
- Bei Entwicklungsaufträgen zuerst README.md, STATUS.md, ROADMAP.md und die relevante Architektur lesen. DEVELOPMENT.md und docs/ enthalten historischen Kontext.
- Zu jedem abgeschlossenen sinnvollen Entwicklungsschritt CHANGELOG.md und DEVELOPMENT_LOG.md ergänzen. Dort Änderung, Prüfungen, Ergebnis und offene Punkte festhalten. STATUS.md an den verifizierten Stand anpassen. README.md, ARCHITECTURE.md und ROADMAP.md aktualisieren, sobald sich Nutzung, Architektur oder Planung ändern.
- Vor dem Commit die zum Schritt passenden Tests ausführen und den gestagten Diff überprüfen. Installation und Git-Arbeitskopie als getrennte Stände behandeln und die betroffenen Quellen gezielt versionieren.
- Nur freigegebene Projektquellen, Tests und Dokumentation stagen. Zugangsdaten, persönliche Daten, private Commit-Metadaten, lokale Konfigurationen, Projekte, Backups und Laufzeitprotokolle auslassen. Externe Beispiele auf sensible Inhalte prüfen.
- Pro abgeschlossenem Schritt einen aussagekräftigen Commit erstellen. Den konfigurierten Upstream prüfen, remote Änderungen berücksichtigen und regulär synchronisieren. Keine Historie überschreiben und kein Ersatz-Repository ohne vorherige Rücksprache einrichten. Bei fehlendem Zugriff den lokalen Commit und die genaue GitHub-Meldung berichten.
- Bei Abschluss Commit-ID, Tests, Sync-Status und offene Punkte nennen.

## Abgeschlossener Arbeitsbereich

Die KI-gestützte EQ-Bearbeitung und Mix-Intelligence-Optimierung gelten bis einschließlich Phase 10 als abgeschlossen. In neuen Entwicklungsaufträgen dieses Thema nur bei ausdrücklichem Auftrag wieder aufnehmen. Belegten Testumfang und ausstehende Live-Prüfung in STATUS.md beachten.

Der Abschluss der messtechnischen Entwicklung ist vorläufig. Automatische EQ- und Mixoptimierung hat derzeit keine Priorität. Für den neuen Schwerpunkt zuerst den [musikalischen Workflow-Vorschlag](docs/MUSIKALISCHER-WORKFLOW-VORSCHLAG.md) lesen.
