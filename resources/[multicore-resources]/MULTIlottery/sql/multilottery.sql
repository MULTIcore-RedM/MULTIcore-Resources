-- MULTIlottery: made by itself on the first start. Only needed if you set up the database by hand.
CREATE TABLE IF NOT EXISTS `multilottery_state` (
    `id` tinyint unsigned NOT NULL,
    `jackpot` int unsigned NOT NULL DEFAULT 0,
    `round` int unsigned NOT NULL DEFAULT 1,
    `next_draw` int unsigned NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `multilottery_tickets` (
    `id` int unsigned NOT NULL AUTO_INCREMENT,
    `round` int unsigned NOT NULL,
    `citizenid` varchar(50) NOT NULL,
    `name` varchar(100) NOT NULL DEFAULT '',
    `bought_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `multilottery_tickets_round` (`round`, `citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `multilottery_winnings` (
    `citizenid` varchar(50) NOT NULL,
    `amount` int unsigned NOT NULL DEFAULT 0,
    `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`citizenid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `multilottery_history` (
    `id` int unsigned NOT NULL AUTO_INCREMENT,
    `round` int unsigned NOT NULL,
    `name` varchar(100) NOT NULL DEFAULT '',
    `amount` int unsigned NOT NULL DEFAULT 0,
    `tickets` int unsigned NOT NULL DEFAULT 0,
    `players` int unsigned NOT NULL DEFAULT 0,
    `drawn_at` datetime NOT NULL,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
