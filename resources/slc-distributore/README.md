# slc-distributore

Risorsa FiveM completa per distributore con:

- ESX
- ox_inventory
- ox_lib
- oxmysql
- NUI acquirente e venditore
- accesso venditore con PIN
- gestione slot, item, prezzi, quantità
- limite massimo per slot
- saldo distributore e ritiro contanti
- aggiornamento realtime della NUI per tutti i client
- piazzamento distributori da comando

## Installazione

1. Importa `sql/install.sql` nel database.
2. Metti la cartella `slc-distributore` dentro `resources`.
3. Aggiungi nel `server.cfg`:

```cfg
ensure oxmysql
ensure ox_lib
ensure ox_inventory
ensure es_extended
ensure slc-distributore
```

## Comandi

- `/piazzadistributore` → piazza un distributore davanti al player
- `/rimovidistributore` → rimuove il distributore più vicino se sei il proprietario e gli slot sono vuoti

## Requisiti item

Per piazzare un distributore, il giocatore deve avere in inventario:

- `vending_license`

## Note

- La UI usa una sola `ui_page`: `html/index.html`.
- `vendor.html` è lasciato come file placeholder solo per rispettare la struttura richiesta.
- Le icone immagine item non sono obbligatorie: la vetrina funziona comunque anche senza immagini.
- Se vuoi trasformare l'accesso da prossimità in target puro, la risorsa usa già `ox_target` automaticamente se è avviato.

## Personalizzazioni rapide

Apri `shared/config.lua` per cambiare:

- modello prop di default
- numero massimo slot
- quantità massima per slot
- distanza interazione
- comando piazzamento
- marker / text UI

info e dettagli: stefanolucianocorp@gmail.com
SLC Script