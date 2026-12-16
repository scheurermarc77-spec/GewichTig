# GewichTig für iPhone

Diese SwiftUI-App läuft ab iOS 17. Die separate Web-App bleibt unter [GitHub Pages](https://scheurermarc77-spec.github.io/GewichTig/) erreichbar.

## Vom Browser aufs iPhone

1. Öffne die Web-App genau dort, wo die Messungen sichtbar sind, etwa in Safari oder über das bisherige Home-Symbol. Lade unter «Einstellungen» die JSON-Sicherung herunter. Prüfe bei Bedarf beide Speicherorte.
2. Öffne in der nativen App «Einstellungen» und wähle «JSON einlesen · auch Web-App». Beim Zusammenführen bleiben bereits belegte Tage erhalten. Die alte Web-Sicherung enthält nur Gewichte. Richte das BMI-Profil separat ein.
3. Vergleiche unter «Einträge» den ältesten und jüngsten Eintrag und einige Werte. Behalte das Original bis zum erfolgreichen Vergleich. Bereits gelöschte Browserdaten kann die App ohne Sicherung nicht rekonstruieren.

## Speicherung und Datenschutz

- Die App schreibt lokal in eine geschützte Datei mit atomarem Austausch. Das Verzeichnis ist von Geräte-Backups ausgenommen. Bei Deinstallation gehen die rein lokalen Daten verloren. Erstelle vor einem Wechsel eine JSON-Sicherung. Diese enthält das BMI-Profil und die Messungen. Verwahre JSON und PDF geschützt, sie sind unverschlüsselt.
- Die App benötigt kein Konto. Sie übermittelt keine Messungen an GitHub oder einen eigenen Server. Die App-Sperre nutzt die Geräteauthentifizierung. Mitteilungen nennen kein Gewicht.
- Apple Health ist freiwillig. Nach Freigabe werden beim Öffnen der App sowie beim manuellen Abgleich Gewichtswerte eingelesen. Pro Tag zählt die letzte Messung. Lokale manuelle Einträge haben Vorrang. Die letzte verfügbare Körpergrösse kann im Profil übernommen werden.
- Mit «Health verbinden» werden neue und bearbeitete Gewichte gespeichert. Wähle «Verlauf und BMI übertragen», um auch frühere und aus JSON importierte Gewichtswerte sowie den BMI automatisch beim Öffnen, Speichern und Abgleichen zu ergänzen. Erlaube Lesen und Schreiben für Gewicht und BMI sowie Lesen der Grösse. Ohne Leserecht können Messungen anderer Apps nicht erkannt werden.
- Die App ergänzt fehlende Tage und lässt erkennbare abweichende ältere Health-Gewichte stehen. Eingelesene Health-Gewichte werden nicht zurückgeschrieben. Eine Tageskennung je Messart erlaubt Korrekturen eigener Einträge. Lokal erfasste Änderungen haben Vorrang.
- Heute verwendet die BMI-Berechnung die Profilgrösse, ersatzweise die Grösse aus Health vom selben Tag. Für frühere Tage gilt die damalige Messung aus Health. Erwachsene können beim Aktivieren erlauben, die Profilgrösse für Tage ohne Messung zu verwenden. Ohne passende Grösse entfällt der BMI. Für spätere Gewichtskorrekturen merkt sich die App die bei der Übertragung verwendete Grösse. Deaktivieren stoppt die Verlaufs- und BMI-Übertragung, lässt aber die normale Gewichtsverbindung bestehen.
- Lokal löschen ändert Health nicht. Eine lokal gelöschte Messung kann beim erneuten Import aus Health wieder erscheinen. Entferne für eine vollständige Löschung auch die Einträge in Health und vorhandene Exportdateien. Trennen beendet den Abgleich und verwirft offene Übertragungen. Widerrufe die Berechtigungen separat in Health.
- Die App berechnet den BMI mit der aktuellen Profilgrösse und der letzten Messung. Ab 20 Jahren gilt der [CDC-Referenzbereich](https://www.cdc.gov/bmi/adult-calculator/bmi-categories.html). Für 2 bis 19 Jahre enthält Curves.json die monatlichen Werte P5 und P85 aus den [CDC-Wachstumskurven](https://www.cdc.gov/growthcharts/cdc-data-files.htm). Bei dieser Altersgruppe gibt es kein Gewichtsziel. Der BMI ist eine Orientierung und ersetzt keine medizinische Beratung.

## Xcode und TestFlight

1. Öffne GewichTig.xcodeproj mit Xcode 26 oder neuer. Wähle unter Signing & Capabilities das eigene Apple-Entwicklerteam. Als Bundle-ID ist ch.scheurer.gewichtig vorgesehen. Prüfe die Verfügbarkeit und aktiviere HealthKit für die explizite App-ID. Bei einer Änderung auch die ID im Simulator-Workflow anpassen.
2. Lege in [App Store Connect](https://appstoreconnect.apple.com/apps) eine iOS-App mit dieser Bundle-ID an. Vorgeschlagene SKU GEWICHTIG-IOS-01, Primärsprache Deutsch. Prüfe, ob der Name verfügbar ist.
3. Für einen direkten Upload vom Mac wähle ein generisches iOS-Gerät und dann Product → Archive → Distribute App → App Store Connect. Für diesen Weg brauchst du keine GitHub-Schlüssel.
4. Bei Änderungen am App-Code oder den Ressourcen unter `iOS/` auf `main` startet der [GitHub-Workflow](https://github.com/scheurermarc77-spec/GewichTig/actions/workflows/testflight.yml) automatisch. Änderungen nur an Tests oder Markdown-Dateien lösen keinen Upload aus. Für den Upload nutzt GitHub die [Repository-Secrets](https://github.com/scheurermarc77-spec/GewichTig/settings/secrets/actions) APPLE_TEAM_ID, ASC_KEY_ID, ASC_ISSUER_ID und ASC_PRIVATE_KEY (Inhalt des privaten App-Store-Connect-Schlüssels im P8-Format). Nutze nur dafür autorisierte Schlüssel mit den nötigen Rechten für die Cloud-Signatur. Keine Schlüssel in Code, Chat oder Logs einfügen. Ein manueller Start über «Run workflow» auf `main` bleibt möglich. Der Workflow lädt einen Build hoch und sendet selbst keine Einladungen.
5. Der Workflow prüft im Archiv die Bundle-ID, die HealthKit-Berechtigung und die Verschlüsselungsangabe. Er meldet Erfolg, sobald Apple den internen Status `IN_BETA_TESTING` bestätigt. Prüfe bei einem Fehler nach dem Upload zuerst den Build in App Store Connect und die automatische Verteilung der gewünschten internen Testgruppe. Bei neuer Kryptografie oder zusätzlichen Bibliotheken vor dem Zusammenführen die Angabe `ITSAppUsesNonExemptEncryption` in `iOS/Info.plist` erneut beurteilen. Eine Veröffentlichung im App Store ist ein separater Schritt. Vor der Einreichung sind unter anderem Datenschutzerklärung, Support-URL, Datenschutzangaben, Altersfreigabe, Screenshots und Prüfung der Gesundheitsangaben nötig.

## Tests vor der Freigabe

Führe im Ordner iOS mit einer Swift-Toolchain `bash Tests/run.sh` aus. Ein Test lädt ein älteres Tagebuch mit Beispieldaten, ergänzt eine Messung und kontrolliert die gespeicherten Werte und Einstellungen nach dem erneuten Öffnen. Die GitHub-Workflows prüfen zusätzlich die Kompilierung und den Start im Simulator.

Prüfe auf einem echten iPhone mit Testdaten das Wiederöffnen nach Beenden, abgelehnte und erteilte Health-Rechte, Korrektur am selben Tag, Import einer Waagenmessung, Gerätecode und Face ID, Erinnerung, Export und Wiederherstellung. Verifiziere besonders, dass eine Korrektur keine zweite eigene Health-Messung erzeugt und dass deaktivierte Freigaben den lokalen Betrieb nicht beeinträchtigen.
