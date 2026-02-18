"""One-off: insert missing main_login migrations into django_migrations so migrate can run."""
import os
import django

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "school_backend.settings")
django.setup()

from django.db import connection

missing = [
    ("main_login", "0002_alter_user_password_hash"),
    ("main_login", "0002_alter_role_name"),
    ("main_login", "0002_add_fcm_device"),
    ("main_login", "0002_financialdetails_user_address_user_date_of_birth_and_more"),
    ("main_login", "0003_user_updated_password"),
    ("main_login", "0003_user_address_user_date_of_birth_user_gender"),
    ("main_login", "0004_alter_user_updated_password"),
    ("main_login", "0004_financialdetails"),
    ("main_login", "0005_add_school_id_to_user"),
    ("main_login", "0005_alter_financialdetails_school_id"),
    ("main_login", "0003_create_driver_role"),
    ("main_login", "0004_fix_driver_role_name"),
    ("main_login", "0005_ensure_driver_role_id_6"),
    ("main_login", "0006_user_notification_seen"),
    ("main_login", "0006_user_reset_otp"),
    ("main_login", "0006_merge_20260119_1450"),
    ("main_login", "0007_merge_0006_merge_20260119_1450_0006_user_reset_otp"),
    ("main_login", "0007_alter_role_name"),
    ("main_login", "0007_merge_20260203_1722"),
    ("main_login", "0008_alter_role_name"),
    ("main_login", "0008_merge_20260128_1212"),
    ("main_login", "0009_merge_0007_alter_role_name_0008_merge_20260128_1212"),
    ("management_admin", "0002_alter_activity_category"),
    ("management_admin", "0002_push_notification_log"),
    ("management_admin", "0003_activity_status"),
    ("management_admin", "0003_add_driver_model"),
    ("management_admin", "0004_remove_activity_status"),
    ("management_admin", "0004_add_bus_driver_email"),
    ("management_admin", "0005_activity_activity_type"),
    ("management_admin", "0005_bus_stop_attendance"),
    ("management_admin", "0006_remove_activity_activity_type"),
    ("management_admin", "0006_add_student_fields_to_bus_stop_attendance"),
    ("management_admin", "0007_alter_event_options_remove_event_date"),
    ("management_admin", "0007_alter_driver_user"),
    ("management_admin", "0008_alter_event_options_event_date"),
    ("management_admin", "0009_remove_galleryimage_photo_id"),
    ("management_admin", "0010_galleryimage_photo_id"),
    ("management_admin", "0011_remove_galleryimage_caption_and_more"),
    ("management_admin", "0012_galleryimage_caption_galleryimage_uploaded_at"),
]
with connection.cursor() as c:
    for app, name in missing:
        c.execute(
            "SELECT 1 FROM django_migrations WHERE app = %s AND name = %s",
            [app, name],
        )
        if c.fetchone():
            print(f"{app}.{name} already present, skip")
            continue
        c.execute(
            "INSERT INTO django_migrations (app, name, applied) VALUES (%s, %s, NOW())",
            [app, name],
        )
        print(f"Inserted {app}.{name}")
print("Done.")
