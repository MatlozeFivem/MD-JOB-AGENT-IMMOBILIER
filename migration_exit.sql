-- Migration: Add custom exit coordinates to properties
ALTER TABLE `md_realestate_properties`
ADD COLUMN `exit_x` FLOAT DEFAULT NULL,
ADD COLUMN `exit_y` FLOAT DEFAULT NULL,
ADD COLUMN `exit_z` FLOAT DEFAULT NULL;
