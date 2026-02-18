# Generated migration for adding updated_password field

from django.db import migrations, models


def add_updated_password_if_missing(apps, schema_editor):
    """Add updated_password to users only if it does not exist (idempotent)."""
    from django.db import connection
    with connection.cursor() as cursor:
        cursor.execute("""
            SELECT 1 FROM information_schema.columns
            WHERE table_name = 'users' AND column_name = 'updated_password'
        """)
        if cursor.fetchone():
            return
        cursor.execute("""
            ALTER TABLE users ADD COLUMN updated_password VARCHAR(255) NULL
        """)


def noop_reverse(apps, schema_editor):
    pass


class Migration(migrations.Migration):

    dependencies = [
        ('main_login', '0002_alter_user_password_hash'),
    ]

    operations = [
        migrations.SeparateDatabaseAndState(
            state_operations=[
                migrations.AddField(
                    model_name='user',
                    name='updated_password',
                    field=models.CharField(blank=True, help_text="User's custom created password (hashed)", max_length=255, null=True),
                ),
            ],
            database_operations=[
                migrations.RunPython(add_updated_password_if_missing, noop_reverse),
            ],
        ),
    ]

