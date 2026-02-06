
import os
import sys
import django
from django.db import connection

sys.path.append(os.getcwd())
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "school_backend.settings")
django.setup()

def fix_schema():
    with connection.cursor() as cursor:
        try:
            # Check if column exists first
            cursor.execute("SELECT column_name FROM information_schema.columns WHERE table_name = 'teachers' AND column_name = 'nationality'")
            if not cursor.fetchone():
                cursor.execute("ALTER TABLE teachers ADD COLUMN nationality VARCHAR(100);")
                print("Successfully added nationality column.")
            else:
                print("Column 'nationality' already exists.")
        except Exception as e:
            print(f"Error adding column: {e}")

if __name__ == "__main__":
    fix_schema()
