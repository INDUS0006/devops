
import os
import django
from django.db import connection

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'school_backend.settings')
django.setup()

def fix_buses():
    with connection.cursor() as cursor:
        try:
            print("Adding driver_email to buses...")
            cursor.execute("ALTER TABLE buses ADD COLUMN IF NOT EXISTS driver_email varchar(254) DEFAULT '';")
            print("Done.")
        except Exception as e:
            print(f"Error: {e}")

if __name__ == '__main__':
    fix_buses()
