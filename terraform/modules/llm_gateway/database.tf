################################################################################
# Database
# Holds LiteLLM's keys, teams, budgets and request logs. The admin UI needs it.
################################################################################
resource "aws_db_instance" "litellm" {
  identifier     = var.name
  engine         = "postgres"
  engine_version = "16"
  instance_class = var.database_instance_class

  db_name             = "litellm"
  username            = "litellm"
  password_wo         = ephemeral.aws_secretsmanager_secret_version.database_password.secret_string
  password_wo_version = 1

  storage_type          = "gp3"
  allocated_storage     = 20
  max_allocated_storage = 100 # GB. It grows by itself up to this size
  storage_encrypted     = true

  db_subnet_group_name   = aws_db_subnet_group.litellm.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false

  backup_retention_period   = 7 # days
  deletion_protection       = var.protect_database
  skip_final_snapshot       = !var.protect_database
  final_snapshot_identifier = "${var.name}-final"
}

resource "aws_db_subnet_group" "litellm" {
  name       = var.name
  subnet_ids = var.database_subnet_ids
}

# Reads the stored password back, so the database and the secret always match
ephemeral "aws_secretsmanager_secret_version" "database_password" {
  secret_id = aws_secretsmanager_secret_version.this["database-password"].secret_id
}
