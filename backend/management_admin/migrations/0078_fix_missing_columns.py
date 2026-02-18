from django.db import migrations, models


def add_columns_if_missing(apps, schema_editor):
    from django.db import connection
    with connection.cursor() as cursor:
        for table, col, col_def in [
            ('teachers', 'marital_status', 'VARCHAR(20) NULL'),
            ('gallery_images', 'photo_id', 'VARCHAR(100) NULL'),
        ]:
            cursor.execute(
                "SELECT 1 FROM information_schema.columns WHERE table_name = %s AND column_name = %s",
                [table, col],
            )
            if not cursor.fetchone():
                cursor.execute(f"ALTER TABLE {table} ADD COLUMN {col} {col_def}")


def noop_reverse(apps, schema_editor):
    pass


class Migration(migrations.Migration):

    dependencies = [
        ('management_admin', '0077_remove_event_end_datetime_and_more'),
    ]

    operations = [
        migrations.SeparateDatabaseAndState(
            database_operations=[
                migrations.RunPython(add_columns_if_missing, noop_reverse),
            ],
            state_operations=[
                migrations.AddField(
                    model_name='teacher',
                    name='marital_status',
                    field=models.CharField(blank=True, help_text='Marital status', max_length=20, null=True),
                ),
                migrations.AddField(
                    model_name='galleryimage',
                    name='photo_id',
                    field=models.CharField(blank=True, help_text='Reference to Gallery Photo ID', max_length=100, null=True),
                ),
            ],
        ),
    ]
