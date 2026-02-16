# Created to fix: relation "award_certificates" does not exist

from django.db import migrations


def create_award_certificates_if_not_exists(apps, schema_editor):
    """Create award_certificates table if it does not exist."""
    from django.db import connection
    with connection.cursor() as cursor:
        cursor.execute("""
            CREATE TABLE IF NOT EXISTS award_certificates (
                id BIGSERIAL PRIMARY KEY,
                document VARCHAR(100) NOT NULL,
                student_id VARCHAR(100) NULL,
                created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
                award_id BIGINT NOT NULL REFERENCES awards(id) ON DELETE CASCADE
            );
        """)


def noop_reverse(apps, schema_editor):
    pass


class Migration(migrations.Migration):

    dependencies = [
        ('management_admin', '0105_award_team_id_if_not_exists'),
    ]

    operations = [
        migrations.RunPython(create_award_certificates_if_not_exists, noop_reverse),
    ]
