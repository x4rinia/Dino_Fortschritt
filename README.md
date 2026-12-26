# Diano's Fortschritt

Suite für **World of Warcraft Forever**, die zwei Module in einem Ordner mit einem gemeinsamen Minimap-Symbol vereint: **Questfortschritt** und **Drop-Tracker**. Beide Module lassen sich in den Einstellungen einzeln aktivieren oder deaktivieren. Der Zugriff auf **Questie / QuestieDB** erfolgt ausschließlich lesend.

## Voraussetzungen

- **Questie** (Pflichtabhängigkeit, enthält die integrierte `QuestieDB`)
- **QuestieDB** (nur optional, falls als separates Addon installiert)

## Module

### Questfortschritt (`/dqf`)

Übersicht über erledigte und offene Quests nach Gebiet, Dungeons, wiederholbaren Quests und Büchern (inklusive Inventar-Check, Abgabe-Pin und Koordinaten-Tool).

![Dino's Questfortschritt](docs/screenshots/quests.jpg)

### Drop-Tracker (`/ddt`)

Item- und Gegner-Suche mit Drop-Chancen, `Ziel prüfen`-Funktion, Live-Tracking für bis zu 2 Items gleichzeitig, Schnellzugriff oben links in der Weltkarte, automatischem Gebiets-Scan und farbigen Karten-Pins.

Zusätzlich direkt integriert:
- **Material-Stufen (1/6 bis 6/6) im Item-Tooltip** für Verzauberkunst, Leder & Bälge, Schuppen & Spezialleder, Stoff, Erze/Barren & Steine, Kräuter, Edelsteine, Elementare, Fleisch & Eier sowie Fisch
- **Kürschner-Vorschau bei Wildtieren & Drachkin** (zeigt anhand des Mob-Levels, welches Leder bzw. welche Schuppen herauskommen können; nur bei angreifbaren Gegnern)
- **Stoff-Vorschau bei Humanoiden** (zeigt anhand des Mob-Levels, welche Stoffe droppen können; nur bei angreifbaren Gegnern)
- **Entzauber-Vorschau bei Waffen & Rüstungen** (grün, blau, lila – zeigt anhand von Qualität und Item-Level die möglichen Materialien)
- Über den Button **`Stufen: An` / `Stufen: Aus`** oben im Drop-Tracker lässt sich die Anzeige komplett (Linksklick) oder per Rechtsklick separat für **Fleisch & Eier**, **Fisch**, **Schuppen & Spezialleder**, **Kürschner-Vorschau**, **Entzauber-Vorschau** und **Stoff-Vorschau** umschalten

![Dino's Drop-Tracker](docs/screenshots/drops.jpg)

![Material-Stufen Tooltip](docs/screenshots/material-tooltip.png)

## Bedienung & Chat-Befehle

| Befehl / Aktion | Funktion |
|---|---|
| `/df` oder Linksklick auf den Minimap-Button | Übersicht und Modul-Einstellungen öffnen |
| Rechtsklick auf den Minimap-Button | Direkt das erste aktive Modul öffnen |
| `/df quests` oder `/dqf` | Questfortschritt öffnen |
| `/df drops` oder `/ddt` | Drop-Tracker öffnen |

## Installation & Updates

### Downloads

- **Gesamte Suite (Questfortschritt + Drop-Tracker):** [Release v2.0.8](https://github.com/x4rinia/Dino_Fortschritt/releases/tag/v2.0.8)
- **Nur Drop-Tracker (Standalone, ohne Questfortschritt):** [Release drop-tracker-v2.0.8](https://github.com/x4rinia/Dino_Fortschritt/releases/tag/drop-tracker-v2.0.8)

### Per WowUp

1. In WowUp dieses GitHub-Repository hinzufügen: `https://github.com/x4rinia/Dino_Fortschritt`
2. Updates werden über die **GitHub Releases** bereitgestellt.

### Manuell

1. Gewünschtes Release-ZIP herunterladen (`Dino_Fortschritt-v2.0.8.zip` für beide Module oder `Dino_DropTracker-drop-tracker-v2.0.8.zip` nur für den Drop-Tracker) und den enthaltenen Ordner nach `World of Warcraft/_forever_/Interface/AddOns/` entpacken.
2. Nicht gleichzeitig `Dino_Fortschritt` und `Dino_DropTracker` aktivieren, um doppelte Anzeigen zu vermeiden. Bestehende gespeicherte Daten bleiben dabei erhalten.
