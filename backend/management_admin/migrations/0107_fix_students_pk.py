
from django.db import migrations

class Migration(migrations.Migration):

    dependencies = [
        ('management_admin', '0106_award_certificates_table_if_not_exists'),
    ]

    operations = [
        migrations.RunSQL(
            sql=[
                "ALTER TABLE students ALTER COLUMN email SET NOT NULL;",
                "ALTER TABLE students ADD PRIMARY KEY (email);",
            ],
            reverse_sql=[
                "ALTER TABLE students DROP CONSTRAINT students_pkey;",
            ],
        ),
    ]
