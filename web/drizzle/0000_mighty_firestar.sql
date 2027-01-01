CREATE TABLE `commands` (
	`id` varchar(36) NOT NULL,
	`device_id` varchar(64) NOT NULL,
	`type` varchar(32) NOT NULL,
	`payload` json NOT NULL,
	`status` varchar(16) NOT NULL,
	`expires_at` datetime(3) NOT NULL,
	`acked_at` datetime(3),
	`ack_detail` json,
	`created_at` datetime(3) NOT NULL,
	CONSTRAINT `commands_id` PRIMARY KEY(`id`)
);
--> statement-breakpoint
CREATE TABLE `devices` (
	`id` varchar(64) NOT NULL,
	`device_key_hash` varchar(255) NOT NULL,
	`pairing_code_hash` varchar(64),
	`owner_id` varchar(36),
	`name` varchar(100),
	`last_seen_at` datetime(3),
	`sleep_until` datetime(3),
	`created_at` datetime(3) NOT NULL,
	`updated_at` datetime(3) NOT NULL,
	CONSTRAINT `devices_id` PRIMARY KEY(`id`)
);
--> statement-breakpoint
CREATE TABLE `logs` (
	`id` varchar(64) NOT NULL,
	`device_id` varchar(64) NOT NULL,
	`level` varchar(16) NOT NULL,
	`code` varchar(64) NOT NULL,
	`message` varchar(500) NOT NULL,
	`created_at` datetime(3) NOT NULL,
	CONSTRAINT `logs_id` PRIMARY KEY(`id`)
);
--> statement-breakpoint
CREATE TABLE `rate_limits` (
	`key` varchar(128) NOT NULL,
	`attempts` int NOT NULL DEFAULT 1,
	`window_start` datetime(3) NOT NULL,
	`blocked_until` datetime(3),
	CONSTRAINT `rate_limits_key` PRIMARY KEY(`key`)
);
--> statement-breakpoint
CREATE TABLE `readings` (
	`id` bigint unsigned AUTO_INCREMENT NOT NULL,
	`device_id` varchar(64) NOT NULL,
	`temperature_c` double NOT NULL,
	`turbidity_raw` double NOT NULL,
	`water_level` varchar(16) NOT NULL,
	`pump_on` boolean NOT NULL,
	`filter_cleaning` boolean NOT NULL,
	`recorded_at` datetime(3) NOT NULL,
	CONSTRAINT `readings_id` PRIMARY KEY(`id`)
);
--> statement-breakpoint
CREATE TABLE `refresh_tokens` (
	`id` varchar(36) NOT NULL,
	`user_id` varchar(36) NOT NULL,
	`token_hash` varchar(64) NOT NULL,
	`expires_at` datetime(3) NOT NULL,
	`revoked_at` datetime(3),
	`created_at` datetime(3) NOT NULL,
	CONSTRAINT `refresh_tokens_id` PRIMARY KEY(`id`),
	CONSTRAINT `refresh_tokens_hash_idx` UNIQUE(`token_hash`)
);
--> statement-breakpoint
CREATE TABLE `schedules` (
	`id` varchar(36) NOT NULL,
	`device_id` varchar(64) NOT NULL,
	`hour` int NOT NULL,
	`minute` int NOT NULL,
	`portions` int NOT NULL DEFAULT 1,
	`enabled` boolean NOT NULL DEFAULT true,
	`created_at` datetime(3) NOT NULL,
	CONSTRAINT `schedules_id` PRIMARY KEY(`id`)
);
--> statement-breakpoint
CREATE TABLE `settings` (
	`device_id` varchar(64) NOT NULL,
	`temp_warning_c` double NOT NULL DEFAULT 30,
	`temp_danger_c` double NOT NULL DEFAULT 32,
	`turbidity_warning` double NOT NULL DEFAULT 40,
	`turbidity_danger` double NOT NULL DEFAULT 70,
	`max_manual_feeds_per_day` int NOT NULL DEFAULT 3,
	`updated_at` datetime(3) NOT NULL,
	CONSTRAINT `settings_device_id` PRIMARY KEY(`device_id`)
);
--> statement-breakpoint
CREATE TABLE `users` (
	`id` varchar(36) NOT NULL,
	`email` varchar(255) NOT NULL,
	`password_hash` varchar(255) NOT NULL,
	`created_at` datetime(3) NOT NULL,
	CONSTRAINT `users_id` PRIMARY KEY(`id`),
	CONSTRAINT `users_email_idx` UNIQUE(`email`)
);
--> statement-breakpoint
ALTER TABLE `commands` ADD CONSTRAINT `commands_device_id_devices_id_fk` FOREIGN KEY (`device_id`) REFERENCES `devices`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `devices` ADD CONSTRAINT `devices_owner_id_users_id_fk` FOREIGN KEY (`owner_id`) REFERENCES `users`(`id`) ON DELETE set null ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `logs` ADD CONSTRAINT `logs_device_id_devices_id_fk` FOREIGN KEY (`device_id`) REFERENCES `devices`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `readings` ADD CONSTRAINT `readings_device_id_devices_id_fk` FOREIGN KEY (`device_id`) REFERENCES `devices`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `refresh_tokens` ADD CONSTRAINT `refresh_tokens_user_id_users_id_fk` FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `schedules` ADD CONSTRAINT `schedules_device_id_devices_id_fk` FOREIGN KEY (`device_id`) REFERENCES `devices`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE `settings` ADD CONSTRAINT `settings_device_id_devices_id_fk` FOREIGN KEY (`device_id`) REFERENCES `devices`(`id`) ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
CREATE INDEX `commands_device_status_idx` ON `commands` (`device_id`,`status`);--> statement-breakpoint
CREATE INDEX `devices_owner_idx` ON `devices` (`owner_id`);--> statement-breakpoint
CREATE INDEX `devices_pairing_hash_idx` ON `devices` (`pairing_code_hash`);--> statement-breakpoint
CREATE INDEX `logs_device_created_idx` ON `logs` (`device_id`,`created_at`);--> statement-breakpoint
CREATE INDEX `readings_device_recorded_idx` ON `readings` (`device_id`,`recorded_at`);--> statement-breakpoint
CREATE INDEX `refresh_tokens_user_idx` ON `refresh_tokens` (`user_id`);