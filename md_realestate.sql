-- ============================================
-- MD Real Estate - SQL
-- ============================================

CREATE TABLE IF NOT EXISTS `md_realestate_properties` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `name` VARCHAR(100) NOT NULL,
    `price` INT NOT NULL DEFAULT 0,
    `interior` VARCHAR(50) NOT NULL,
    `entrance_x` FLOAT NOT NULL,
    `entrance_y` FLOAT NOT NULL,
    `entrance_z` FLOAT NOT NULL,
    `heading` FLOAT NOT NULL DEFAULT 0.0,
    `owner` VARCHAR(60) DEFAULT NULL,
    `owner_name` VARCHAR(50) DEFAULT NULL,
    `for_sale` TINYINT(1) DEFAULT 1,
    `is_rental` TINYINT(1) DEFAULT 0,
    `rental_price` INT DEFAULT 0,
    `rent_last_paid` TIMESTAMP NULL,
    `key_version` INT DEFAULT 1,
    `wardrobe_x` FLOAT DEFAULT NULL,
    `wardrobe_y` FLOAT DEFAULT NULL,
    `wardrobe_z` FLOAT DEFAULT NULL,
    `chest_x` FLOAT DEFAULT NULL,
    `chest_y` FLOAT DEFAULT NULL,
    `chest_z` FLOAT DEFAULT NULL,
    `exit_x` FLOAT DEFAULT NULL,
    `exit_y` FLOAT DEFAULT NULL,
    `exit_z` FLOAT DEFAULT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS `md_realestate_logs` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `agent_name` VARCHAR(50) NOT NULL,
    `action` VARCHAR(50) NOT NULL,
    `property_name` VARCHAR(100) NOT NULL,
    `client_name` VARCHAR(50) DEFAULT NULL,
    `amount` INT DEFAULT 0,
    `date` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS `md_realestate_keys` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `property_id` INT NOT NULL,
    `owner_identifier` VARCHAR(60) NOT NULL,
    `receiver_identifier` VARCHAR(60) NOT NULL,
    `receiver_name` VARCHAR(50) NOT NULL,
    `key_version` INT NOT NULL,
    `date` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Add the job to the jobs table if it doesn't exist
INSERT IGNORE INTO `jobs` (`name`, `label`) VALUES ('agentimmo', 'Agent Immobilier');
INSERT IGNORE INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`) VALUES
    ('agentimmo', 0, 'recruit', 'Recrue', 1500),
    ('agentimmo', 1, 'agent', 'Agent', 2500),
    ('agentimmo', 2, 'senior', 'Agent Senior', 3500),
    ('agentimmo', 3, 'boss', 'Directeur', 5000);

-- Make sure the society exists for the addon accounts
INSERT IGNORE INTO `addon_account` (`name`, `label`, `shared`) VALUES 
    ('society_agentimmo', 'Agent Immobilier', 1);
INSERT IGNORE INTO `datastore` (`name`, `label`, `shared`) VALUES 
    ('society_agentimmo', 'Agent Immobilier', 1);
INSERT IGNORE INTO `addon_inventory` (`name`, `label`, `shared`) VALUES 
    ('society_agentimmo', 'Agent Immobilier', 1);

-- Items
INSERT IGNORE INTO `items` (`name`, `label`, `weight`) VALUES 
    ('cle_logement', 'Clé de logement', 1),
    ('realestate_contract', 'Contrat de vente', 1);

CREATE TABLE IF NOT EXISTS `user_outfits` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `identifier` VARCHAR(60) NOT NULL,
  `name` VARCHAR(50) NOT NULL,
  `skin` LONGTEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS `md_realestate_furniture` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `property_id` INT NOT NULL,
    `model` VARCHAR(100) NOT NULL,
    `x` FLOAT NOT NULL,
    `y` FLOAT NOT NULL,
    `z` FLOAT NOT NULL,
    `rot_x` FLOAT NOT NULL DEFAULT 0.0,
    `rot_y` FLOAT NOT NULL DEFAULT 0.0,
    `rot_z` FLOAT NOT NULL DEFAULT 0.0,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (`property_id`) REFERENCES `md_realestate_properties`(`id`) ON DELETE CASCADE
);
