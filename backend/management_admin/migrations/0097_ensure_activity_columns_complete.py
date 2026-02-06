from django.db import migrations

class Migration(migrations.Migration):

    dependencies = [
        ('management_admin', '0096_ensure_missing_columns'),
    ]

    operations = [
        migrations.RunSQL(
            sql="""
            -- Activity Table (school_activities) - adding missing date and text fields
            ALTER TABLE school_activities ADD COLUMN IF NOT EXISTS start_date date;
            ALTER TABLE school_activities ADD COLUMN IF NOT EXISTS end_date date;
            ALTER TABLE school_activities ADD COLUMN IF NOT EXISTS description text;
            ALTER TABLE school_activities ADD COLUMN IF NOT EXISTS requirements text;
            ALTER TABLE school_activities ADD COLUMN IF NOT EXISTS notes text;
            
            -- Ensure any other missing fields that might cause issues later
            ALTER TABLE events ADD COLUMN IF NOT EXISTS description text;
            ALTER TABLE events ADD COLUMN IF NOT EXISTS location varchar(255);
            ALTER TABLE events ADD COLUMN IF NOT EXISTS organizer varchar(255);
            """,
            reverse_sql="""
            -- Reverse intentionally left blank or commented to avoid accidental data loss
            """
        ),
    ]
