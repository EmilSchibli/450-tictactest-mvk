# Testkonzept

Getestet wird das Tic-Tac-Toe in `ch.bbw.m450.tictactoe`: die Spiellogik in `TicTacToeMain` und die drei Spieler `GreedyPlayer`, `PerfectPlayer` und `HumanPlayer`.

## Spiellogik

`isWin` prüft die acht Linien: drei Reihen, drei Spalten, zwei Diagonalen. Dazu kommen Fälle ohne Gewinn, die falsche Farbe auf einer vollen Linie, ein leeres Board, nur zwei Steine in einer Linie und ein volles Unentschieden.

`toString` zeigt auf dem leeren Board die Nummern 0 bis 8 in drei Zeilen, ohne X oder O. Ein gesetztes Feld wird als fettes X oder O ausgegeben (`\033[1m`).

`play` spielt eine ganze Partie:

- zwei `GreedyPlayer`: Kreuz gewinnt, stdout enthält `winner is: CROSS`
- Kreis macht die mittlere Reihe und gewinnt
- ein festes Zugskript endet unentschieden (`it's a draw!`, Rückgabe `null`)
- der erste Spieler bekommt `CROSS`, der zweite `CIRCLE`
- zweimal dasselbe Spieler-Objekt wirft `IllegalArgumentException`
- Zug ausserhalb (-1 und 9) und ein schon belegtes Feld werfen `IllegalStateException`; beim Zug ausserhalb steht das leere Board auf stdout

## Spieler

`GreedyPlayer` nimmt immer das erste freie Feld von links oben. Ein volles Board wirft `IllegalStateException`.

`PerfectPlayer` wählt den besten Zug, bei gleichem Wert den kleinsten Index. Das übergebene Board bleibt unverändert. Ein volles Board wirft mit der Meldung `cannot play at all`. Zwei Perfect spielen unentschieden. Perfect gewinnt gegen Greedy, einmal als Kreuz und einmal als Kreis.

`Stone.opponent()` tauscht `CROSS` und `CIRCLE`.

`HumanPlayer` liest eine Zahl von stdin und schreibt die Frage `where to to put the next CROSS?` auf stdout. Die Eingabe `abc` wirft `NumberFormatException`.

ArchUnit prüft das Paket `players`: genau drei Klassen, und jede implementiert `TicTacToePlayer`.

## Werkzeuge

JUnit 6 (`useJUnitPlatform`) und AssertJ (`WithAssertions`). Wiederholte Fälle laufen als `@ParameterizedTest` mit `@MethodSource`, `@CsvSource` oder `@ValueSource`.

Die Boards stehen als Strings in `BoardFixtures` (`X`, `O`, `.` für leer). `BoardTestHelper.toBoard` macht daraus ein `Stone[]`. `BoardTestHelper.isWin` ruft die echte Methode auf.

Stdin und Stdout laufen über JUnit Pioneer. `@StdIo` setzt die Eingabe, `StdOut` fängt die Ausgabe. So braucht `HumanPlayer` keine Tastatur. Jeder Test, der eine Partie spielt, fängt die Konsolenausgabe ab und prüft sie.

## JaCoCo und PIT

JaCoCo 0.8.15 schreibt HTML und XML nach `build/reports/jacoco/test`. `jacocoTestCoverageVerification` hängt an `test` und bricht den Build ab, wenn die Branch-Abdeckung unter 90 % liegt (`counter = BRANCH`, `minimum = 0.9`). Für Instructions gibt es keine Grenze, die Zahl steht nur im Report.

PIT (Pitest 1.30.1) verändert den Bytecode der Klassen `ch.bbw.m450.tictactoe.*` und lässt dieselben Tests dagegen laufen. HTML und XML liegen unter `build/reports/pitest`. Aktuell werden alle Mutanten gekillt. Eine Mindestpunktzahl ist im Build nicht gesetzt.

## Nicht getestet

`TicTacToeMain.main` startet nur `HumanPlayer` gegen `GreedyPlayer` und wartet auf die Konsole. Die Partie selbst steckt in `play` und ist getestet. `BoardFixtures` und `BoardTestHelper` liegen im Testordner und sind keine Produktklassen.

Lokal: `.\gradlew.bat test`, danach `.\gradlew.bat jacocoTestReport` und `.\gradlew.bat pitest`.

## Quality Gates, Freigabe und Rollback (Auftrag 450-1 / 324-3)

Die Entscheidungspunkte für `dev → staging → prod` aus [environments.md](environments.md) werden durch folgende Quality Gates und Freigaberegeln durchgesetzt:

| Stufe / Übergang | Kriterium | Verantwortlich | Umsetzung in der Pipeline |
|---|---|---|---|
| **dev → CI** (`push` / `PR`) | Build kompiliert, alle JUnit- und ArchUnit-Tests grün, JaCoCo Branch-Abdeckung ≥ 90 %, PIT-Mutationstests laufen | Entwickler/in + CI | **Technisch:** `.github/workflows/ci.yml` (Jobs `build`, `test` mit `jacocoTestCoverageVerification`, `mutation`); `main` erhält keine direkten Deploys |
| **Tag `v*` → Release** | Tag liegt auf `main` oder `hotfix/*`, SemVer `vX.Y.Z`, passender Abschnitt in `CHANGELOG.md`, Tests grün, 3 Assets gebaut | Entwickler/in + Release-Workflow | **Technisch:** `.github/workflows/release.yml` (Branch-Check, `gradlew test`, Changelog-Prüfung, Asset-Erzeugung) |
| **Release → staging** | Release-Assets existieren, Deployment per `ops/deploy-release.sh`, anschliessender Smoke-Test (`ops/smoke-test.sh`) & Umgebungsprüfungen (`ops/env-checks.sh`) grün | Automatisch (Pipeline) | **Technisch:** `.github/workflows/deploy.yml` Job `deploy-staging` (`environment: staging`, `concurrency: deploy-staging`) + Report-Artefakt |
| **staging → prod (automatisches Gate)** | `deploy-staging` war für diese Version erfolgreich; Release ist kein Pre-Release und **nicht** als `STATUS: REJECTED` markiert | Pipeline (`prod-gate`) | **Technisch:** `.github/workflows/deploy.yml` Job `prod-gate` (prüft Release-Status, `STATUS: REJECTED` und erfolgreiches `staging`-Deployment) + erneuter Check in `deploy-prod` |
| **staging → prod (Tag-Schutz & Freigabe)** | Nur Tags `v*` erlaubt (keine Branches); manuelle Freigabe durch Reviewer nach Prüfung des Staging-Reports / Abnahmeprotokolls (Auftrag 450-2) | Reviewer (`EmilSchibli`) | **Technisch:** GitHub Environment `prod` (Deployment-Tag-Regel `v*`, Required Reviewer `EmilSchibli`); **Organisatorisch:** fachliche Abnahme & Protokoll vor Klick auf *Approve* |
| **prod nach Deployment** | Dieselben unveränderten Release-Assets (SHA256-Abgleich), Smoke-Test & Umgebungsprüfungen (`config.js`, SSH Port 22 zu, kein Bucket-Leak, Versionen & CORS) grün | Automatisch (Pipeline) | **Technisch:** `.github/workflows/deploy.yml` Job `deploy-prod` (`concurrency: deploy-prod`, `ops/smoke-test.sh`, `ops/env-checks.sh`, Report-Artefakt) |

### Freigabe-, Ablehnungs- und Rollback-Regeln

- **Freigabe:** Erfolgt durch den Required Reviewer direkt im wartenden `deploy-prod`-Job des GitHub Environment `prod`, mit Verweis auf den Staging-Prüfbericht bzw. das Abnahmeprotokoll (Auftrag 450-2).
- **Abgelehnter Release:** Schlägt die fachliche Abnahme auf `staging` fehl, wird das wartende `prod`-Deployment abgelehnt (`Reject`) **und** in den GitHub-Release-Notes die Zeile `STATUS: REJECTED` ergänzt. Damit ist der Release auch bei einem späteren manuellen `workflow_dispatch` dauerhaft für `prod` gesperrt (`prod-gate` und `deploy-prod` brechen ab). Der nachfolgende Release vergleicht per `ops/release-changes.sh` gegen die auf `prod` laufende Version und zieht übersprungene Änderungen automatisch mit.
- **Hotfix:** Zweigt ab dem laufenden `prod`-Tag als `hotfix/vX.Y.Z` ab, erfordert mindestens einen vor dem Fix fehlschlagenden Regressionstest, durchläuft `staging` + `prod-gate` + `prod`-Freigabe und wird danach per Merge nach `main` zurückgeführt.
- **Rollback auf `prod`:** Nur auf einen früher freigegebenen, nicht als `STATUS: REJECTED` markierten Release-Tag per `workflow_dispatch` (`target: prod`, `--ref vX.Y.Z`), inklusive `prod-gate`, Reviewer-Freigabe, `smoke-test.sh` und `env-checks.sh`.
