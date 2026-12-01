resource "random_password" "app" {
  length  = 32
  special = false
}

resource "kubernetes_secret_v1" "app_password" {
  metadata {
    name      = "crdb-app-password"
    namespace = kubernetes_namespace_v1.db.metadata[0].name
  }

  data = {
    password = random_password.app.result
  }
}

# SQL the platform provides next to the repo's migrations (Flyway callbacks, run on every
# migrate). ${app_password} is a Flyway placeholder, hence the doubled dollar sign.
locals {
  platform_sql = {
    "beforeMigrate__roles.sql" = <<-SQL
      CREATE USER IF NOT EXISTS app WITH PASSWORD '$${app_password}';
      ALTER USER app WITH PASSWORD '$${app_password}';
      -- CockroachDB (like PostgreSQL < 15) lets every user create tables in the public schema
      REVOKE CREATE ON SCHEMA public FROM public;
    SQL

    "afterMigrate__grants.sql" = <<-SQL
      GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app;
    SQL
  }
}
