# um-multicharacter

Sistema multicharacter stabile per ESX + illenium-appearance.
Formato identificatore: `charX:license:xxxxx`

## 📦 File Creati

```
um-multicharacter/
├── fxmanifest.lua          # Manifest resource
├── server.lua              # Gestione server completa
├── client.lua              # Preview ped + skin system
└── um-ronin-bridge.lua     # Bridge per um-ronin UI
```

## 🔧 Installazione

### 1. Posiziona la cartella
```
resources/[esx]/um-multicharacter/
```

### 2. Aggiungi a server.cfg
```
ensure um-multicharacter
```

### 3. Configura illenium-appearance
Assicurati che illenium-appearance usi il formato corretto:
```lua
-- In illenium-appearance/config.lua
Config.DatabaseStructure = {
    -- Usa il nostro sistema
}
```

## 🎮 Integrazione con um-ronin

Per usare **um-ronin** solo come UI:

### Opzione A: Modifica um-ronin (Consigliato)

1. **Disabilita il bridge interno di um-ronin:**
   ```lua
   -- In um-ronin-multicharacter/bridge/framework/esx.lua
   -- Commenta tutto e aggiungi:
   
   -- Passa al nuovo sistema
   function Login(source, identifier, newData)
       return exports['um-multicharacter']:loadCharacter(source, identifier)
   end
   
   function Logout(source)
       return exports['um-multicharacter']:logout(source)
   end
   ```

2. **Modifica le query di um-ronin:**
   ```lua
   -- In modules/server/query.lua
   
   -- getAllCharactersQuery:
   'SELECT * FROM users WHERE identifier LIKE ?'
   -- Parametro: 'char%:' .. licenseStripped
   
   -- deleteCharacterQuery:
   'SELECT identifier FROM users WHERE identifier = ? LIMIT 1'
   ```

### Opzione B: Usa il bridge fornito

1. Aggiungi `um-ronin-bridge.lua` al fxmanifest:
   ```lua
   client_scripts {
       'client.lua',
       'um-ronin-bridge.lua'
   }
   ```

2. Avvia dopo um-ronin:
   ```cfg
   ensure um-ronin-multicharacter
   ensure um-multicharacter
   ```

## 🗃️ Query SQL

### Struttura Tabella users (ESX Standard)
```sql
CREATE TABLE IF NOT EXISTS `users` (
  `identifier` varchar(60) NOT NULL,
  `firstname` varchar(50) DEFAULT NULL,
  `lastname` varchar(50) DEFAULT NULL,
  `dateofbirth` varchar(20) DEFAULT NULL,
  `sex` varchar(10) DEFAULT NULL,
  `height` int(11) DEFAULT NULL,
  `accounts` longtext DEFAULT NULL,
  `job` varchar(50) DEFAULT 'unemployed',
  `job_grade` int(11) DEFAULT 0,
  `position` longtext DEFAULT NULL,
  `skin` longtext DEFAULT NULL,
  PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
```

### Query Principali

**Get Characters:**
```sql
SELECT identifier, firstname, lastname, dateofbirth, sex, 
       height, accounts, job, job_grade, position, skin
FROM users 
WHERE identifier LIKE 'char%:LICENSE_HERE'
ORDER BY identifier
```

**Create Character:**
```sql
INSERT INTO users (
    identifier, firstname, lastname, dateofbirth, sex,
    height, accounts, job, job_grade, position, skin
) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
```

**Update Skin:**
```sql
UPDATE users SET skin = ? WHERE identifier = ?
```

**Get Skin:**
```sql
SELECT skin FROM users WHERE identifier = ?
```

**Delete Character:**
```sql
DELETE FROM users WHERE identifier = ?
```

## 📋 Formatto JSON Skin

```json
{
  "model": "mp_m_freemode_01",
  "components": [
    {"component_id": 0, "drawable": 0, "texture": 0},
    {"component_id": 1, "drawable": 0, "texture": 0}
  ],
  "props": [
    {"prop_id": 0, "drawable": -1, "texture": -1}
  ],
  "headBlend": {
    "shapeFirst": 0, "shapeSecond": 0, "shapeThird": 0,
    "skinFirst": 0, "skinSecond": 0, "skinThird": 0,
    "shapeMix": 0, "skinMix": 0, "thirdMix": 0
  },
  "faceFeatures": {
    "noseWidth": 0, "nosePeakHigh": 0, "nosePeakSize": 0,
    "noseBoneHigh": 0, "nosePeakLowering": 0, "noseBoneTwist": 0,
    "eyeBrownHigh": 0, "eyeBrownForward": 0, "cheeksBoneHigh": 0,
    "cheeksBoneWidth": 0, "cheeksWidth": 0, "eyesOpening": 0,
    "lipsThickness": 0, "jawBoneWidth": 0, "jawBoneBackSize": 0,
    "chinBoneLowering": 0, "chinBoneLenght": 0, "chinBoneSize": 0,
    "chinHole": 0, "neckThickness": 0
  },
  "headOverlays": {
    "blemishes": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "beard": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "eyebrows": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "ageing": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "makeUp": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "blush": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "complexion": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "sunDamage": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "lipstick": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "moleAndFreckles": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "chestHair": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0},
    "bodyBlemishes": {"style": 0, "opacity": 0, "color": 0, "secondColor": 0}
  },
  "hair": {"style": 0, "color": 0, "highlight": 0, "texture": 0},
  "eyeColor": -1,
  "tattoos": []
}
```

## 🔧 Exports

### Server
```lua
-- Get player characters
exports['um-multicharacter']:getPlayerCharacters(source)

-- Get skin
exports['um-multicharacter']:getSkin(citizenid)

-- Save skin
exports['um-multicharacter']:saveSkin(source, skin)
```

### Client
```lua
-- Start multicharacter session
exports['um-multicharacter']:startSession()

-- Get preview ped entity
exports['um-multicharacter']:getPreviewPed(slot)
```

## 🐛 Debug

Attiva i log dettagliati in console:
```lua
-- I log sono automaticamente attivi
-- Cerca: [^2um-multicharacter^7]
```

## ⚠️ Problemi Comuni

### Preview ped invisibile
- Verifica che illenium-appearance sia avviato
- Controlla i log per errori model loading

### Skin non applicata
- Assicurati che illenium-appearance esporti `setPedAppearance`
- Verifica formato JSON skin nel database

### Inventario non si apre
- Assicurati che `esx:playerLoaded` venga triggerato
- Verifica che `playerLoadedState` sia `true`

## ✅ Test Checklist

- [ ] Creazione primo character → inventario F2 funziona
- [ ] Creazione secondo character → inventario F2 funziona
- [ ] Anteprima mostra skin corretta per ogni slot
- [ ] Logout e rientro → tutto funziona
- [ ] Delete character → rimosso correttamente
- [ ] illenium-appearance si apre per nuovi character

## 📞 Supporto

Per problemi controlla:
1. Logs server `[um-multicharacter]`
2. Logs client F8
3. Stato illenium-appearance: `ensure illenium-appearance` avviato prima
