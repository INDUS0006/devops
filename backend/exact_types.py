
import os
import django

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'school_backend.settings')
django.setup()

from teacher.models import Exam

print("--- DISTINCT EXAM TYPES ---")
types = Exam.objects.values_list('exam_type', flat=True).distinct()
for t in types:
    print(f"TYPE: '{t}'")
