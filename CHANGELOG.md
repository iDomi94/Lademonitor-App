# Changelog

Der Abschnitt einer Version landet beim Release-Tag `vX.Y.Z` automatisch als
„Was testen“ in TestFlight (siehe `.github/workflows/testflight.yml`). Die
Überschrift muss `## X.Y.Z` lauten (optional mit Datum dahinter), der Text
bis zur nächsten `## `-Überschrift wird übernommen – höchstens 4000 Zeichen.
Fehlt der Abschnitt, gehen stattdessen die Commit-Titel seit dem letzten Tag
nach TestFlight.

## 1.25.0

- Neues Tool „Datenqualität“ ganz oben in Tools (Server-Modus, ab Server
  0.59.0): zeigt wie die Web-Seite, warum Zahlen fehlen oder schief sein
  könnten – fehlender oder rückwärts laufender km-Stand, fehlende kWh,
  unplausible Werte (SoC gesunken, Verbrauch unter 8 oder über 40 kWh/100 km,
  Preis über 1,50 €/kWh), mögliche Dubletten, hängende offene Vorgänge der
  Quellen und fehlende Stammdaten.
- Ein Tipp auf einen Fund öffnet den Ladevorgang zum Bearbeiten. Dubletten
  lassen sich zusammenführen („Diesen behalten“, mit Rückgängig), hängende
  Vorgänge verwerfen, jede Prüfung als geprüft markieren.
- Auf einem älteren Server steht dort „Benötigt Server 0.59.0 oder neuer“.

## 1.24.0

- Neues Tool „Wann du lädst“: ein Raster aus Wochentag und Uhrzeit zeigt,
  wann du meistens mit dem Laden anfängst. Je dunkler ein Feld, desto öfter.
  Filter für Zeitraum (letzte 12 Monate oder alles), AC/DC und Fahrzeug,
  darunter die drei häufigsten Zeiten. Importierte Ladevorgänge ohne Uhrzeit
  zählen nicht mit und werden genannt.
- Das Tool wird auf dem Gerät gerechnet, funktioniert also auch im
  Local-Only-Modus und braucht keinen neueren Server.
- Ladekurve (Server-Modus, ab Server 0.60.0): in der Detailansicht eines
  Ladevorgangs steht die Ladeleistung, umschaltbar „Über die Zeit“ (mit dem
  Akkustand als zweiter Linie) oder „Über den Akkustand“. Dazu Spitze, Ø und
  woher die Messpunkte stammen (Home Assistant, MyŠkoda, VW-Datenportal,
  Renault).
- Dashboard: neuer Abschnitt „Ladekurve nach Akkustand“, DC und AC getrennt.
  Jeder Punkt ist eine Ladung bei einem Prozent Akkustand, die Linie das
  Mittel je 5 %. Daran sieht man, ab welchem Akkustand das Auto drosselt.
  Auf einem älteren Server steht dort „Benötigt Server 0.60.0 oder neuer“.

## 1.23.1

- Gesamtkosten: Gutschriften wie die THG-Quote wachsen jetzt von einer
  Nulllinie aus nach links, Kosten nach rechts, beide im selben Maßstab.
  Der Betrag einer Gutschrift steht in Grün. Gilt im Dashboard und bei den
  Fahrzeugkosten.

## 1.23.0

- Gutschriften für Ladeanbieter: unter „Grundgebühren & Gutschriften“ lässt
  sich jetzt ein Rabatt oder Gutschein eintragen, z. B. 5 € von EnBW. Er
  wird wie eine Grundgebühr nach kWh umgelegt, nur abgezogen, und senkt so
  Gesamtkosten, Preis je kWh und Kosten je 100 km.
- Einmalige Beträge lassen sich verteilen auf eine Ladung (die nächste
  Ladung des Anbieters ab dem Datum), eine Anzahl Monate oder einen
  Zeitraum bis zum Enddatum.
- In der Liste steht eine Gutschrift als „− 2,00 € Gutschrift“ unter dem
  Preis, im Dashboard als „davon … Gutschriften“.
- Braucht Lademonitor-Server 0.56.0. Auf älteren Servern bleibt die Auswahl
  sichtbar, ist aber gesperrt. Im Local-Only-Modus geht es immer.

## 1.22.0

- „Lädt gerade“ in der Ladevorgangsliste sieht jetzt aus wie die übrigen
  Ladevorgänge: Fahrzeug, Anbieter und Ort, SoC und Kilometerstand, der
  Ladebalken mit den roten Markierungen aus den Ladebalken-Einstellungen
  und rechts kWh, Gesamtpreis und Preis je kWh.
- Der Preis ist eine Schätzung (mit ~ gekennzeichnet): der letzte Preis des
  Anbieters am erkannten Ladeort, sonst dein Durchschnittspreis („Ø-Preis
  geschätzt“). Braucht Lademonitor-Server 0.55.0, auf älteren Servern steht
  dort ein Hinweis.
- Auch die „Lädt gerade“-Karte im Dashboard zeigt die roten Markierungen.

## 1.21.0

- Anmelden: Der Passwortmanager (Schlüsselbund, 1Password usw.) erkennt
  das Anmeldeformular jetzt zuverlässig – mit Vorschlag über der Tastatur,
  „Passwort sichern“ nach dem Anmelden und starken Passwörtern beim
  Registrieren und Passwort ändern.
- Für lademonitor.cloud schlägt iOS die passenden Zugangsdaten direkt vor
  und speichert neue mit der Adresse. Braucht Lademonitor-Server 0.54.0.
  Bei einem eigenen Server unter eigener Domain wählt man den Eintrag über
  das Schlüsselsymbol aus der Liste.

## 1.20.0

- Neues App-Symbol „Säule lädt Auto“: eine Ladesäule, per Kabel mit einem
  Auto verbunden, auf dem eine Batterie den Ladestand zeigt – mit eigener
  Fassung für den Dunkelmodus und getönte Symbole.
- Dasselbe Motiv jetzt auch auf dem Erststart-Bildschirm („Drei Wege“), in
  der Weboberfläche, der Android-App und Home Assistant.

## 1.18.2

- Akku und Ladeverluste: Der Erklärtext unter der Auswertung erschien auch
  in der englischen App auf Deutsch. Ursache war das Prozentzeichen in
  „0 auf 100 %“, durch das der Text seine Übersetzung nicht fand.
- App-Store-Screenshots entstehen jetzt automatisch: `scripts/screenshots.sh`
  erzeugt sie auf iPhone und iPad, hell und dunkel, auf Deutsch und Englisch –
  mit eingebauten Beispieldaten und optional mit Testkonten auf dem Server.
  Die App selbst ändert sich dadurch nicht; der Demo-Modus greift nur mit dem
  Launch-Argument `-screenshotDemo`.
- Build-Fix: der Upload von 1.18.0 und 1.18.1 brach beim Archivieren ab,
  weil `TireOutbox.swift` `import Combine` fehlte. Inhaltlich wie 1.18.1
  (mit den Neuerungen aus 1.18.0).

## 1.18.1

- Einstellungen → Hilfe: neue Links „Datenschutzerklärung“ und „Hilfe &
  Feedback“. Die Datenschutzerklärung steht als `PRIVACY.md` im Repo und ist
  zugleich die Adresse für den App-Store-Eintrag.
- Vorbereitung für den App Store: Datenschutz-Manifest um die vom Modus
  „Lademonitor Cloud“ erhobenen Daten und den App-Group-Zugriff des Widgets
  ergänzt, eigenes Manifest für das Widget, Versionsnummer im Projekt auf
  1.18.1 (ein von Hand gestarteter Upload landete sonst als 1.0).

## 1.18.0

- Reifen offline: Reifenwechsel und Profilmessungen lassen sich jetzt auch
  ohne Netz eintragen, ändern und löschen. Die Eingabe wartet in der
  Reifen-Ansicht unter „Wartet auf Upload“ und geht beim nächsten Abgleich
  mit dem Server hoch. Ohne Netz zeigt die Ansicht den zuletzt geladenen
  Stand.
- Keine doppelten Einträge mehr nach einem Funkloch: Kam ein neuer
  Ladevorgang (oder ein anderer neuer Eintrag) beim Server an, die Antwort
  aber nicht zurück, lud die App ihn beim nächsten Abgleich noch einmal hoch.
  Ab Server 0.51.0 erkennt der Server die Wiederholung; mit einem älteren
  Server ändert sich nichts. Gleiches Verhalten wie Android 1.11.

## 1.17.1

- Verständlichere Fehlermeldungen bei der Anmeldung: statt technischer Texte
  steht dort jetzt, was los ist (Server nicht erreichbar, Server antwortet
  nicht, Antwort passt nicht zur App-Version, Fehler auf dem Server). Die
  Details landen nur noch im Geräte-Log. Gleiches Verhalten wie Android 1.11.

## 1.17.0

- THG-Quote eintragen: neue Kostenkategorie „THG-Quote“ (Fahrzeug → Kosten).
  Sie zählt als Gutschrift negativ für das Kalenderjahr ihres Datums,
  gleichmäßig auf die Monate verteilt – 300 € sind 25 € pro Monat in
  Gesamtkosten, Kosten je km und Jahresübersicht. Wurde das Auto erst im
  Laufe des Jahres gekauft oder geleast, verteilt sie sich auf die Monate ab
  dann. „Jährlich“ trägt sie für jedes Folgejahr ein.
- Neue Funktionen, die einen neueren Server brauchen, bleiben auf einem
  älteren Server sichtbar, sind aber gesperrt („Benötigt Server 0.50.0 oder
  neuer“). Die App liest die Server-Version bei jedem Abgleich. Im
  Nur-lokal-Modus ist nichts gesperrt.

## 1.16.1

- Dashboard: Ø Verbrauch passt jetzt auch bei kurzen Zeiträumen wie „Monat
  bis jetzt“. Er ist der nach km gewichtete Durchschnitt der Werte, die auch
  in der Liste stehen. Vorher zählten nur die kWh ab der zweiten Ladung im
  Zeitraum, egal wie voll der Akku danach war – zwei Ladungen mit 19,4 und
  20,6 kWh/100 km ergaben so 29,5.
- Preis je 100 km = Ø Verbrauch × Ø Preis je kWh (inkl. Grundgebühren).
- Gefahrene Kilometer zählen ab dem letzten Kilometerstand vor dem Zeitraum
  (wie im Rückblick), bei mehreren Fahrzeugen je Fahrzeug addiert.
- Der Monatsverbrauch im Diagramm berücksichtigt beim ersten Ladevorgang im
  Zeitraum jetzt auch dessen Vorgänger.

## 1.16.0

- Fahrzeugkosten lassen sich jetzt auf einen längeren Zeitraum verteilen:
  „Auf längeren Zeitraum verteilen“ im Kostenformular, Dauer in Monaten
  oder Jahren. Reifen für 800 € auf 4 Jahre zählen dann mit 16,67 € je
  Monat in Gesamtkosten, Kosten je km und Jahresübersicht – Monat für Monat
  ab dem Kaufdatum, statt alles im Kaufmonat. Bei jährlichen Zahlungen wird
  jede Zahlung für sich verteilt (Versicherung auf 12 Monate).
- In der Liste steht bei verteilten Kosten der Monatsanteil und wie viel
  davon bisher in die Kosten eingeflossen ist.
- Wird im Server-Modus synchronisiert (braucht Server 0.49.0; ein älterer
  Server kennt das Feld nicht und setzt es beim nächsten Abgleich zurück).

## 1.15.1

- Ladevorgänge: die Kosten je 100 km waren um den Faktor 100 zu klein
  (0,06 statt 6,23 €/100km). Behoben.

## 1.15.0

- Ladevorgänge: in der untersten Zeile steht neben dem Verbrauch jetzt auch,
  was die Strecke seit dem vorherigen Ladevorgang je 100 km gekostet hat
  („17,8 kWh/100km · 6,23 €/100km“). Gerechnet wird live aus dem Verbrauch
  und dem effektiven Preis je kWh des Vorgangs, inklusive Grundgebühr-Anteil;
  ohne Preis oder Verbrauch bleibt der Wert weg.

## 1.14.0

- Neue Einführung beim ersten Start: ein paar Seiten zu den wichtigsten
  Funktionen (Ladevorgänge erfassen, Dashboard, Kosten und Erinnerungen rund
  ums Auto, Tools) und zum Schluss der Unterschied zwischen „Nur lokal“,
  eigenem Server und Lademonitor-Cloud – danach geht es wie bisher zur
  Moduswahl. Überspringen geht jederzeit, die Moduswahl führt über „Einführung ansehen“ wieder
  zurück.
- Unter Einstellungen → Hilfe → „Einführung erneut ansehen“ lässt sie sich
  jederzeit wieder öffnen; die letzte Seite markiert dann den Modus, den du
  gerade nutzt. Wer die App schon eingerichtet hat, sieht sie einmalig
  nach dem Update.

## 1.13.0

- Sonnenanteil beim Laden zuhause: neues optionales Feld „Davon aus dem
  Netz“ (kWh) beim Ladevorgang, der Rest der geladenen Energie kam kostenlos
  von PV-Anlage oder Hausakku. Die Detailansicht zeigt die Aufteilung
  („☀ Sonne/Hausakku 78 % (12,4 kWh)“, „Netz 22 % (3,5 kWh)“), die Liste ein
  kleines „☀ 78 %“ neben AC/DC, das Dashboard den Sonnenanteil des Zeitraums
  unter „Gesamt kWh“. Der Netzbezug darf nicht größer als die geladene
  Energie sein.
- Automatisch gefüllt wird das Feld von Home Assistant (Integration ab 0.7.0)
  über Lademonitor-Server ab 0.41.0; der Gesamtpreis sind dann die gemessenen
  Kosten des Netzanteils. Im Server-Modus wird der Wert in beide Richtungen
  synchronisiert, im Local-Only-Modus lokal gespeichert.

## 1.12.0

- Dashboard: neuer Abschnitt „Ø Preis je Anbieter“ unter den
  Kuchendiagrammen. Jeder Anbieter einzeln, der günstigste zuerst, mit
  Durchschnittspreis je kWh inklusive Grundgebühren, Anzahl der Ladevorgänge,
  kWh und Kosten. Lädt man bei einem Anbieter AC und DC, stehen beide Preise
  getrennt darunter. Ladevorgänge ohne Preis zählen wie im Ø Preis/kWh oben
  mit 0 € und werden je Anbieter genannt. Folgt Zeitraum- und
  Fahrzeugfilter, funktioniert auch im Local-Only-Modus.

## 1.11.0

- Neues Feld „Ø seit Laden“ beim Ladevorgang: die Durchschnittsgeschwindigkeit
  seit dem letzten Laden aus dem Bordcomputer. Wird mit dem Server
  synchronisiert und funktioniert auch im Local-Only-Modus.
- Im Server-Modus (ab Lademonitor-Server 0.47.0) zeigt die Detailansicht eines
  Ladevorgangs den Mehrverbrauch aufgeteilt: dein Normal, Tempo, Temperatur
  und Rest (Wind, Nässe, Steigung, Fahrweise). Ab 5 Fahrten mit Tempo und
  Außentemperatur.

## 1.10.1

- Gesamtpreis beim Bearbeiten eines Ladevorgangs: ein neu eingetragener
  Gesamtpreis bleibt jetzt stehen, der Preis je kWh wird daraus berechnet.
  Bisher hat der alte kWh-Preis den Gesamtpreis beim Speichern wieder
  überschrieben. Im Server-Modus braucht es dafür zusätzlich Server 0.46.1.

## 1.10.0

- iPhone Duo: aufgeklappt nutzt die App den großen Bildschirm. Das Dashboard
  zeigt vier Kennzahlen je Zeile und die Diagramme in zwei Spalten, Tools und
  Einstellungen haben eine Seitenleiste mit der gewählten Seite daneben (wie
  die Ladevorgänge schon bisher). Zugeklappt und auf anderen iPhones bleibt
  alles wie gewohnt; beim Auf- und Zuklappen bleibt das geöffnete Tool bzw.
  der Einstellungsbereich erhalten. Gilt genauso auf dem iPad.

## 1.9.0

- „Lädt gerade“: Ein laufender Ladevorgang erscheint ganz oben im Dashboard
  und als grün markierter Eintrag über der Ladevorgangsliste – mit Beginn,
  Start-SoC und aktuellem SoC samt Ladebalken, bisher geladenen kWh
  (gemessen oder geschätzt), AC/DC, km-Stand, Außentemperatur und dem
  Zeitpunkt des letzten Berichts. Nur im Server-Modus und ab
  Lademonitor-Server 0.45.0; Quellen sind MyŠkoda, VW-Datenportal, Renault
  und Home Assistant (ab Lademonitor-HA 0.9.0).

## 1.8.0

- Neues Tool „Rückblick“: ein Jahr oder ein Monat in Zahlen, umschaltbar oben
  in der Ansicht. Ladevorgänge, geladene kWh, Kosten (inklusive
  Grundgebühren), gefahrene Kilometer, Ø Preis je kWh, Kosten je 100 km und
  Ø Verbrauch – jeweils mit Vergleich zum Vorjahr bzw. Vormonat in Prozent.
  Fahrzeugfilter wie im Dashboard.
- Gespart gegenüber dem Verbrenner: Euro und CO₂ für die gefahrenen
  Kilometer (Betrieb, Tank-to-Wheel). Ohne gespeichertes Vergleichsfahrzeug
  rechnet der Rückblick mit Standardwerten und sagt das dazu.
- Rekorde: günstigster und teuerster Ladevorgang je kWh, größte Ladung,
  längste Strecke zwischen zwei Ladungen, kältester und wärmster Ladetag,
  meistgenutzter Ladeort und Anbieter, im Jahr außerdem der Monat mit dem
  geringsten und dem höchsten Verbrauch. Dazu die Verteilung AC/DC und
  Zuhause/Arbeit/unterwegs sowie kWh je Monat als Balkendiagramm. Zeilen ohne
  Daten fallen weg.
- Der Rückblick wird auf dem Gerät gerechnet und funktioniert auch im
  Local-Only-Modus – nach denselben Regeln wie der Jahresrückblick im Web.
- Neu in den Einstellungen: „Vergleichsfahrzeug“ (Kraftstoff, Verbrauch,
  Literpreis, CO₂ je kWh Strom). Der Vergleich mit Verbrenner startet mit
  diesen Werten und bietet „Als Vergleichsfahrzeug speichern“ an. Mit Server
  (ab 0.36.0) wird das Vergleichsfahrzeug synchronisiert; ältere Server
  lassen es auf dem Gerät.
- Konto → Benachrichtigungen: neuer Schalter „Jahresrückblick per Mail“
  (Standard an) neben dem Monatsbericht – erscheint, sobald der Server ihn
  kennt (ab 0.36.0).

## 1.7.0

- Kurzbefehle für Siri, Spotlight und die Kurzbefehle-App. „Ladevorgang in
  Lademonitor erfassen“ fragt nur nach kWh und Gesamtpreis, speichert sofort
  und öffnet danach das Formular dieses Ladevorgangs zum Prüfen (Anbieter,
  Lade-Art, Ladestand ergänzen). Fahrzeug und Startzeit sind vorbelegt wie
  beim „+“, der Vorgang ist bis zum Speichern im Formular als „zu prüfen“
  markiert. Gespeichert wird auch bei gesperrtem iPhone und per Sprache
  allein – nur das Öffnen der App verlangt das Entsperren.
- „Was hat Laden in Lademonitor diesen Monat gekostet?“ nennt Kosten, kWh und
  Anzahl der Ladevorgänge des laufenden Monats – dieselben Zahlen wie das
  Widget, inklusive Grundgebühr-Anteil. Die Kosten stehen in der
  Kurzbefehle-App auch als Wert zum Weiterverwenden bereit.
- „Letzter Ladevorgang in Lademonitor“ nennt Datum, Ort, kWh, Kosten und
  Ladestand; „Was ist in Lademonitor fällig?“ die bald fälligen und
  überfälligen Erinnerungen.
- Alle Kurzbefehle arbeiten mit den Daten auf dem Gerät, ohne Netz, und
  funktionieren in beiden Modi. Im Server-Modus geht ein per Kurzbefehl
  erfasster Ladevorgang beim nächsten Abgleich aus der App mit hoch.
- Neue Ladevorgänge werden jetzt dem ersten aktiven Fahrzeug zugeordnet statt
  einfach dem ersten.

## 1.6.0

- Neues Tool „Erstattungsbericht“ für den Dienstwagen: der Nachweis der
  Heimladungen für den Arbeitgeber. Es zählen die Ladevorgänge des Fahrzeugs
  an Anbietern mit Ladeort „Zuhause“, je Vorgang mit Datum, kWh, Herkunft der
  kWh (Wallbox, Fahrzeug oder geschätzt*), km-Stand, Satz und Betrag, dazu
  Summen je Monat. Zeitraum: ein Monat (Standard: Vormonat) oder frei von–bis.
- Erstattung pauschal je kWh – mit eigenen Sätzen „gültig ab“ (Vorschlag
  0,34 €/kWh ab 1.1.), ein neuer Satz lässt frühere Monate unverändert – oder
  zu den tatsächlichen Kosten, auf Wunsch inklusive Grundgebühr-Anteil.
  Ladungen mit geschätzten kWh und Ladungen ohne Betrag werden im Bericht
  ausgewiesen.
- Im Tool: Fahrzeug als Dienstwagen markieren, Erstattungsart, Name,
  Personalnummer und Kennzeichen eintragen. Teilen als PDF oder CSV über das
  Teilen-Menü (CSV auf Deutsch mit Semikolon und Dezimalkomma, öffnet direkt in
  Excel).
- Funktioniert auch im Local-Only-Modus. Mit Server (ab 0.35.0) werden
  Dienstwagen-Angaben und Erstattungssätze synchronisiert; dort lässt sich
  zusätzlich der Monatsbericht per E-Mail einschalten. Ältere Server ignorieren
  die neuen Angaben, sie bleiben dann auf dem Gerät.
- „Kosten“ und „Erinnerungen“ stehen jetzt direkt im Hauptmenü der
  Einstellungen statt versteckt in den Fahrzeug-Einstellungen. Bei einem
  Fahrzeug geht es direkt hinein, bei mehreren wird zuerst das Fahrzeug gewählt.
- Behoben: Das Dashboard ließ sich seitlich nach links und rechts verschieben.

## 1.5.0

- Neues Tool „Reichweitenrechner“: Ladestand Start und Ziel, Außentemperatur
  und Verbrauch als Schieberegler, das Ergebnis („≈ 312 km“) rechnet live mit.
  Im Server-Modus (ab Server 0.34.0) folgt der Verbrauch der realen
  Reichweitenkurve deines Fahrzeugs bei der gewählten Temperatur – Verbrauch
  ab Akku, der Ladeverlust ist herausgerechnet, sofern bekannt. Verschiebst du
  ihn selbst, holt „Zurück zum Datenwert“ ihn wieder an die Kurve. Ohne Server
  gilt der eigene Durchschnitt des letzten Jahres, ohne Temperatur.
- Dashboard: neue Kachel „Reale Reichweite (100 → 0 %)“ im Abschnitt
  Außentemperatur – die Reichweite je Temperatur als Balken, Hochrechnungen
  außerhalb der gemessenen Temperaturen mit Sternchen. Nur im Server-Modus und
  nur, wenn genau ein Fahrzeug mit Akkukapazität ausgewertet wird. Darunter
  führt „Reichweitenrechner“ direkt ins Tool.

## 1.4.0

- Anbieter haben einen Ladeort: Zuhause, Arbeit oder Unterwegs (Standard).
  Das Dashboard zeigt dann kWh, Kosten und Preis je kWh getrennt nach
  Ladeort – sobald im Zeitraum mindestens ein Ladevorgang zuhause oder bei der
  Arbeit liegt. Der Ladeort wird mit dem Server synchronisiert (ab 0.31.0).
- Tarifrechner: der automatische Preis ohne Tarif zählt jetzt alle Anbieter
  mit Ladeort „Unterwegs“. Die frühere Auswahl „Öffentliche Anbieter“ entfällt;
  dort abgewählte Anbieter werden beim ersten Start einmalig auf „Zuhause“
  gestellt.
- Ladevorgangsliste: unter dem SoC-Text zeigt ein schmaler Ladebalken (0–100 %)
  den geladenen Bereich in Grün, dazu zwei rote Markierungen – standardmäßig
  bei 10 % und 100 %. In den Einstellungen unter „Darstellung → Ladebalken“
  lassen sich beide Markierungen einzeln abschalten und in 5-%-Schritten
  verschieben, mit Vorschau. Die Einstellung gilt nur auf diesem Gerät.
- Fahrzeugkosten: unter „Fahrzeuge → Fahrzeug → Kosten“ lassen sich
  Versicherung, Kfz-Steuer, Wartung, Reparaturen, Reifen, Wallbox, Parken,
  Maut, Wäsche und Sonstiges eintragen – einmalig, monatlich oder jährlich,
  mit optionaler letzter Zahlung. Dazu eine Übersicht der Kosten je Jahr.
- Kauf oder Leasing am Fahrzeug: beim Kauf schätzt die App den heutigen Wert
  und schlägt einen monatlichen Wertverlust vor (überschreibbar), beim
  Leasing zählt die Monatsrate plus anteilige Sonderzahlung.
- Dashboard: neuer Abschnitt „Gesamtkosten“ mit Laden, sonstigen Kosten und
  Wertverlust bzw. Leasing, Kosten je km, Anteil des Ladens und einem Balken
  je Kategorie. Er erscheint, sobald es Kosten oder eine Kauf-/Leasingangabe
  gibt. Funktioniert auch ohne Server; synchronisiert wird ab Server 0.32.0.
- Erinnerungen: unter „Fahrzeuge → Fahrzeug → Erinnerungen“ an HU,
  Inspektion, Bremsflüssigkeit, Reifenwechsel, Versicherung, Kfz-Steuer,
  THG-Quote oder Eigenes erinnern lassen – fällig nach Datum und/oder
  km-Stand, mit Wiederholung und Vorlauf. Den km-Stand nimmt die App aus den
  Ladevorgängen und schätzt aus der Fahrleistung, wann er erreicht ist.
  „Erledigt“ setzt die nächste Fälligkeit und bietet danach einen passenden
  Kosteneintrag an.
- Dashboard: bald fällige und überfällige Erinnerungen stehen ganz oben.
- Mitteilungen für Erinnerungen zu Beginn des Vorlaufs und am Fälligkeitstag
  um 9 Uhr, auch ohne Server; abschaltbar in den Einstellungen. Erinnerungen
  funktionieren auch ohne Server; synchronisiert wird ab Server 0.33.0.

## 1.3.0

- Reifen (nur mit Server ab 0.30.0): DOT-Nummer je Achse eintragen, die
  Reifensätze zeigen daraus das Reifenalter ab Produktion – ab 6 Jahren mit
  „prüfen“, ab 10 Jahren mit „tauschen“.
- Profiltiefe: Messungen zwischendurch (in der Liste der Reifenwechsel nach
  rechts wischen oder „Messung eintragen“) und direkt beim Reifenwechsel für
  den aufgezogenen und den abgenommenen Satz – als geringste Tiefe oder je
  Reifen. Die Reifensätze zeigen die jüngste Messung, mit Hinweis unter der
  Empfehlung (3 mm Sommer, 4 mm Winter/Ganzjahr) und ab 1,6 mm.

## 1.1.0

- Neues Tool „Vergleich mit Verbrenner“ mit drei Ansichten oben im Tool:
  „Zeitraum“ (was deine gefahrenen Kilometer mit Benzin oder Diesel gekostet
  hätten), „Pro 100 km“ (Kosten und CO₂ je 100 km) und „Lebenszyklus“ (CO₂
  inklusive Herstellung von Fahrzeug und Akku sowie der Kraftstoff-Vorkette,
  mit dem Kilometerstand, ab dem der Herstellungs-Rucksack eingeholt ist).
  Verbrauch, Spritpreis, CO₂ des Stroms, Laufleistung und Akku-CO₂ lassen
  sich per Regler anpassen.
- Neues Tool „Akku und Ladeverluste“ (nur mit Server ab 0.28.0): Akku-Index
  je Quartal und der Mehrbedarf beim Laden, getrennt nach AC/DC und Anbieter.
- Homescreen-Widget mit Kosten und kWh des laufenden Monats, in der mittleren
  Größe zusätzlich mit dem letzten Ladevorgang. Auch für den Sperrbildschirm.

## 1.0.0

Erste Version mit automatischem TestFlight-Upload.

- Ladevorgänge erfassen, bearbeiten und auswerten – lokal auf dem Gerät oder
  synchronisiert mit dem eigenen Lademonitor-Server
- Dashboard mit Kosten, kWh und Verbrauch je Monat
- Außentemperatur, Reifensätze und Grundgebühren der Anbieter
- Reiter „Tools“ mit dem Rechner „Lohnt sich der Tarif?“
