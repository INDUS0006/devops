
import os
import sys
import django
from django.db import connection

sys.path.append(os.getcwd())
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "school_backend.settings")
django.setup()

def check_columns():
    with open('columns_debugV2.txt', 'w') as f:
        with connection.cursor() as cursor:
            cursor.execute("SELECT column_name FROM information_schema.columns WHERE table_name = 'teachers'")
            columns = [row[0] for row in cursor.fetchall()]
            f.write(f"Columns in 'teachers' table: {columns}\n")

if __name__ == "__main__":
    check_columns()
