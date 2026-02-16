# Generated manually to fix: column "team_id" of relation "awards" does not exist

from django.db import migrations


def add_team_id_if_not_exists(apps, schema_editor):
    """Add team_id to awards table if the column does not exist (e.g. migration 0068 not applied)."""
    from django.db import connection
    with connection.cursor() as cursor:
        cursor.execute("""
            DO $$
            BEGIN
                IF NOT EXISTS (
                    SELECT 1 FROM information_schema.columns
                    WHERE table_name = 'awards' AND column_name = 'team_id'
                ) THEN
                    ALTER TABLE awards ADD COLUMN team_id VARCHAR(100) NULL;
                END IF;
            END $$;
        """)


def noop_reverse(apps, schema_editor):
    pass


class Migration(migrations.Migration):

    dependencies = [
        ('management_admin', '0104_alter_rtidocument_options_remove_event_date_and_more'),
    ]

    operations = [
        migrations.RunPython(add_team_id_if_not_exists, noop_reverse),
    ]
