-- =====================================================
-- QUERY COMPLETA PER PULIRE IL DATABASE
-- ESEGUIRE IN ORDINE - ATTENZIONE: E' DISTRUTTIVO
-- =====================================================

-- 1. VISUALIZZA TUTTI I DATI PRIMA DI ELIMINARE
-- =====================================================

-- Mostra utenti
SELECT id, identifier, firstname, lastname, job, created_at FROM users ORDER BY id;

-- Mostra slot multicharacter
SELECT * FROM multicharacter_slots;

-- Mostra datastore
SELECT * FROM datastore;

-- Mostra inventory
SELECT * FROM addon_inventory;

-- Mostra account
SELECT * FROM addon_account;

-- =====================================================
-- 2. ELIMINA TUTTI I DATI (PER RESET COMPLETO)
-- =====================================================

-- Pulisci tabelle nell'ordine corretto (per rispettare le foreign key)

TRUNCATE TABLE multicharacter_slots;
TRUNCATE TABLE user_licenses;
TRUNCATE TABLE billing;
TRUNCATE TABLE datastore_data;
TRUNCATE TABLE addon_inventory_items;
TRUNCATE TABLE society_moneywash;
TRUNCATE TABLE vehicle_sold;
TRUNCATE TABLE owned_vehicles;
TRUNCATE TABLE rented_vehicles;
TRUNCATE TABLE cardealer_vehicles;

TRUNCATE TABLE addon_account_data;
TRUNCATE TABLE addon_inventory;

DELETE FROM users;
DELETE FROM datastore;
DELETE FROM addon_account;
DELETE FROM vehicles;
DELETE FROM job_grades;
DELETE FROM jobs;
DELETE FROM licenses;
DELETE FROM whitelist;
DELETE FROM banking;

-- =====================================================
-- 3. REINSERISCI DATI BASE NECESSARI
-- =====================================================

-- Inserisci jobs base
INSERT INTO `jobs` (`name`, `label`) VALUES
('unemployed', 'Disoccupato'),
('police', 'Polizia'),
('ambulance', 'Ambulanza'),
('taxi', 'Taxi'),
('mechanic', 'Meccanico'),
('cardealer', 'Concessionario');

-- Inserisci gradi per ogni job (CON skin_male e skin_female)
INSERT INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`, `skin_male`, `skin_female`) VALUES
('unemployed', 0, 'employee', 'Disoccupato', 0, '{}', '{}'),
('police', 0, 'recruit', 'Recluta', 0, '{}', '{}'),
('police', 1, 'officer', 'Agente', 0, '{}', '{}'),
('police', 2, 'sergeant', 'Sergente', 0, '{}', '{}'),
('police', 3, 'lieutenant', 'Tenente', 0, '{}', '{}'),
('police', 4, 'chief', 'Capo Polizia', 0, '{}', '{}'),
('ambulance', 0, 'ambulancier', 'Soccorritore', 0, '{}', '{}'),
('ambulance', 1, 'doctor', 'Medico', 0, '{}', '{}'),
('ambulance', 2, 'chief_doctor', 'Capo Medici', 0, '{}', '{}'),
('taxi', 0, 'recrue', 'Recluta', 0, '{}', '{}'),
('taxi', 1, 'driver', 'Autista', 0, '{}', '{}'),
('taxi', 2, 'boss', 'Capo', 0, '{}', '{}'),
('mechanic', 0, 'recrue', 'Meccanico', 0, '{}', '{}'),
('mechanic', 1, 'specialist', 'Specialista', 0, '{}', '{}'),
('mechanic', 2, 'boss', 'Capo Meccanico', 0, '{}', '{}'),
('cardealer', 0, 'recruit', 'Venditore', 0, '{}', '{}'),
('cardealer', 1, 'boss', 'Capo Venditore', 0, '{}', '{}');

-- Inserisci datastore base
INSERT INTO `datastore` (`name`, `label`, `shared`) VALUES
('property', 'Property', 0),
('playerstattoos', 'Player Tattoos', 0),
('playerpiercings', 'Player Piercings', 0),
('furniture', 'Furniture', 0);

-- Inserisci addon_account base
INSERT INTO `addon_account` (`name`, `label`, `shared`) VALUES
('bank_savings', 'Bank Savings', 0),
('society_police', 'Police', 1),
('society_ambulance', 'Ambulance', 1),
('society_taxi', 'Taxi', 1),
('society_mechanic', 'Mechanic', 1),
('society_cardealer', 'Car Dealer', 1);

-- =====================================================
-- 4. VERIFICA
-- =====================================================
SELECT * FROM users;
SELECT * FROM jobs;
SELECT * FROM job_grades;