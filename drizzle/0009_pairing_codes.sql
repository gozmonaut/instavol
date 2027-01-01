CREATE TABLE "pairing_codes" (
	"user_id" text NOT NULL,
	"kind" text NOT NULL,
	"code_hash" text NOT NULL,
	"challenge" text NOT NULL,
	"expires_at" timestamp NOT NULL,
	CONSTRAINT "pairing_codes_user_id_kind_pk" PRIMARY KEY("user_id","kind"),
	CONSTRAINT "pairing_codes_code_hash_unique" UNIQUE("code_hash")
);
