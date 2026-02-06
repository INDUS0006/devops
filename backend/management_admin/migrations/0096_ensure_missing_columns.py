from django.db import migrations

class Migration(migrations.Migration):

    dependencies = [
        ('management_admin', '0095_alter_examination_management_exam_section'),
    ]

    operations = [
        migrations.RunSQL(
            sql="""
            -- Ensure activity status exists
            ALTER TABLE school_activities ADD COLUMN IF NOT EXISTS status varchar(50) DEFAULT 'Active';
            
            -- Ensure event datetime fields exist (if they were dropped or never created)
            ALTER TABLE events ADD COLUMN IF NOT EXISTS start_datetime timestamp with time zone;
            ALTER TABLE events ADD COLUMN IF NOT EXISTS end_datetime timestamp with time zone;
            
            -- Ensure award document exists
            ALTER TABLE awards ADD COLUMN IF NOT EXISTS document varchar(100);
            """,
            reverse_sql="""
            -- Reverse is risky for IF NOT EXISTS additions so we just keep it empty or drop if certain
            -- ALTER TABLE school_activities DROP COLUMN IF EXISTS status;
            """
        ),
    ]
