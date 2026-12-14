-- MULTIadvent: made by itself on the first start. Only needed if you set up the database by hand.
CREATE TABLE IF NOT EXISTS `multiadvent_opened` (
    `citizenid` varchar(50) NOT NULL,
    `year` smallint unsigned NOT NULL,
    `day` tinyint unsigned NOT NULL,
    `opened_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`citizenid`, `year`, `day`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
