CREATE TABLE `move` (
	`seq` integer PRIMARY KEY AUTOINCREMENT NOT NULL,
	`room` text NOT NULL,
	`author` text NOT NULL,
	`action` text NOT NULL,
	`nonce` text NOT NULL,
	`ts` integer NOT NULL,
	FOREIGN KEY (`room`) REFERENCES `camp`(`code`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE UNIQUE INDEX `act_once` ON `move` (`room`,`author`,`nonce`);--> statement-breakpoint
CREATE INDEX `by_time` ON `move` (`room`,`seq`);--> statement-breakpoint
CREATE TABLE `camp` (
	`code` text PRIMARY KEY NOT NULL,
	`created` integer NOT NULL,
	`updated` integer NOT NULL
);
--> statement-breakpoint
CREATE INDEX `room_expiry` ON `camp` (`updated`);--> statement-breakpoint
CREATE TABLE `seat` (
	`ticket` text PRIMARY KEY NOT NULL,
	`room` text NOT NULL,
	`num` integer NOT NULL,
	`id` text NOT NULL,
	`tick` integer DEFAULT 0 NOT NULL,
	`pose` text NOT NULL,
	`seen` integer NOT NULL,
	FOREIGN KEY (`room`) REFERENCES `camp`(`code`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE UNIQUE INDEX `room_seat` ON `seat` (`room`,`num`);--> statement-breakpoint
CREATE INDEX `by_presence` ON `seat` (`room`,`seen`);
