-- Query per pulire tabelle correlate a personaggi e multicharacter
-- ESEGUIRE CON CAUTELA - questa operazione è irreversibile

-- Per vedere i dati prima di eliminare:
SELECT id, identifier, firstname, lastname, job FROM users ORDER BY id;
SELECT * FROM multicharacter_slots;

-- Reset completo (SOLO se vuoi ricominciare da zero - elimina TUTTI i personaggi):
TRUNCATE TABLE multicharacter_slots;
DELETE FROM users;

-- Per eliminare personaggi specifici (es. con nome specifico):
-- DELETE FROM users WHERE firstname = 'NomePersonaggio';

-- Per eliminare personaggi con identifier duplicato o errato:
-- DELETE FROM users WHERE identifier LIKE '%errato%';