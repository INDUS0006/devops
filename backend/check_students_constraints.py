
import os
import django
from django.db import connection

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'school_backend.settings')
django.setup()

def check_constraints():
    with connection.cursor() as cursor:
        print("Checking constraints for 'students' table...")
        # For PostgreSQL
        cursor.execute("""
            SELECT 
                conname AS constraint_name, 
                contype AS constraint_type,
                pg_get_constraintdef(c.oid) AS constraint_def
            FROM pg_constraint c
            JOIN pg_namespace n ON n.oid = c.connamespace
            WHERE n.nspname = 'public' 
            AND conrelid = 'students'::regclass;
        """)
        rows = cursor.fetchall()
        if not rows:
            print("No constraints found on 'students' table.")
        for row in rows:
            print(f"Name: {row[0]}, Type: {row[1]}, Def: {row[2]}")

if __name__ == '__main__':
    check_constraints()
