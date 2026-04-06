SLC ESX + OX BASE

Cartella pronta: D:\fivem\slc-esx-ox-server

Cosa e stato preparato:
- artifacts copiati dal server attuale
- base resources Cfx default
- esx_core ufficiale
- ox_lib ufficiale
- oxmysql ufficiale
- ox_inventory ufficiale
- server.cfg base
- runserver.bat
- cartella sql con file .sql trovati nei repo clonati

Prima di avviare:
1. Crea un database MySQL, ad esempio esx_ox
2. Importa i file SQL utili da D:\fivem\slc-esx-ox-server\sql
3. Modifica server.cfg:
   - sv_licenseKey
   - mysql_connection_string
   - sv_hostname
4. Avvia runserver.bat

Note:
- Se vuoi un setup ESX piu completo, poi possiamo aggiungere skin, multicharacter, identity, jobs e starter resources.
- Questa e una base pulita per partire con ESX + ox.
