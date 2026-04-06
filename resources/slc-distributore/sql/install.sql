CREATE TABLE IF NOT EXISTS `vending_machines` (
  `id` int NOT NULL AUTO_INCREMENT,
  `owner` varchar(80) NOT NULL,
  `owner_name` varchar(80) NOT NULL DEFAULT 'Sconosciuto',
  `name` varchar(80) NOT NULL,
  `pin` varchar(20) NOT NULL,
  `x` double NOT NULL DEFAULT 0,
  `y` double NOT NULL DEFAULT 0,
  `z` double NOT NULL DEFAULT 0,
  `heading` double NOT NULL DEFAULT 0,
  `object` varchar(80) NOT NULL DEFAULT 'vending_machine',
  `items` longtext DEFAULT NULL,
  `balance` int NOT NULL DEFAULT 0,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
