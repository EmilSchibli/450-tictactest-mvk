# Umgebungen (dev, staging, prod)

Konzept zu Auftrag 324-1. Grundlage für den Umbau auf `staging` und `prod` (324-2), Promotion/Hotfix (324-3) und die Promotion-Bedingungen im [Testkonzept](testkonzept.md) (450-1).

## Teil 1 – Wozu mehrere Umgebungen?

1. **Was gehört zu unserer AWS-Umgebung?**
   - **Infrastruktur:** EC2-Instanz (`t3.micro`, Amazon Linux 2023), Elastic IP, Security Group, Artefakt-Bucket (privat), Frontend-Bucket (öffentlich), Default-VPC mit Route ins Internet, `LabInstanceProfile`.
   - **Konfiguration:** `config.js` im Website-Bucket, `tictactest.service`, `fetch.sh` (Bucket und Region), `s3://.../current`, `terraform.tfvars` und die GitHub Variables.
   - **Artefakt:** Die drei Dateien aus dem GitHub Release (`tictactest-X.Y.Z.jar`, `tictactest-webconsole-X.Y.Z.zip`, `tictactest-frontend-X.Y.Z.zip`).
   - **Daten:** Heute keine Spielstände, nur Logs (`journald`) und `current` in S3. Später wären hier z. B. Spielstände oder Ranglisten.
   - **Personen:** Entwickler (AWS, OpenTofu, GitHub, SSM/SSH), Tester auf `staging`, Spieler auf `prod`.

2. **Welche Probleme aus den Web-App-Aufträgen hätte eine zweite Umgebung verhindert – und welche nicht?**
   - **Verhindert:** Der kaputte Release `v1.6.0` (Startskript brach ab, Port 7682 war über 2 Minuten weg) wäre auf `staging` aufgefallen, `prod` wäre auf `1.5.0` weitergelaufen. Auch der Rollback-Bug bei `v1.2.0` (`aws s3 sync` übersprang `version.txt`) hätte sich auf `staging` testen lassen.
   - **Nicht verhindert:** Abgelaufene AWS-Lab-Session (`voc-cancel-cred`), weil sie das ganze Konto betrifft. Ausserdem Fehler in einer eigenen `prod`-Konfiguration oder RAM-Probleme bei vielen Spielern gleichzeitig auf `t3.micro`.

3. **Warum reicht lokal / Devcontainer nicht?**
   Lokal läuft alles auf `127.0.0.1` ohne `systemd`, ohne S3-Website, ohne Security Groups, ohne SSM-Neustart und mit mehr RAM als 1 GB. Fehler in diesem Zusammenspiel merkt man erst in AWS.

4. **Warum testet man nicht direkt auf prod?**
   Jeder Neustart von `tictactest.service` bricht laufende Partien ab. Ein kaputtes Release trifft sofort alle Spieler, und man kann keine Rollbacks oder `tofu destroy` gefahrlos ausprobieren.

5. **Wer arbeitet wo und wer bemerkt Fehler?**
   - `dev`: Entwickler lokal, bemerkt Fehler direkt selbst.
   - `staging`: Entwickler / Tester und Pipeline, Fehler fallen vor dem Go-Live auf.
   - `prod`: Spielerinnen und Spieler – Fehler fallen dort den Nutzenden auf (oder über HTTP-Checks).

6. **Was wird komplizierter?**
   - Zwei laufende Instanzen brauchen doppelt so viel Lab-Budget.
   - Mehr Konfiguration (IPs, Instanz-IDs, Buckets) und Risiko, etwas zu verwechseln.
   - Getrennte OpenTofu-States nötig; geteilte Ressourcen dürfen beim Abbau von `staging` nicht `prod` stören.
   - Auf `staging` und `prod` laufen oft unterschiedliche Versionen gleichzeitig (z. B. bei abgelehnten Releases oder Hotfixes).

7. **Wann genügt eine einzige Umgebung?**
   Bei kleinen Prototypen, lokalen Tools oder privaten Übungsseiten ohne echte Nutzende, wo ein Ausfall egal ist.

### Plenum

- **Drei wichtigste Gründe:** Schutz der Nutzenden auf `prod`, produktionsnahes Testen in AWS (S3, `systemd`, Security Groups, SSM), sicheres Üben von Deploys und Rollbacks.
- **Was komplizierter wird:** Mehrere Versionen gleichzeitig laufend halten sowie States, Variablen und Umgebungen sauber auseinanderhalten.

---

## Teil 2 – Umgebungsmatrix

*(Status: `[umgesetzt]` = eingerichtet in 324-2; `[geplant 324-3]` = folgt bei Promotion/Hotfix; `[konzeptionell]` = mangels Datenbank/Mehrbenutzer-Betrieb nur als Regel festgehalten.)*

| Kriterium | dev | staging | prod |
|---|---|---|---|
| Zweck | entwickeln, ausprobieren | Release vor `prod` testen und abnehmen `[umgesetzt]` | produktiver Spielbetrieb `[umgesetzt]` |
| Wer benutzt die Umgebung? | Entwickler lokal | Entwickler / Tester / Pipeline `[umgesetzt]` | Spielerinnen und Spieler `[umgesetzt]` |
| Wo läuft sie? | Devcontainer, lokal | AWS (`infra/envs/staging`) `[umgesetzt]` | AWS (`infra/envs/prod`) `[umgesetzt]` |
| Was wird deployt? | lokaler Build (`gradlew run`) | Release-Artefakte aus GitHub Release `[umgesetzt]` | dieselben unveränderten Release-Artefakte `[umgesetzt]` |
| Was löst ein Deployment aus? | manuell lokal | automatisch bei Release-Tag `v*` `[umgesetzt]` | manuelle Promotion + Freigabe `[umgesetzt 324-3]` |
| Debug-Ausgaben, Fehlermeldungen, Log-Level | alles sichtbar in der Konsole | Logs in `journald` / SSM zur Fehlersuche `[umgesetzt]` | keine Debug-Infos nach aussen, nur Betriebslogs `[konzeptionell]` |
| Daten (falls Spielstände/Rangliste existieren würden) | Dummy-Daten lokal, dürfen weg, kein Backup `[konzeptionell]` | Testdaten, dürfen bei Rebuild weg, kein Backup `[konzeptionell]` | echte Spielstände, dürfen nicht verloren gehen, regelmässiges Backup `[konzeptionell]` |
| Zugriff (App, Logs, SSH) | Entwickler voll lokal | Team auf App, Logs, SSM/SSH (`ssh_cidr`) `[umgesetzt]` | Spieler nur auf App (7681/7682); Admin über SSM; SSH auf `prod` geschlossen `[umgesetzt]` |
| Grösse der Infrastruktur | lokaler Rechner | `t3.micro` (1 GB RAM), 1 EIP, 2 Buckets `[umgesetzt]` | `t3.micro` im Lab (per `instance_type` konfigurierbar), 1 EIP, 2 Buckets `[umgesetzt]` |
| Darf die Umgebung jederzeit abgebaut werden? | ja | ja (danach neu aufbauen und deployen) `[umgesetzt]` | nein (Löschschutz aktiv; im Lab höchstens geplant stoppen wegen Budget) `[umgesetzt]` |
| Woran erkennt man die Umgebung? | `127.0.0.1`, `version.txt` = `dev` | eigene `staging`-URL/IP, Tags `Environment=staging`, sichtbares Banner `STAGING` aus `config.js` `[umgesetzt]` | eigene `prod`-URL/IP (`-prod-`), Tags `Environment=prod`, kein Banner `[umgesetzt]` |
| **SSH-Zugang** *(eigene Zeile)* | nicht nötig | offen für `ssh_cidr` `[umgesetzt]` | geschlossen (`allow_ssh = false`, nur SSM) `[umgesetzt]` |
| **Wiederherstellung Frontend** *(eigene Zeile)* | lokal über Git | neu deployen reicht `[umgesetzt]` | S3-Versionierung aktiviert (`enable_frontend_versioning = true`) `[umgesetzt]` |
| **Löschschutz EC2** *(eigene Zeile)* | nein | nein (`termination_protection = false`) `[umgesetzt]` | ja (`disable_api_termination = true`) `[umgesetzt]` |

**Vergleich mit anderer Gruppe:** Übereinstimmung bei SSH-Sperre auf `prod`, getrenntem State und sichtbarem `STAGING`-Hinweis aus `config.js`; Unterschiede lagen bei `t3.micro` (beide gleich gross wegen Dev/Prod-Parity und Lab-Budget) statt grösserer `prod`-Instanz.

### Was muss auf `staging` und `prod` gleich sein – und was darf anders sein?

- **Muss gleich sein:** Die Release-Artefakte (`jar`, `webconsole.zip`, `frontend.zip`), Betriebssystem (Amazon Linux 2023), Java-Version (Corretto 25), `ttyd` 1.7.7, `systemd`-Unit, Ports (`7681`, `7682`) und das OpenTofu-Modul.
- **Muss/darf anders sein:**
  - Elastic IP, Instanz-ID, Bucket-Namen, `Environment`-Tags, SSH-Regel (`allow_ssh`), S3-Versionierung (`enable_frontend_versioning`) und EC2-Löschschutz (`termination_protection`) → kommen aus der **Infrastruktur** (OpenTofu).
  - `consoleUrl`, `versionUrl` und `environment` (`STAGING`-Banner) in `config.js` sowie die jeweiligen GitHub Environment Variables → kommen aus der **Konfiguration**, nicht aus dem Artefakt.
- **Verwechslung vermeiden:** Eigene Verzeichnisse für OpenTofu (`infra/envs/staging` vs. `infra/envs/prod`), deutliche Bucket-Namen (`-prod-`), sichtbares `STAGING`-Banner aus `config.js`, eigene AWS-Tags sowie getrennte GitHub Environments (Freigabe- und Tag-Regel für `prod` in 324-3 umgesetzt).

---

## Teil 3 – Szenarien

### Szenario A – Normale Promotion (`v1.2.0` → `v1.3.0`)

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | `v1.2.0` + 3 Commits | lokal | `v1.2.0` | `v1.2.0` |
| CI grün (**Entscheidungspunkt 1**) | `v1.2.0` + 3 Commits | lokal | `v1.2.0` | `v1.2.0` |
| Tag `v1.3.0` → Release baut Assets (**Entscheidungspunkt 2**) | `v1.3.0` | lokal | `v1.2.0` | `v1.2.0` |
| Deploy nach `staging` | `v1.3.0` | lokal | `v1.3.0` | `v1.2.0` |
| Abnahme auf `staging` (**Entscheidungspunkt 3**) | `v1.3.0` | lokal | `v1.3.0` (ok) | `v1.2.0` |
| Promotion nach `prod` | `v1.3.0` | lokal | `v1.3.0` | `v1.3.0` |

- **Artefakt:** Die drei Dateien des Releases `v1.3.0`. Für `prod` wird **nicht** neu gebaut (*build once, deploy many*), damit genau das getestete Jar/Zip auf `prod` landet.
- **Auslöser:** `staging` automatisch bei Tag `v*`; `prod` manuell nach Freigabe.
- **Entscheidungspunkte:** (1) CI/Tests vor Tag, (2) Release-Checks beim Tag, (3) Abnahme auf `staging` vor Promotion nach `prod` (Details dazu folgen in Auftrag 450-1 im [Testkonzept](testkonzept.md)).

### Szenario B – Abgelehnter Release (`v1.3.0` abgelehnt, `v1.4.0` ok)

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Ausgangslage | `v1.2.0` | lokal | `v1.2.0` | `v1.2.0` |
| `v1.3.0` (nur Backend) auf `staging` → fällt durch | `v1.3.0` | lokal | `v1.3.0` (abgelehnt) | `v1.2.0` |
| Fix + Frontend-Änderung → `v1.4.0` auf `staging` → ok | `v1.4.0` | lokal | `v1.4.0` (ok) | `v1.2.0` |
| Promotion `v1.4.0` nach `prod` | `v1.4.0` | lokal | `v1.4.0` | `v1.4.0` (beides) |

- Nach `prod` muss **beides** (Backend und Frontend) deployt werden, weil `prod` noch auf `v1.2.0` ist und die Backend-Änderungen aus `v1.3.0` nie bekommen hat.
- Der Vergleich aus Auftrag 3 (`ops/release-changes.sh` gegen den letzten Git-Tag) funktioniert hier nicht mehr richtig, weil `v1.4.0` gegen `v1.3.0` verglichen wird statt gegen den echten Stand von `prod` (`v1.2.0`). Künftig muss gegen die **laufende Version der Zielumgebung** verglichen werden (oder bei Promotion nach `prod` einfach immer beides deployen).

### Szenario C – Hotfix (`prod` = `v1.2.0`, `staging` = `v1.3.0`, `main` hat Commits für `v1.4.0`)

| Schritt | main | hotfix/v1.2.1 | dev | staging | prod |
|---|---|---|---|---|---|
| Fehler auf `prod` gemeldet | `v1.3.0` + WIP `1.4` | – | lokal | `v1.3.0` | `v1.2.0` (defekt) |
| Branch ab `v1.2.0`, Fix bauen | `v1.3.0` + WIP `1.4` | Fix | `hotfix/v1.2.1` | `v1.3.0` | `v1.2.0` (defekt) |
| Tag `v1.2.1` → Release bauen & auf `staging` testen | `v1.3.0` + WIP `1.4` | `v1.2.1` | lokal | `v1.2.1` (Test) | `v1.2.0` (defekt) |
| Promotion `v1.2.1` nach `prod` | `v1.3.0` + WIP `1.4` | `v1.2.1` | lokal | `v1.2.1` | `v1.2.1` (ok) |
| Fix zurück nach `main` mergen/cherry-picken | `v1.3.0` + WIP + Fix | gelöscht | lokal | `v1.2.1` | `v1.2.1` |
| Neuer Release mit Fix (`v1.3.1` / `v1.4.0`) auf `staging` | `v1.3.1` | – | lokal | `v1.3.1` | `v1.2.1` |

```mermaid
gitGraph
  commit id: "base" tag: "v1.2.0"
  branch hotfix/v1.2.1
  checkout main
  commit id: "feature 1.3" tag: "v1.3.0"
  commit id: "wip 1.4"
  checkout hotfix/v1.2.1
  commit id: "hotfix crash" tag: "v1.2.1"
  checkout main
  merge hotfix/v1.2.1 id: "fix zurueck nach main"
  commit id: "next release" tag: "v1.4.0"
```

1. **Ausgangsstand:** Vom Tag `v1.2.0` (`git checkout -b hotfix/v1.2.1 v1.2.0`). Committet man direkt auf `main`, gehen `v1.3.0` und unfertige `v1.4.0`-Commits ungewollt mit nach `prod`.
2. **Version & Tag:** `v1.2.1` (Patch +1), getaggt auf dem Hotfix-Branch.
3. **Wo testen?** `staging` kurzfristig für `v1.2.1` nutzen und danach wieder mit dem neuen Release (inkl. Fix) bespielen. Alternative wäre eine dritte temporäre Umgebung (kostet mehr Zeit/Budget) oder direkt nach `prod` (zu riskant).
4. **Zurück nach `main`:** Per Merge-PR oder `git cherry-pick`. Vergisst man es, kommt der Fehler beim nächsten Release wieder zurück.
5. **Was passiert mit `v1.3.0`?** Darf ohne den Fix **nicht** nach `prod`. Es braucht einen neuen Release mit dem Fix (`v1.3.1` oder `v1.4.0`).
6. **Vermutungen, was heute bricht, wenn der Tag nicht auf `main` liegt (wird in 324-3 geprüft):**
   - `release.yml` prüft `git merge-base --is-ancestor "$GITHUB_SHA" origin/main` → schlägt auf einem Hotfix-Branch fehl.
   - `CHANGELOG.md` kann Merge-Konflikte geben beim Zurückführen nach `main`.
   - `ops/release-changes.sh` (`git describe`) vergleicht evtl. mit dem falschen Vorgänger-Tag.
   - GitHub setzt den neuen Release automatisch als *Latest*, auch wenn `v1.3.0` eigentlich neuer ist.

**Vergleich zweier Vorgehen:**
- *Hotfix-Branch (`hotfix/v1.2.1`) + Merge/Cherry-Pick nach `main`:* Hält unfertigen Code von `prod` fern, braucht aber Anpassung im Release-Workflow.
- *Trunk-Based / Fix-Forward direkt auf `main`:* Einfacher in Git, klappt aber nur, wenn `main` immer auslieferbar ist (z. B. mit Feature Flags).
- **Entscheid:** Hotfix-Branch ab `prod`-Tag mit Rückführung nach `main`, weil `main` bei uns unfertige Änderungen haben kann.

### Szenario D – Rollback oder Hotfix? (`v1.4.0` auf `prod` defekt)

| Schritt | main | dev | staging | prod |
|---|---|---|---|---|
| Fehler nach Promotion `v1.4.0` | `v1.4.0` | lokal | `v1.4.0` | `v1.4.0` (defekt) |
| Rollback auf `v1.3.1` | `v1.4.0` | lokal | `v1.4.0` | `v1.3.1` (stabil) |
| Fix bauen → `v1.4.1` über `staging` nach `prod` | `v1.4.1` | lokal | `v1.4.1` | `v1.4.1` (ok) |

- **Rollback** reicht, wenn `v1.3.x` stabil war und der Bug erst in `v1.4.0` kam. **Hotfix** braucht es, wenn der Bug schon in `v1.3.x` war oder ein Rollback nicht geht.
- **Rollback ist schneller** (ca. 1–2 Minuten, nur altes Artefakt wieder ausrollen) und weniger riskant als unter Zeitdruck neuen Code zu schreiben.
- **Technisch:** Vorhandene Assets von `v1.3.x` manuell mit `both` deployen (ohne Neubau, Änderungserkennung überspringen, `touch` vor `aws s3 sync` wegen gleicher Dateigrösse, `config.js` behalten).
- **Mit Spielständen / geändertem Datenformat:** Dann reicht ein App-Rollback allein nicht, weil `v1.3.x` das neue Format nicht lesen könnte. Man müsste Datenformate rückwärtskompatibel ändern (erst neues Format unterstützen, später altes entfernen) oder ein Backup zurückspielen.

---

## Teil 4 – Verbindlicher Ablauf

### Promotion-Ablauf

```mermaid
flowchart LR
  dev[dev lokal] -->|push / PR| ci{Entscheidungspunkt 1: CI}
  ci -->|grün| tag[Tag vX.Y.Z auf main]
  tag --> rel{Entscheidungspunkt 2: Release}
  rel -->|jar + zips| stg[Deploy nach staging]
  stg --> qa{Entscheidungspunkt 3: Abnahme}
  qa -->|freigegeben| prod[Promotion nach prod]
```

### Branching und Tagging

- Normale Releases werden auf `main` als `vX.Y.Z` getaggt und einmal gebaut.
- Hotfix-Branches heissen `hotfix/vX.Y.Z` und zweigen vom aktuellen `prod`-Tag ab.
- Nach dem Hotfix-Deploy auf `prod` wird der Fix per PR/Cherry-Pick nach `main` zurückgeführt.

### Hotfix-Weg

```mermaid
flowchart TD
  err[Fehler auf prod] --> hb[Branch hotfix/vX.Y.Z+1 ab prod-Tag]
  hb --> fix[Fix lokal testen]
  fix --> tag[Tag vX.Y.Z+1 -> Release bauen]
  tag --> stg[Auf staging prüfen]
  stg --> prod[Deploy auf prod]
  prod --> back[Fix zurück nach main]
  back --> restg[Staging wieder auf regulären Release]
```

### Rollback

- Bei Problemen nach einer Promotion sofort manuell den letzten stabilen Tag (`vX.Y.Z`) mit `both` neu deployen (ohne Neubau).

### Promotion-Bedingungen

Welche Tests und Quality Gates an den Entscheidungspunkten gelten, wird im [Testkonzept](testkonzept.md) (Auftrag 450-1) festgehalten.


---

## Auftrag 324-2 – OpenTofu für `staging` und `prod`

### Teil 1 – Ansatz wählen

Vergleich von zwei Ansätzen:

- **Modul + ein Verzeichnis pro Umgebung (`infra/modules/tictactest`, `infra/envs/staging`, `infra/envs/prod`):**
  - *Versehentliches `tofu destroy`:* Trifft immer nur die Umgebung im gewählten Verzeichnis; der State der anderen Umgebung liegt getrennt daneben.
  - *Übernahme der bestehenden Umgebung:* State nach `infra/envs/staging/` kopieren und Ressourcen per `moved`-Blöcken (`moved.tf`) ins Modul verschieben.
- **OpenTofu Workspaces (`tofu workspace select staging|prod`):**
  - *Versehentliches `tofu destroy`:* Hohes Risiko, wenn man vergisst den Workspace zu wechseln (`prod` statt `staging`).
  - *Übernahme:* State liegt anfangs im Workspace `default` und muss ohnehin umbenannt/verschoben werden.

**Entscheid:** Modul + eigenes Verzeichnis pro Umgebung (`infra/envs/staging` und `infra/envs/prod`), weil die Trennung der States am sichersten ist und man sofort sieht, in welcher Umgebung man arbeitet.

### Teil 2 – Bestehende Umgebung wird `staging`

- Zuerst Backup von `infra/terraform.tfstate` ausserhalb vom Repo erstellt.
- Bestehende Ressourcen nach `infra/modules/tictactest` ausgelagert und State nach `infra/envs/staging/terraform.tfstate` kopiert.
- `aws_route.public` per `tofu -chdir=infra/envs/staging state rm aws_route.public` aus dem State gelöst (damit `tofu destroy` auf `staging` nicht die geteilte Default-VPC-Route für `prod` löscht) und durch `terraform_data.ensure_public_route` (nur bei `create`) ersetzt.
- Übrige 11 Ressourcen über `infra/envs/staging/moved.tf` ins Modul verschoben.
- `tofu plan` zeigte **0 Zerstörungen** (`1 to add, 4 to change, 0 to destroy`):
  - `aws_instance.web` (`i-03ef3920bdfaa4b41`): `ignore_changes = [ami]` verhinderte einen Neuaufbau wegen neuerem AL2023-AMI; nur Tags (`Name=tictactest-staging`, `Environment=staging`) wurden angepasst.
  - `aws_security_group.web` und `aws_eip.web`: nur Tags in-place angepasst (`security_group_name_prefix = "tictactest-"` blieb gleich).
  - S3-Buckets: `bucket_env_suffix = ""` behielt die bestehenden Namen, damit die `frontend_url` gleich blieb.
- Nach `tofu apply` blieb `staging` ohne Unterbruch unter `16.146.174.142` auf `1.5.0` erreichbar.

### Teil 3 – `prod` aufbauen und Isolation prüfen

- `prod` mit demselben Modul über `tofu -chdir=infra/envs/prod init && apply` aufgebaut (getrennter State, Suffix `-prod`, Tags `Environment=prod`).
- `prod`-Outputs: Instanz `i-01b819a8e72d29d30`, Elastic IP `32.187.27.199`, Buckets `tictactest-artifacts-prod-944243916503` und `tictactest-frontend-prod-944243916503`.
- Release `1.5.0` von Hand auf `prod` deployt (`sh ops/deploy-release.sh 1.5.0 both prod`).
- **Isolationsnachweis:**
  1. `tofu -chdir=infra/envs/staging destroy` hat alle 12 `staging`-Ressourcen entfernt.
  2. Während `staging` abgebaut war, antwortete `prod` weiter mit Backend `1.5.0` (`http://32.187.27.199:7682/version`), Frontend `1.5.0` und HTTP `200` auf Port `7681`.
  3. `tofu -chdir=infra/envs/staging apply` hat `staging` neu aufgebaut (`i-08137a523d3c64711`, Elastic IP `184.34.42.202`) und `sh ops/deploy-release.sh 1.5.0 both staging` hat `1.5.0` wieder auf `staging` deployt.

### Teil 4 – GitHub Environments

- GitHub Environments `staging` und `prod` über `sh infra/update-github-env.sh <staging|prod>` mit identischen Variablennamen angelegt (`AWS_REGION`, `ARTIFACT_BUCKET`, `FRONTEND_BUCKET`, `FRONTEND_URL`, `CONSOLE_URL`, `VERSION_URL`, `INSTANCE_ID`); alte Repository-Variablen entfernt.
- Aufteilung in Environment Variables, Environment Secrets und Repository Secrets sowie Umgang mit neu aufgebauten Umgebungen in [deployment.md](deployment.md) dokumentiert.
- `.github/workflows/deploy.yml` deployt bei Tags `v*` automatisch auf `environment: staging` (inkl. URL `vars.FRONTEND_URL`).
- `.github/workflows/env-check.yml` (`workflow_dispatch`) zeigt ohne Secrets getrennte Werte pro Environment:
  - `staging`: [Run 48280502361](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/48280502361) (`INSTANCE_ID=i-08137a523d3c64711`, `VERSION_URL=http://184.34.42.202:7682/version`)
  - `prod`: [Run 48280510145](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/48280510145) (`INSTANCE_ID=i-01b819a8e72d29d30`, `VERSION_URL=http://32.187.27.199:7682/version`)
  - Release & Staging-Deploy `v1.7.0`: [Release 48280497525](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/48280497525), [Deploy 48280497305](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/48280497305) → `staging` automatisch auf `1.7.0`, `prod` blieb zunächst auf `1.5.0`.
  - Manueller `prod`-Deploy: `sh ops/deploy-release.sh 1.7.0 both prod` → beide Umgebungen laufen auf `1.7.0` (`staging` mit `STAGING`-Banner, `prod` ohne Banner).

### Teil 5 – Unterschiede zwischen `staging` und `prod`

- **Kein SSH von aussen auf `prod`:** `allow_ssh = false` lässt Port 22 auf `prod` weg (`dynamic "ingress"`).
- **Sichtbares `STAGING`-Banner aus Konfiguration:** `config.js.tftpl` setzt `environment` (`staging` bzw. `prod`), `frontend/app.js` blendet bei `environment !== "prod"` das orangefarbene Banner ein – das Frontend-Artefakt bleibt identisch.
- **Wiederherstellbare Frontend-Dateien auf `prod`:** `enable_frontend_versioning = true` aktiviert `aws_s3_bucket_versioning` auf dem `prod`-Website-Bucket.
- **Konfigurierbare Instanzgrösse:** `instance_type` pro Umgebung über `terraform.tfvars` wählbar (derzeit beide `t3.micro`).
- **Löschschutz auf `prod` (`lifecycle { prevent_destroy }`):** In OpenTofu verlangt `lifecycle { prevent_destroy }` ein statisches Literal (`true`/`false`), keine Variable. Im gemeinsamen Modul würde `prevent_destroy = true` daher auch `staging` beim Abbau blockieren. Lösung: **`disable_api_termination = var.termination_protection`** (`true` auf `prod`, `false` auf `staging`) – damit schützt die AWS-API selbst die `prod`-Instanz, während `staging` weiter zerstörbar bleibt.
