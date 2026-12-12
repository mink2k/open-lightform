# Lightform-Hardware: Stand und Tests

**Deutsch** · [English](HARDWARE.en.md)

| Modell | Stand in Open Lightform |
| --- | --- |
| LF1 | Voreinstellung. Abruf, neuer Scan, Veröffentlichen und Live-Ausgabe unverändert. |
| LFC | Experimentell: nur einen vorhandenen Scan lesen. Kein neuer Gerätescan, kein Upload, keine Live-Ausgabe. |
| LF2 / LF2+ | Noch nicht unterstützt. Die App sendet bei diesen Profilen keine Gerätebefehle. |

## LFC: erster Test am Gerät

1. Einen LFC mit vorhandenem, unkritischem Scan (z. B. einer leeren Wand) und einen Mac ins gleiche lokale Netz bringen. Falls kein Scan vorliegt, bitte für diesen Test keinen aus Open Lightform starten.
2. Im rechten Inspector **Gerätemodell → LFC** wählen, die lokale **LFC-Adresse** eintragen und **Letzten Scan vom LFC holen** anklicken.
3. Prüfen, ob das Projektorbild in der Arbeitsfläche erscheint. Die vorhandene Show soll unverändert weiterlaufen. Die App ruft sieben Bilder per HTTP GET ab und öffnet sie lokal.
4. Im Bericht genügen Modell, Firmware, macOS-Version, Erfolg oder eine bereinigte Fehlermeldung. Keine IP-Adressen, Seriennummern, privaten Scanbilder oder Netzwerkmitschnitte öffentlich posten.

Ein [LFC-Gerätebericht für Firmware 2.1.22.255](https://github.com/BruceFloyd/LightFormOpen/issues/3) dokumentiert genau die sieben verwendeten Scan-Dateien. Er dokumentiert auch einen Creator-Upload, belegt aber weder den Upload noch den Wiedergabebefehl von Open Lightform. Die App selbst ist am LFC noch nicht verifiziert.

Für die nächste Stufe zunächst lokal ein synthetisches Zwei-Farben-Projekt verpacken und mit einem Creator-Export vergleichen. Danach einen neuen Gerätescan und einen kurzen Upload getrennt prüfen. Upload und Wiedergabe nur an einem ausdrücklich dafür freigegebenen Gerät mit entbehrlicher Testshow testen; dabei zunächst Start, dann Szenenwiederholungen und Endlosschleife prüfen.

## LF2 und LF2+: vor dem Test

Wegen Brand- und Beschädigungsgefahr betroffene Geräte nicht ohne das [offizielle Sicherheitsupdate von Lightform](https://lightform.notion.site/Firmware-Update-Workflow-462f094bf1a546ccaab2b79e539d8ec4) verwenden. LF2 und LF2+ getrennt erfassen; aus dem LFC-Test lässt sich keine Kompatibilität ableiten. Open Lightform aktualisiert keine Firmware.
