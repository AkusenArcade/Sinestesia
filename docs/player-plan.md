# Sinestesia lettore audio: proposta

Stato: fasi 1, 2 e 3 **costruite** il 2026-12-23, provate in uno Stroma isolato
con file muti; attendono la prova di Akusen. Scelte sue in fondo.

## L'idea

Sinestesia resta un visualizzatore. Aperta da sola ascolta il desktop, come
oggi. Aperta con un file o una cartella li suona, e il visualizzatore disegna
quella musica. Nessuna libreria, nessun database: si apre qualcosa e suona.

## Cosa c'è già in Genoma

- `g.player` suona i file audio: posizione, salto, volume, velocità.
- `g.player.tags` (3dd36d8, non pubblicato): titolo, artista, album, traccia,
  anno e copertina. Provato su FLAC, MP3, Opus, M4A.
- `@genoma/spectrum` dà le bande dell'uscita audio.
- L'MPRIS di Fitocromo (`core/mpris.luau`), da adattare: la cellula media di
  Bioma e i tasti multimediali comanderebbero anche Sinestesia.

## Cosa si vede

- In basso, accanto alla capsula, una cella con copertina, titolo, artista,
  linea del tempo, precedente / pausa / successivo. Sparisce quando la mano è
  ferma, come i controlli di oggi.
- La coda in una cella che cresce dalla copertina: un clic suona un brano.
- Tasti: Spazio pausa, frecce ±5 s, N e P successivo e precedente, L la coda.

## Fasi

1. File e cartelle da riga di comando, "Apri con" di Rizoma e trascinamento;
   coda, tasti, MPRIS.
2. Cella del brano e cella della coda.
3. Passaggio senza pausa fra i brani (gapless): lavoro in Genoma.
4. Pacchetto: tipi MIME audio nel file `.desktop`, release dopo Genoma.

## Scelte (Akusen, 2026-12-23)

Tutte A, tranne la 4: B, i colori dalla copertina come terza voce.


1. **Ordine in una cartella.** A: disco e numero di traccia, poi nome
   (proposta). B: solo il nome.
2. **Sottocartelle.** A: comprese, un album dopo l'altro (proposta).
   B: solo la cartella aperta.
3. **Cosa ascolta il visualizzatore mentre suona un file.** A: tutta l'uscita,
   come oggi (proposta: nessun lavoro in più, ma una notifica sonora si vede).
   B: solo la sua musica (serve lavoro in Genoma).
4. **Colori dalla copertina.** A: no, tema o colori scelti come oggi
   (proposta). B: una terza voce in "colori", dalla copertina.
5. **Gapless.** A: subito dopo la prima versione (proposta). B: nella prima.
6. **Alla riapertura.** A: riparte vuota, in ascolto (proposta). B: ritrova
   l'ultima coda, in pausa.
