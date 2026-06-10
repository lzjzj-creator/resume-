import os

# Tests must never connect to a developer or production PostgreSQL/Supabase database.
os.environ.setdefault("APP_ENV", "test")
os.environ["FORCE_SQLITE"] = "1"
os.environ["DATABASE_URL"] = ""
os.environ["SUPABASE_DATABASE_URL"] = ""
os.environ["POSTGRES_URL"] = ""
