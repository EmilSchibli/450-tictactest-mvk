# Changelog

## 1.14.1 - 2026-12-16

### Added
- Keine

### Changed
- Keine

### Fixed
- `deploy-prod` `if`-Bedingung für manuelle `prod`-Rollbacks nach übersprungenem `staging`-Job

## 1.14.0 - 2026-12-16

### Added
- Keine

### Changed
- Keine

### Fixed
- Rollback-Gate prüft volle Staging-Deployment-Historie statt nur jüngsten Status (`inactive`)

## 1.13.0 - 2026-12-16

### Added
- Keine

### Changed
- Regulärer Release auf `main` inklusive rückgeführtem Hotfix `1.10.1`

### Fixed
- Keine

## 1.12.0 - 2026-12-16

### Added
- Keine

### Changed
- Keine

### Fixed
- Terminal-iframe im Frontend wiederhergestellt

## 1.11.0 - 2026-12-16

### Added
- Keine

### Changed
- Absichtlicher Smoke-Test-Fehler (fehlendes `#terminal`-iframe) für Gate-Nachweis 1.11.0

### Fixed
- Keine

## 1.10.1 - 2026-12-16

### Added
- Regressionstest für Eingaben mit Leerzeichen in `HumanPlayerTest`

### Changed
- Keine

### Fixed
- Führende und nachfolgende Leerzeichen bei der Spielereingabe in `HumanPlayer` trimmen

## 1.10.0 - 2026-12-16

### Added
- Keine

### Changed
- Hinweis im Frontend für Release 1.10.0

### Fixed
- Keine

## 1.9.0 - 2026-12-16

### Added
- X-Release-Check-Header im Versionsdienst für Abnahmetest 1.9.0

### Changed
- Keine

### Fixed
- Keine

## 1.8.0 - 2026-12-09

### Added
- X-App-Header im Versionsdienst und Hinweis im Frontend für Promotion-Test 1.8.0

### Changed
- Keine

### Fixed
- Keine

## 1.7.0 - 2026-12-09

### Added
- Konfigurationsgesteuertes Umgebungs-Banner (`STAGING` / `DEV`) im Frontend über `config.js`

### Changed
- Release-Deployment zielt ausdrücklich auf das GitHub Environment `staging`

### Fixed
- Web-Konsole-Startskript wiederhergestellt (nach dem absichtlich defekten Release 1.6.0)

## 1.6.0 - 2026-11-25

### Added
- Keine

### Changed
- Keine

### Fixed
- Keine

Dieser Release startet absichtlich nicht. Der Deploy muss daran scheitern.

## 1.5.0 - 2026-11-25

### Added
- Keine

### Changed
- Die Seite nennt dieses Release, und der Versionsdienst beschreibt die Prüfung

### Fixed
- Keine

## 1.4.0 - 2026-11-25

### Added
- Keine

### Changed
- Hintergrund der Seite ist blau

### Fixed
- Keine

## 1.3.0 - 2026-11-25

### Added
- Keine

### Changed
- `main` spielt gegen `PerfectPlayer`

### Fixed
- Keine

## 1.2.0 - 2026-11-25

### Added
- Sichtbarer Hinweis im Frontend, dass diese Version in der Cloud läuft

### Changed
- Keine Änderung am Spiel

### Fixed
- Keine

## 1.1.0 - 2026-11-18

### Added
- Frontend-Archiv und Start der Web-Konsole als Release-Assets
- Versionsabfrage per HTTP, die Nummer kommt aus dem Jar-Namen des Releases

### Changed
- Keine Änderung am Spiel

### Fixed
- Keine

## 1.0.0 - 2026-11-04

### Added
- Erste veröffentlichte Version als ausführbares JAR (`java -jar tictactest-1.0.0.jar`)
- Spielbares Tic-Tac-Toe: Mensch gegen `GreedyPlayer`, dazu `PerfectPlayer`
- Tests mit JUnit, AssertJ, Pioneer und ArchUnit; die Pipeline erzwingt mindestens 90 % Branch-Abdeckung
- Mutationstests mit PIT und Coverage-Verlauf

### Changed
- Keine (erste Version)

### Fixed
- Keine (erste Version)
