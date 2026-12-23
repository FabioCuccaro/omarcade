# Stile

[← Wiki](README.md)

OmArcade deve sembrare **un solo oggetto con tante app**, con l'aspetto di un piccolo synth hardware.
Ogni gioco nuovo segue queste regole.

![La palette](img/palette.png)

## Colori: solo grigi, arancioni, nero e bianco

La palette è in `game/core/theme.lua` (i giochi la leggono come `Ui.C`): cambi un colore lì e
cambia ovunque. I valori qui sotto sono del tema LIGHT; il tema DARK (GRAPHICS > THEME) usa gli
stessi nomi con i ruoli rovesciati (corpo e display quasi neri, segni chiari, stesso arancione),
vedi il [Manuale](manuale.md).

| Nome | Hex | Uso |
|------|-----|-----|
| `body` | `#DBDBD7` | Corpo dello strumento |
| `panel` | `#F4F4F1` | Display |
| `ghost` | `#EAEAE7` | Punti spenti del display |
| `line` | `#C2C2BE` | Linee sottili |
| `mid` | `#8F8F8B` | Testo secondario |
| `ink` | `#1C1C1C` | Testo, racchette, segni |
| `white` | `#FCFCFB` | Bianco |
| `accent` | `#FF5D17` | L'arancione: **un solo accento** |

Quando servono più toni (le tessere di 2048) si usano **varianti di grigio e di arancione**,
alternate perché valori vicini non si confondano:

| Tono | Hex |
|------|-----|
| Grigio chiaro | `#E0E0DD` |
| Grigio scuro | `#5C5C59` |
| Arancio chiaro | `#FFCCAD` |
| Arancio medio | `#FF9E6B` |
| Arancio bruciato | `#C7450D` |

Quando servono pezzi diversi (i 7 di Quatris) si distinguono per **tono e segno**: nero,
grigio scuro (`#545452`), grigio e arancione, ciascuno pieno, con un foro al centro o ad anello.
Il pezzo più importante (la I, quella dei QUATRIS) è l'unico arancione.

**Niente colori arcobaleno** in LIGHT e DARK (i temi classici PAPER e TABLE hanno regole loro, vedi il
[Manuale](manuale.md)). Sono state scartate sia le tessere tutte grigie (illeggibili)
sia quelle multicolore (fuori stile): la via giusta è alternare grigi, arancioni e nero.

## Forme e movimento

- Tutto allineato a una griglia (8/16 px della tela), linee sottili, angoli appena arrotondati.
- Testo monospace (JetBrains Mono); numeri e titoli grandi a **matrice di punti 5x7** (`core/dotfont.lua`).
- La stessa "carrozzeria" per ogni schermata: `Ui.header` (titolo e chip), `Ui.panel` (display),
  `Ui.footer` (manopole e legenda tasti).
- Animazioni brevi e "meccaniche": scie, lampi arancioni, cursori che scivolano con
  `1 - exp(-dt * k)`. Il juice è solo grafica: le regole non lo aspettano.

## Testi: in inglese

Tutto quello che si vede a schermo è in **inglese** e in maiuscolo dove è un'etichetta
(`SELECT MODE`, `GAME OVER`, `EASY` / `MEDIUM` / `PRO`). Commenti nel codice, messaggi della
console, README e questa wiki restano in italiano. Gli id interni (`tris`, `mines`, `facile`...)
non si traducono, per non perdere i record.

## Suoni: sintetizzati, niente file audio

Ogni suono è una funzione del tempo creata in `core/sfx.lua`, come in un mini synth:

| Strumento | Suono |
|-----------|-------|
| `Sfx.pluck(freq, durata, osc, drop)` | Nota secca con pitch che scende (racchette, caselle) |
| `Sfx.bell(freq, durata)` | Campana FM (punto, fusione) |
| `Sfx.arp(note, passo, osc)` | Arpeggio (vittoria, sconfitta) |
| `Sfx.click(durata)` | Rumore breve (cursore) |

Oscillatori: `Sfx.sine`, `Sfx.tri`, `Sfx.square`. Suoni comuni già pronti: `move`, `select`,
`win`, `lose`. Le note stanno su scale semplici (pentatonica in 2048); il pitch è un
moltiplicatore, un semitono vale `2^(1/12)`. L'oscilloscopio nella barra mostra l'ultimo suono.
