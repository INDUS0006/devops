# Ensure all 6 roles exist and backfill role_id for users in financial_details

from django.db import migrations


def ensure_roles_and_backfill(apps, schema_editor):
    Role = apps.get_model('main_login', 'Role')
    User = apps.get_model('main_login', 'User')
    FinancialDetails = apps.get_model('main_login', 'FinancialDetails')
    
    # Fixed role names (order: 1=super_admin, 2=management_admin, 3=teacher, 4=student_parent, 5=financial, 6=driver)
    role_specs = [
        ('super_admin', 'Super Admin'),
        ('management_admin', 'Management Admin'),
        ('teacher', 'Teacher'),
        ('student_parent', 'Student/Parent'),
        ('financial', 'Financial Admin'),
        ('driver_bus', 'Driver/Bus Staff'),
    ]
    for name, description in role_specs:
        Role.objects.get_or_create(
            name=name,
            defaults={'description': description}
        )
    
    # Backfill role_id for users whose email is in financial_details but role_id is null
    financial_role = Role.objects.filter(name='financial').first()
    if financial_role:
        financial_emails = set(
            FinancialDetails.objects.values_list('email', flat=True).distinct()
        )
        User.objects.filter(
            email__in=financial_emails,
            role_id__isnull=True
        ).update(role_id=financial_role.pk)


def noop(apps, schema_editor):
    pass


class Migration(migrations.Migration):

    dependencies = [
        ('main_login', '0011_alter_role_name'),
    ]

    operations = [
        migrations.RunPython(ensure_roles_and_backfill, noop),
    ]
