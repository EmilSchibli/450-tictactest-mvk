# Deployment

OpenTofu baut die leere Maschine und die Website. Welche Version läuft, steht nicht in OpenTofu. Ein neues Release braucht kein `tofu apply` und keine neue Instanz.

Das IaC-Projekt lag nicht in diesem Repository. `infra/` enthält deshalb die Instanz aus dem IaC-Auftrag und die Erweiterung für die Web-Konsole.

## Warum das Jar nicht in user_data steht

`user_data` läuft beim ersten Start. Liegt das Jar dort, bleibt eine neue Version liegen, bis die Instanz neu entsteht. `user_data_replace_on_change = true` würde die Instanz bei jeder Versionsänderung zerstören. Die Adresse und die laufende Partie hängen dann am Release. Das ist die Kopplung, die dieser Auftrag trennt.

Die Instanz liest `s3://<artifact-bucket>/current`. Darin steht nur `X.Y.Z`. Jar und `tictactest-webconsole-X.Y.Z.zip` liegen unter `releases/X.Y.Z/`. Der Dienst holt genau diese Dateien, bevor er startet. Nach einem Neustart ist `current` noch dieselbe Datei, also startet dieselbe Version.

GitHub direkt von der Instanz wäre auch möglich, solange das Repo öffentlich ist. Wird es privat, braucht die Instanz einen Token. Den legen wir nicht auf die Platte. Der private Bucket und `LabInstanceProfile` kommen ohne Access Key aus. Die Rolle existiert im Lab schon. Ein `resource "aws_iam_role"` ist im Learner Lab verboten.

## Was nie in den öffentlichen Bucket darf

Der Website-Bucket ist weltweit lesbar. Dort liegen nur die statischen Seiten: HTML, CSS, JS, `version.txt` und `config.js`.

Nicht dort: das Jar, das Startskript, `version-server.py`, SSH-Schlüssel, AWS-Zugangsdaten, der State, der Inhalt des Artefakt-Buckets.

`config.js` schreibt OpenTofu mit der Elastic IP. Das Release-Zip enthält die lokale Adresse `127.0.0.1`. Der Deploy kopiert zuerst die `config.js` aus dem Bucket über die Datei aus dem Zip und synchronisiert erst dann. Ein späteres Frontend-Release überschreibt die Adresse der Instanz nicht.

## Ports

| Port | Wer | Warum |
|---|---|---|
| 22 | nur `ssh_cidr` | Deploy und Fehlersuche per SSH |
| 7681 | Browser | ttyd. Die Seite auf S3 bettet diese Adresse ein |
| 7682 | Browser und Pipeline | `GET /version` |
| 443 raus | die Instanz | Corretto, ttyd, S3, SSM |
| 53 UDP raus | die Instanz | DNS |

Port 80 auf der Instanz bleibt zu. Die Seite kommt von S3.

Die Default-Route-Tabelle im Lab hatte kein Ziel für `0.0.0.0/0`, obwohl das Internet Gateway schon hing. Ohne `aws_route.public` kommt die Instanz nicht ins Netz: SSH läuft ins Timeout, `dnf` bleibt hängen, SSM registriert sich nicht. Die Instanz hängt von dieser Route ab, damit der erste Start das Netz schon hat.

## Speicher

`t3.micro` hat 1 GB. Jeder Tab startet eine JVM (`-Xmx64m`) plus den Rest der JVM. Zwei bis drei gleichzeitige Partien passen, mehr verdrängt der Speicher.

## Outputs

Öffentlich und kein Geheimnis: `frontend_url`, `console_url`, `version_url`, `public_ip`.

Nur für das Deployment, nicht geheim, aber nicht auf die Webseite: `instance_id`, `artifact_bucket`, `frontend_bucket`, `aws_region`.

Geheim und nicht im Git: der private SSH-Schlüssel, die AWS-Session-Keys aus dem Lab, `infra/terraform.tfvars`, `*.tfstate`.

## Infrastruktur anlegen

Im Lab die Zugangsdaten in die Shell legen. Nicht ins Repo schreiben.

```sh
cd infra
cp terraform.tfvars.example terraform.tfvars
```

In `terraform.tfvars`: Region des Labs, `key_name` aus dem IaC-Auftrag, `ssh_cidr` als die eigene öffentliche Adresse mit `/32`.

```sh
tofu init
tofu plan
tofu apply
```

Danach existieren Instanz, feste IP und leere Buckets. `config.js` liegt schon im Website-Bucket. Der Dienst ist enabled und startet noch nichts Sinnvolles, weil `current` fehlt.

Das Learner Lab verbietet `s3:GetBucketObjectLockConfiguration`. Die Ressource `aws_s3_bucket` liest das bei jedem Plan und scheitert. Deshalb legt OpenTofu die Buckets mit der AWS-CLI an und verwaltet danach Policy, Website und `config.js`. Die Seite muss öffentlich lesbar sein, sonst sieht der Browser sie nicht.

## Release von Hand

Release A ist `1.1.0`.

```sh
sh ops/deploy-release.sh 1.1.0
```

Das Script lädt nur die drei Assets von GitHub, kopiert Jar und Webconsole-Zip in den privaten Bucket, schreibt `current` und startet den Dienst neu. Es wartet, bis der SSM-Befehl fertig ist, und bricht mit der Ausgabe der Instanz ab, wenn der Neustart scheitert. Danach legt es das Frontend hoch. `version_url` und `frontend_url/version.txt` müssen beide `1.1.0` sagen.

Im Browser die `frontend_url` öffnen und eine Partie spielen.

Wenn SSM im Lab verweigert wird, dieselbe Wirkung per SSH:

```sh
ssh -i <privater-schluessel> ec2-user@$(tofu -chdir=infra output -raw public_ip) sudo systemctl restart tictactest
```

SSM ist der Weg für die spätere Pipeline. Der Befehl geht über HTTPS, die Instanz nimmt ihn mit `LabInstanceProfile` an. Port 22 bleibt zu, und es liegt kein privater Schlüssel im Workflow. Die Runner-Adresse von GitHub Actions wechselt, deshalb passt sie nicht in `ssh_cidr`. SSH zeigt die Ausgabe direkt und hilft, wenn der Agent noch nicht online ist. Dafür muss der Schlüssel auf dem Rechner liegen, der den Befehl schickt.

### Zweiter Release, ohne neue Infrastruktur

Eine sichtbare Änderung nur im Frontend, zum Beispiel ein Satz in `frontend/index.html`. Abschnitt in `CHANGELOG.md`, Commit, Tag `v1.2.0`, warten bis der Release die drei Assets hat.

```sh
tofu -chdir=infra plan
sh ops/deploy-release.sh 1.2.0
```

Am 25. November 2026 zeigte `tofu plan` keine Änderung. Die Instanz blieb `i-0b6ad65259d45cf83`, die Adresse `184.32.11.203`. `sh ops/deploy-release.sh 1.2.0` lief ohne `tofu apply`. Die Seite zeigte den neuen Satz, Backend `1.2.0` und Frontend `1.2.0`. `config.js` zeigte weiter auf `184.32.11.203`.

## Teil 4

Die Versuche liefen am 25. November 2026 im Learner Lab, Konto `944243916503`, Region `us-west-2`.

1. Die Lab-Session selbst wurde nicht beendet. Das würde die Zugangsdaten ungültig machen, und die weiteren Versuche wären stehen geblieben. Was die Session mit der Maschine macht, ist Stop und Start. Genau das ist gelaufen, während `1.2.0` aktiv war. Vorher und nachher: Elastic IP `184.32.11.203`, Instanz `i-0b6ad65259d45cf83`. Im gestoppten Zustand zeigte die Adresse dieselbe IP. Nach dem Start antwortete `http://184.32.11.203:7682/version` beim ersten Abruf mit `1.2.0`. Es gab keinen Deploy-Befehl dazwischen. systemd startet den enabled Dienst, `fetch.sh` liest dasselbe `current`.

2. In `infra/templates/tictactest.service` stand testweise `Environment=TICTACTEST_NOTE=teil4`. Diese Datei steckt in `user_data`. `tofu plan` dazu:

```
# aws_instance.web will be updated in-place
id = "i-0b6ad65259d45cf83"
~ user_data = (alter Hash) -> (neuer Hash)
~ public_ip = "184.32.11.203" -> (known after apply)
Plan: 0 to add, 1 to change, 0 to destroy.
```

Die Elastic IP war nicht im Plan. Die Instanz wird nicht ersetzt, weil `user_data_replace_on_change` falsch ist. Der Plan wurde nicht angewendet, die Zeile ist wieder weg. Adresse und Version blieben `184.32.11.203` und `1.2.0`. `user_data` läuft nur beim ersten Start. Eine angewendete Variable landet in den gespeicherten User Data und erscheint in der laufenden Unit erst, wenn die Unit-Datei neu geschrieben oder die Instanz ersetzt wird. Eine App-Version ändert `user_data` nicht.

3. `tofu destroy` hat 12 Ressourcen gelöscht, danach `tofu apply` 12 neue angelegt.

| | vorher | nachher |
|---|---|---|
| öffentliche IP | `184.32.11.203` | `32.184.161.188` |
| Instanz | `i-0b6ad65259d45cf83` | `i-07c5ac3482c360423` |
| Elastic IP | `eipalloc-0ad345d94fbf6d340` | `eipalloc-0389c8dcb2300bc40` |
| Security Group | `sg-0086fe2640d26f645` | `sg-0ec1abcb0427c6720` |
| Artefakt-Bucket | `tictactest-artifacts-944243916503` | derselbe Name, leerer neuer Bucket |
| Website-Bucket | `tictactest-frontend-944243916503` | derselbe Name, leerer neuer Bucket |
| `frontend_url` | unverändert, der Name hängt an der Konto-ID | gleich |

`current`, beide Jars und die Website-Dateien waren weg. `config.js` enthielt die neue IP. Der Dienst war enabled und inactive. `sh ops/deploy-release.sh 1.2.0` hat dieselbe Version wieder hingestellt. Die Seite zeigt Backend `1.2.0` und Frontend `1.2.0`, das Terminal nimmt den Zug `4` an. Bis zu diesem Deploy lief kein Spiel.

## Secrets

Die Pipeline deployt ein fertiges Release. Sie legt keine Infrastruktur an und liest den OpenTofu-State nicht. Dafür braucht sie drei kurzlebige Lab-Werte und ein paar Namen, die keine Geheimnisse sind.

Die Lab-Session liefert `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` und `AWS_SESSION_TOKEN`. Die gelten nur für diese Session, bei uns etwa drei Stunden, und sterben beim Beenden des Labs. Eine neue Session erzeugt neue Werte. Im Learner Lab darf man keine eigene IAM-Rolle anlegen, deshalb gibt es hier keinen langlebigen Schlüssel.

Diese drei Werte sind GitHub **Secrets**. Ein Secret ist verschlüsselt, in der Oberfläche nur schreibbar und in Logs maskiert. Wer das Repo schreiben darf, kann es benutzen und ersetzen, den alten Wert aber nicht wieder anzeigen. Ein Secret steht nicht im Repository, nicht in der Workflow-Datei und wird von keinem Befehl ausgegeben.

Alles andere sind GitHub **Variables**, weil es keine Zugangsdaten sind und in den Outputs schon als nicht vertraulich gilt:

| Variable | Beispiel aus diesem Lab | Wann sie sich ändert |
|---|---|---|
| `AWS_REGION` | `us-west-2` | bleibt |
| `ARTIFACT_BUCKET` | `tictactest-artifacts-944243916503` | bleibt, der Name enthält die Konto-ID |
| `FRONTEND_BUCKET` | `tictactest-frontend-944243916503` | bleibt |
| `FRONTEND_URL` | die S3-Website dieses Buckets | bleibt |
| `INSTANCE_ID` | `i-07c5ac3482c360423` | bei `tofu destroy` und neuem `apply` |
| `VERSION_URL` | `http://32.184.161.188:7682/version` | wenn die Elastic IP neu ist |

Variables sind im Klartext lesbar und dürfen in Logs erscheinen. Nach `tofu destroy` und `tofu apply` müssen `INSTANCE_ID` und `VERSION_URL` in GitHub angepasst werden, sonst trifft der Neustart die alte Instanz. Danach deployt man dieselbe Version noch einmal.

Läuft ein Release mit abgelaufenem Token, lehnt AWS den Aufruf ab. Der Job wird rot, die Fehlermeldung nennt den abgelaufenen Token. `current` bleibt unangetastet, wenn die Prüfung der Identität vor dem Schreiben passiert. Die laufende Version bleibt damit stehen. Danach eine neue Lab-Session starten, die drei Secrets ersetzen und denselben Workflow noch einmal starten.

Der Deploy startet nur bei einem Tag `v*` und bei einem manuellen Lauf. Ein Pull Request, auch von einem Fork, startet ihn nicht und bekommt die Secrets nicht. Forks erhalten Secrets von diesem Repo nicht. In Logs tauchen die Werte nur auf, wenn ein Befehl sie selbst ausgibt. Das Script gibt sie nicht aus. Nach jedem Lauf die Log-Ausgabe darauf prüfen.

Wird ein Session-Token öffentlich, kann jemand bis zum Session-Ende tun, was `LabRole` erlaubt: in die Buckets schreiben, den Dienst neu starten, weiter im Lab arbeiten. Der Schlüssel ist danach tot. Reaktion: Lab-Session beenden, neue Session starten, die drei Secrets ersetzen, in S3 nach unerwarteten Objekten sehen und die letzte bekannte Version wieder deployen. Der private SSH-Schlüssel liegt nicht in GitHub. Ihn beträfe das nicht.

In einem festen Konto ohne Lab-Sperre wäre der Weg OIDC. GitHub Actions holt für den Lauf ein kurzlebiges Token. AWS vertraut dem GitHub-OIDC-Provider und einer Rolle, deren Trust nur dieses Repository und nur Tags `v*` zulässt. Der Workflow nimmt die Rolle an und speichert keinen Schlüssel. Das Token gilt Minuten und nur für diese Rolle. Hier ist das nicht möglich, weil das Lab keine eigene Rolle erlaubt.

### GitHub Environments (staging und prod)

Seit Auftrag 324-2 liegen die umgebungsabhängigen Zielwerte nicht mehr auf Repository-Ebene, sondern getrennt in den GitHub Environments **`staging`** und **`prod`** mit identischen Variablennamen:

| Kategorie | Ebene in GitHub | Werte | Begründung |
|---|---|---|---|
| **Environment Variables** | `staging` und `prod` (identische Namen) | `AWS_REGION`, `ARTIFACT_BUCKET`, `FRONTEND_BUCKET`, `FRONTEND_URL`, `CONSOLE_URL`, `VERSION_URL`, `INSTANCE_ID` | Keine Geheimnisse; unterscheiden sich pro Umgebung und dürfen beim Debuggen im Log sichtbar sein. |
| **Environment Secrets** | `staging` bzw. `prod` (bei Bedarf) | Aktuell keine (Deploy nutzt AWS SSM statt SSH). Bei SSH/SCP-Deploy läge hier pro Umgebung ein eigener `SSH_PRIVATE_KEY`. | Pro Umgebung getrennt, damit ein Job mit `environment: staging` nie auf `prod` zugreifen kann. |
| **Repository Secrets** | Repository-Ebene (für alle Umgebungen) | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`, `DEPLOY_KEY` | Im AWS Learner Lab laufen `staging` und `prod` im selben Konto mit denselben temporären Session-Credentials. In getrennten AWS-Konten würden diese pro Environment (oder per OIDC-Role-ARN pro Environment) getrennt. |
| **Nie in GitHub** | Lokal / ausgeschlossen (`.gitignore`) | `*.tfstate`, `*.tfstate.*`, `*.tfvars`, privater SSH-Schlüssel (`.pem`), `~/.aws/credentials` | Gehören weder ins Repository noch in Workflow-Logs. |

**Nach `tofu destroy` und `tofu apply` einer Umgebung:**
Dabei ändern sich `INSTANCE_ID`, `CONSOLE_URL` und `VERSION_URL` (neue Elastic IP). Die Bucket-Namen (`ARTIFACT_BUCKET`, `FRONTEND_BUCKET`, `FRONTEND_URL`) und `AWS_REGION` bleiben gleich, werden aber trotzdem mit synchronisiert. Damit kein Wert vergessen geht und nichts im falschen Environment landet, liest `sh infra/update-github-env.sh <staging|prod>` alle Outputs direkt aus `tofu -chdir=infra/envs/<env> output -raw` und schreibt sie gebündelt in das jeweilige GitHub Environment.

Die ehemaligen umgebungsbezogenen Repository-Variables wurden entfernt. `.github/workflows/deploy.yml` verwendet für `backend` und `frontend` ausdrücklich `environment: { name: staging, url: ${{ vars.FRONTEND_URL }} }`. Der manuelle Prüf-Workflow `.github/workflows/env-check.yml` gibt ohne Secrets aus, dass `staging` und `prod` unterschiedliche Variablen liefern.

## Was sich seit dem letzten Release geändert hat

`ops/release-changes.sh vX.Y.Z` vergleicht den Tag mit dem vorherigen Release-Tag und gibt aus, ob Backend und Frontend deployt werden. Der vorherige Tag ist die Grenze, weil ein Release alle Commits seit dieser Grenze enthält. Der jüngste Commit davon ist nur ein Teil.

Der `paths`-Filter von GitHub Actions entscheidet, ob ein Workflow überhaupt startet, und kennt nur die Dateien des Push-Events. Ein Tag trägt die Spanne seit dem letzten Release nicht. Ein manueller Lauf hat gar keine geänderte Dateiliste. Der Job rechnet den Unterschied mit `git diff --name-only` selbst aus und braucht dafür die ganze History (`fetch-depth: 0`).

| Pfad | Teil | Warum |
|---|---|---|
| `src/main/`, `build.gradle`, `settings.gradle`, `gradle/`, Wrapper | Backend | ändert das Jar |
| `ops/start-webconsole.sh`, `ops/version-server.py` | Backend | liegen im Webconsole-Zip und starten mit dem Dienst |
| `frontend/` | Frontend | die statische Seite |
| Tests, Doku, `infra/`, Workflows, `ops/deploy-release.sh` | keins | ändert die laufende Seite nicht |

Eine Datei aus beiden Gruppen deployt beide Teile. Der erste Release hat keinen vorherigen Tag. Dann gelten beide Teile als geändert.

Gegen die vorhandenen Tags:

```text
v1.0.0  previous=none    backend=true   frontend=true
v1.1.0  previous=v1.0.0  backend=true   frontend=true
v1.2.0  previous=v1.1.0  backend=false  frontend=true
```

`v1.2.0` hat nur `frontend/index.html` und das Changelog geändert. Das Backend wäre stehen geblieben. Ein Push auf `main` deployt nichts. `.github/workflows/deploy.yml` startet bei einem Tag `v*` und von Hand über `workflow_dispatch`. Der Tag stösst zuerst den Release-Workflow an. Der Deploy wartet, bis die Assets dieses Releases abrufbar sind, und lädt genau diese Dateien. Ein Release, das der Release-Workflow mit dem eingebauten Token anlegt, startet in GitHub keinen weiteren Workflow. Deshalb hängt der Deploy am Tag und nicht am Ereignis `release`.

## Pipeline

```sh
sh ops/deploy-release.sh 1.2.0 both
sh ops/deploy-release.sh 1.2.0 backend
sh ops/deploy-release.sh 1.2.0 frontend
```

Ohne zweiten Argument deployt das Script beide Teile. Lokal liest es die Ziele aus `tofu output`. In GitHub Actions kommen sie aus Variables. `tofu apply` kommt in der Pipeline nicht vor.

Zuerst `aws sts get-caller-identity` und `head-bucket`. Schlägt das fehl, schreibt das Script weder `current` noch die Website. Eine beendete Lab-Session macht den Job rot, bevor eine neue Nummer nach `current` kommt.

Das Backend lädt Jar und Webconsole-Zip aus dem Release, legt sie unter `releases/X.Y.Z/` ab, schreibt `current` zuletzt und startet den Dienst neu. Danach muss `VERSION_URL` genau diese Nummer liefern, sonst ist der Job rot. Das Frontend packt das Frontend-Zip aus, kopiert die `config.js` aus dem Bucket über die Datei aus dem Zip, setzt die Zeitstempel der Dateien auf jetzt und synchronisiert mit `--delete`. `sync` lässt eine gleich grosse Datei liegen, wenn die Kopie im Bucket neuer ist. Genau das passiert bei einem Rollback, deshalb reicht der Zeitstempel aus dem Zip nicht. `version.txt` auf der Website muss die neue Nummer sein.

Zwei Läufe teilen sich die Gruppe `deploy`. Der zweite wartet, bis der erste fertig ist.

Wer während des Neustarts gerade spielt, verliert die Partie. ttyd und die JVM enden mit dem Dienst. Neu laden startet eine neue Partie. Verhindern liesse sich das mit einer zweiten Instanz und einem Wechsel der Adresse erst nach dem erfolgreichen Start. Das bauen wir nicht.

Nach einem Neustart der Maschine liest `fetch.sh` weiter `s3://…/current`. Die Nummer steht nicht in der Instanz fest.

Löscht das Frontend-Deployment die `config.js` aus der Infrastruktur, zeigt das Zip auf `127.0.0.1`. Die Seite lädt, das Spiel im iframe nicht. Das Script bricht ab, wenn das Kopieren aus dem Bucket scheitert, und synchronisiert erst danach. Die Datei im Upload ist damit die aus OpenTofu, nicht die aus dem Zip.

```mermaid
flowchart LR
  tag[Tag vX.Y.Z auf main] --> rel[Release-Workflow baut die Assets]
  rel --> det[Vergleich mit dem vorherigen Tag]
  det --> be[Backend: Jar aus dem Release, current, Neustart, GET /version]
  det --> fe[Frontend: Zip aus dem Release, config.js behalten, sync]
  be --> live[Laufende Seite]
  fe --> live
```

Ein manueller Lauf deployt beide Teile einer schon veröffentlichten Version. Damit holt man eine ältere Version zurück oder setzt nach `tofu destroy` dieselbe Version wieder auf.

## Umgebungen

Seit Auftrag 324-1/324-2 gibt es neben `dev` (lokal) zwei getrennte Cloud-Umgebungen (`staging` und `prod`), aufgebaut aus demselben OpenTofu-Modul `infra/modules/tictactest` mit getrennten States in `infra/envs/staging/` und `infra/envs/prod/` (siehe [Umgebungskonzept](environments.md)).

Gleich bleiben AMI, Instanztyp (`instance_type` pro Umgebung konfigurierbar), Ports `7681`/`7682`, `tictactest.service` und der Deploy-Ablauf (`ops/deploy-release.sh`). Unterschiedlich sind IP, Instanz-ID, Bucket-Namen, `config.js` (inkl. `environment` für das `STAGING`-Banner), sowie die Härtung auf `prod` (`allow_ssh = false`, S3-Versionierung, `disable_api_termination = true`).

Ein Release wird einmal gebaut (`build once, deploy many`). Ein Tag `v*` deployt automatisch nach `environment: staging` und wartet danach im `Promotion Gate (prod)` sowie über den Required Reviewer auf die Freigabe für `prod` (Auftrag 324-3). `ops/release-changes.sh` vergleicht seit Auftrag 324-3 gegen die **auf der jeweiligen Zielumgebung laufenden Versionen** (Backend und Frontend getrennt), sodass `prod` beim Überspringen oder beim Hotfix genau die fehlenden Änderungen ohne Neubau erhält.

## Nachweise

Die Läufe sind vom 25. November 2026.

| Fall | Lauf | Ergebnis |
|---|---|---|
| Push auf `main` ohne Tag | [CI zum Workflow-Commit](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45593783224) | CI lief, Deploy nicht |
| Nur Backend, `v1.3.0` | [Deploy](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45595649161) | Backend grün, Frontend übersprungen. Danach Backend `1.3.0`, Frontend `1.2.0` |
| Nur Frontend, `v1.4.0` | [Deploy](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45596137170) | Frontend grün, Backend übersprungen. Backend blieb `1.3.0`, Frontend `1.4.0`, Hintergrund `rgb(217, 228, 245)` |
| Beides, `v1.5.0` | [Deploy](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45598317875) | Beide Jobs grün. Die Seite zeigte den Satz von 1.5.0 und beide Nummern `1.5.0` |
| Rollback auf `1.2.0` | [erster Versuch](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45597119378), danach [zweiter](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45598080445) | Der erste liess `version.txt` auf `1.4.0`, weil `sync` gleich grosse ältere Dateien überspringt. Nach dem `touch` waren Backend und Frontend `1.2.0`, `config.js` zeigte weiter auf `32.184.161.188` |
| Abgelaufene Lab-Session | [Deploy 1.6.0](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45598693885) und [erneuter Deploy 1.5.0](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45609380758) | Beide rot mit `AccessDenied` und der Policy `voc-cancel-cred`. Der Upload scheiterte, bevor `current` geschrieben wurde. `version.txt` blieb `1.5.0` |
| Neue Lab-Session, `1.5.0` | [Deploy](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45610477306) | Beide Jobs grün, nachdem die drei Secrets ersetzt waren. Seite und `GET /version` zeigten `1.5.0` |
| Kaputter Release `1.6.0` | [Deploy](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45610766049) | Frontend grün um 12:08:01 UTC, die Seite zeigte kurz Frontend `1.6.0`. Backend rot um 12:09:04 UTC: `backend is '', expected 1.6.0`. Port 7682 nahm seit 12:07:59 UTC keine Verbindung mehr an |
| Zurück auf `1.5.0` | [Deploy](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45611083364) | Gestartet 12:09:31 UTC, beide Nummern wieder `1.5.0` um 12:10:26 UTC, Lauf grün um 12:10:41 UTC |
| Nach `tofu destroy` und `apply` | [Deploy 1.5.0](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/45611985938) | Neue Instanz, derselbe Release. Beide Jobs grün. `tofu plan` danach ohne Änderung |

`v1.3.0` ist der Backend-Release, nicht der erste Tag nach `v1.2.0` in der geplanten Reihenfolge Frontend dann Backend. Zwischen `v1.2.0` und diesem Tag lagen schon die Startskripte. Der erste Tag danach wäre sonst immer auch ein Backend-Deploy gewesen. `v1.4.0` ist danach nur das Frontend.

`v1.6.0` bricht das Startskript mit Absicht ab. `main` enthält den Abbruch nicht mehr. Der Tag `v1.6.0` enthält ihn noch. Der erste Versuch scheiterte an der beendeten Lab-Session, bevor das Jar hochgeladen war. Mit neuen Secrets hat `systemctl restart` den Dienst neu gestartet, der Prozess ist sofort beendet, und die HTTP-Prüfung hat den Lauf rot gemacht. Von der ersten verweigerten Verbindung bis zur wieder erreichbaren Version `1.5.0` vergingen 2 Minuten 27 Sekunden. Davon hat die Prüfung selbst bis 12:09:04 UTC gebraucht. Der anschliessende Deploy hat die spielbare Version um 12:10:26 UTC wieder gemeldet.

`tofu destroy` hat 12 Ressourcen entfernt, `tofu apply` hat 12 neu angelegt. Die Bucket-Namen und `FRONTEND_URL` sind gleich geblieben. Neu sind die Instanz `i-03ef3920bdfaa4b41`, die Elastic IP `16.146.174.142` und die Security Group `sg-0c8043ec50259abdc`. Vorher waren es `i-07c5ac3482c360423` und `32.184.161.188`. In GitHub mussten nur `INSTANCE_ID` und `VERSION_URL` geändert werden. `config.js` kommt aus OpenTofu und zeigt auf `http://16.146.174.142:7681`. Der Deploy von `1.5.0` hat diese Datei nicht überschrieben. Die Seite zeigt beide Nummern `1.5.0`.

---

## Promotion nach prod, Smoke-Tests und Hotfix (Auftrag 324-3)

### Promotion-Ablauf und Schutz von `prod`

```mermaid
flowchart LR
  rel["Release v* (GitHub Release)"] --> stg["Deploy & Check (staging)"]
  stg --> smokeStg["ops/smoke-test.sh + ops/env-checks.sh"]
  smokeStg --> gate["Promotion Gate (prod)"]
  gate --> rev{"Required Reviewer (prod, Tag v*)"}
  rev -->|Approve| prd["Deploy & Check (prod)"]
  prd --> smokePrd["ops/smoke-test.sh + ops/env-checks.sh"]
```

- **Schutz von `prod`:** Das GitHub Environment `prod` verlangt den Required Reviewer (`EmilSchibli`) und erlaubt Deployments ausschliesslich von Tags nach dem Muster `v*` (damit funktionieren auch Hotfix-Tags `vX.Y.Z` ab `hotfix/*`, aber keine Branch-Pushes von `main`). Alle Ziel-URLs, Bucket-Namen und Instanz-IDs stammen aus dem jeweiligen GitHub Environment, die Session-Keys aus Repository Secrets.
- **Unveränderte Artefakte (*build once, deploy many*):** `deploy-prod` lädt exakt die veröffentlichten Release-Dateien (`tictactest-X.Y.Z.jar`, `tictactest-webconsole-X.Y.Z.zip`, `tictactest-frontend-X.Y.Z.zip`) vom GitHub Release – es wird nichts neu kompiliert.
- **Umgebungsbezogene Änderungserkennung:** `ops/release-changes.sh vX.Y.Z <running_be> <running_fe>` vergleicht den Ziel-Tag getrennt gegen die aktuell auf der Zielumgebung laufende Backend- und Frontend-Version. Überspringt `prod` einen Release, holt es beim nächsten freigegebenen Release automatisch beide Teile nach.
- **Getrennte Parallelität:** `deploy-staging` (`concurrency: deploy-staging`) und `deploy-prod` (`concurrency: deploy-prod`) blockieren jeweils nur parallele Deployments auf **derselben** Umgebung, während verschiedene Umgebungen gleichzeitig laufen dürfen.
- **Smoke-Tests & Umgebungsprüfungen:** Nach jedem Deployment auf `staging` und `prod` laufen schreibgeschützt `ops/smoke-test.sh` (Frontend-HTML + `#terminal`-iframe, `/version.txt`, `config.js`-URLs, `ttyd` `/` & `/token` HTTP 200, Backend `/version` + CORS) und `ops/env-checks.sh` (Banner-Config, S3 ohne Jar-/State-Leak, Port 22 auf `prod` geschlossen, JAR-SHA256-Vergleich zwischen Release und EC2 per SSM). Fehler brechen den Workflow ab; der Markdown-Report (`env-check-report-<env>-<version>.md`) wird auch bei Fehlern als Artefakt hochgeladen.
- **Manueller Deploy & Abgelehnte Releases:** `workflow_dispatch` erlaubt `version` und `target` (`staging` oder `prod`). `Promotion Gate (prod)` prüft sowohl bei automatischen als auch bei manuellen Läufen auf `Pre-Release`, auf `STATUS: REJECTED` im Release-Text (blockiert auch nach dem *Approve* noch einmal in `deploy-prod`) sowie auf ein historisch erfolgreiches `staging`-Deployment desselben Tags.

### Umgang mit abgelaufenen AWS-Learner-Lab-Credentials bei verzögerter `prod`-Freigabe

Zwischen automatischem `staging`-Deployment und manueller `prod`-Freigabe können Stunden oder Tage vergehen. Läuft die ca. 4-stündige Learner-Lab-Session in dieser Zeit ab, hinterlegt AWS die Deny-Policy `voc-cancel-cred` und stoppt laufende EC2-Instanzen.

- **Verhalten in der Pipeline:** `deploy-prod` führt direkt zu Beginn einen `AWS session check` aus (`aws sts get-caller-identity` **und** `aws s3api head-bucket --bucket "$ARTIFACT_BUCKET"` – letzteres ist nötig, weil `sts get-caller-identity` auch unter `voc-cancel-cred` noch Exit-Code `0` liefert). Schlägt die Prüfung fehl, bricht der Job ab, bevor `s3://.../current` oder der Frontend-Bucket verändert werden. Die produktive Umgebung bleibt unverändert auf der bisherigen Version.
- **Vorgehen zur Behebung:**
  1. AWS Learner Lab neu starten und neue `[default]`-Credentials holen.
  2. Die drei GitHub Repository Secrets (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`) aktualisieren.
  3. Gestoppte EC2-Instanzen (`staging` und `prod`) wieder starten und warten, bis SSM `PingStatus=Online` meldet.
  4. Nur den fehlgeschlagenen `deploy-prod`-Job über *Re-run failed jobs* neu ausführen – die gebauten Artefakte bleiben unverändert und `staging` wird nicht unnötig neu deployt.

### Prüfung der 4 Vermutungen aus Auftrag 324-1

1. **`release.yml` auf Hotfix-Branches:** Die bisherige Prüfung `git merge-base --is-ancestor "$GITHUB_SHA" origin/main` schlug bei Tags auf `hotfix/*` fehl. Anpassung: `release.yml` akzeptiert Tags auf `origin/main` **oder** `origin/hotfix/*`.
2. **Änderungserkennung beim Hotfix-Tag:** `ops/release-changes.sh` im alten 1-Argument-Modus hätte gegen den letzten Git-Tag verglichen (z. B. `v1.12.0` auf `main` statt `v1.10.0` auf `prod`). Anpassung: Im Pipeline-Modus (`vX.Y.Z <running_be> <running_fe>`) wird direkt gegen den laufenden Stand von `staging` bzw. `prod` verglichen.
3. **GitHub `Latest`-Flag:** GitHub markiert einen frisch erstellten Release standardmässig als *Latest*, selbst bei kleinerer Versionsnummer. Anpassung: `release.yml` sortiert alle `vX.Y.Z`-Tags mit `sort -V` und setzt `--latest=false`, wenn der Tag nicht der höchste SemVer-Tag ist (im Test `v1.10.1` bestätigt: `v1.12.0` blieb *Latest*). Für das EC2-Startskript `fetch.sh` spielt *Latest* zudem keine Rolle, weil die Instanz ausschliesslich `s3://<artifact-bucket>/current` liest.
4. **Changelog beim Rückmerge:** Beim Merge von `hotfix/v1.10.1` zurück in `main` entstand wie erwartet ein Merge-Konflikt am Dateianfang von `CHANGELOG.md` (beide Zweige hatten neue Abschnitte über `1.10.0` eingefügt). Der Konflikt wurde manuell so aufgelöst, dass alle Versionen (`1.12.0`, `1.11.0`, `1.10.1`, `1.10.0`) erhalten blieben.

### Hotfix-Notfallanleitung (Schritt für Schritt)

```sh
# 1. Laufenden prod-Stand prüfen und vom prod-Tag abzweigen
curl -fsS http://32.187.27.199:7682/version
git fetch origin --tags
git checkout -b hotfix/vX.Y.Z+1 vX.Y.Z

# 2. Regressionstest schreiben, der den Fehler vor dem Fix nachweist (muss ROT sein)
./gradlew test --no-daemon

# 3. Fix einbauen, Abschnitt ## X.Y.Z+1 - YYYY-MM-DD in CHANGELOG.md ergänzen, lokal prüfen (muss GRÜN sein)
./gradlew test --no-daemon

# 4. Hotfix-Branch, Tag und Release pushen (Release wird automatisch mit --latest=false gebaut)
git add <geaenderte-dateien> CHANGELOG.md
git commit -m "fix: <kurze beschreibung> (hotfix X.Y.Z+1)"
git push origin hotfix/vX.Y.Z+1
git tag vX.Y.Z+1
git push origin vX.Y.Z+1

# 5. Nach erfolgreichem staging-Smoke/Env-Check in GitHub Environments "prod" freigeben (Approve)
# 6. Live-Stand auf prod prüfen (darf nur den Fix enthalten, keine unfertigen main-Änderungen)
curl -fsS http://32.187.27.199:7682/version

# 7. Fix zurück nach main mergen (CHANGELOG-Konflikt sauber lösen) und Hotfix-Branch löschen
git checkout main
git merge hotfix/vX.Y.Z+1
./gradlew test --no-daemon
git push origin main
git branch -d hotfix/vX.Y.Z+1
git push origin --delete hotfix/vX.Y.Z+1

# 8. Regulären Release (vN+1.0.0 oder Patch) auf main taggen, damit staging wieder den aktuellen Gesamtstand hat
```

### Nachweise Auftrag 324-3 (Teil 5)

Die Läufe stammen vom 16. Dezember 2026 (`staging`: `i-08137a523d3c64711`, `prod`: `i-01b819a8e72d29d30`).

| Fall | Workflow-Läufe | `staging` vorher → nachher (BE / FE) | `prod` vorher → nachher (BE / FE) | Ergebnis |
|---|---|---|---|---|
| Push auf `main` ohne Tag (`8a13fdb`) | [CI 49737439369](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49737439369) | `1.7.0 / 1.7.0` → unverändert | `1.7.0 / 1.7.0` → unverändert | CI lief, `Deploy` startete nicht |
| **1. Normale Promotion (`v1.8.0`)** | [Deploy 48298717358](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/48298717358) | `1.7.0 / 1.7.0` → `1.8.0 / 1.8.0` | `1.7.0 / 1.7.0` → `1.8.0 / 1.8.0` | `staging` & `prod` identische JAR-SHA256: `edfefcbe1dde20963a856608a53e993e53c9d0e914ce9c59e9de4f62a9a92007` |
| **2a. Abgelehnter Release (`v1.9.0`)** | [Release 49737918758](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49737918758), [Deploy 49737918710](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49737918710), [Block-Test 49738714468](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49738714468) | `1.8.0 / 1.8.0` → `1.9.0 / 1.8.0` | `1.8.0 / 1.8.0` → `1.8.0 / 1.8.0` | Auf `prod` abgelehnt & `STATUS: REJECTED` gesetzt; manueller `workflow_dispatch` scheiterte rot in `Promotion Gate (prod)` |
| **2b. Überspringen (`v1.10.0`)** | [Release 49738865979](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49738865979), [Deploy 49738865958](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49738865958) | `1.9.0 / 1.8.0` → `1.9.0 / 1.10.0` (nur FE) | `1.8.0 / 1.8.0` → `1.10.0 / 1.10.0` (`backend=true`, `frontend=true`) | `prod` holte automatisch die Backend-Änderung aus `1.9.0` (`X-Release-Check: 1.9.0`) plus Frontend `1.10.0` nach |
| **3. Fehlgeschlagenes Gate (`v1.11.0`) & Recovery (`v1.12.0`)** | `v1.11.0`: [Release 49739507390](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49739507390), [Deploy 49739507554](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49739507554); `v1.12.0`: [Release 49739937336](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49739937336), [Deploy 49739937460](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49739937460) | `1.9.0 / 1.10.0` → `1.9.0 / 1.11.0` (Gate rot) → `1.9.0 / 1.12.0` (Recovery) | `1.10.0 / 1.10.0` → unverändert (`1.10.0 / 1.10.0`) | Fehlendes `#terminal`-iframe brach `Smoke tests (staging)` ab; `prod-gate` & `deploy-prod` übersprungen (keine Freigabe möglich); `v1.12.0` stellte `staging` wieder her |
| **4a. Hotfix (`v1.10.1` ab `v1.10.0`)** | [Release 49740308288](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49740308288), [Deploy 49740308412](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49740308412) | `1.9.0 / 1.12.0` → `1.10.1 / 1.10.1` | `1.10.0 / 1.10.0` → `1.10.1 / 1.10.0` (`backend=true`, `frontend=false`) | Regressionstest `HumanPlayerTest.givenWhitespaceInput_whenHumanPlays_thenTrimsAndReturnsMove` schlug vor dem Fix fehl (`NumberFormatException`), nach `.trim()` grün; `v1.12.0` blieb *Latest*; `prod` erhielt nur Backend `1.10.1` ohne `1.12.0`/WIP von `main` |
| **4b. Rückmerge & `v1.13.0` auf `staging`** | Merge `1059d4a`, [Release 49741139890](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49741139890), [Deploy 49741140007](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49741140007) | `1.10.1 / 1.10.1` → `1.10.1 / 1.13.0` | `1.10.1 / 1.10.0` → unverändert | Hotfix zurück nach `main` gemergt (`CHANGELOG`-Konflikt gelöst, Branch `hotfix/v1.10.1` gelöscht); `staging` hat den Hotfix-Backend-Stand plus neues Frontend `1.13.0` |
| **5. Rollback auf `prod` (`1.10.1` → `1.10.0`)** | [Rollback 49742130756](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49742130756) (`--ref v1.14.1`, `target=prod`, `version=1.10.0`) | `1.10.1 / 1.13.0` → unverändert | `1.10.1 / 1.10.0` → `1.10.0 / 1.10.0` | `prod` per manuellem `workflow_dispatch` & Freigabe innerhalb der Pipeline zurück auf `1.10.0`; `staging` blieb unberührt auf `1.10.1 / 1.13.0` |

**Hinweis zu Fall 5 (Erkenntnisse aus dem Live-Test):** Beim ersten Rollback-Versuch ([49741138701](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49741138701)) lehnte `Promotion Gate (prod)` `v1.10.0` fälschlich ab, weil GitHub neuere `staging`-Deployments über ältere legt und den Status älterer Deployments dabei auf `inactive` setzt (`3499a2b` prüft daher alle Status-Einträge auf historisches `success`). Beim zweiten Versuch ([49741562768](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49741562768)) wurde `deploy-prod` trotz grünem `Promotion Gate (prod)` übersprungen, weil GitHub Actions implizites `success()` transitiv über den übersprungenen `deploy-staging`-Job auswertet (`f2d9848` ergänzt explizites `always() && !cancelled() && ...` auf `deploy-prod`). Danach lief Rollback [49742130756](https://github.com/EmilSchibli/450-tictactest-mvk/actions/runs/49742130756) komplett grün durch.
