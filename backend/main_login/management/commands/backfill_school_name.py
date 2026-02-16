"""
Backfill school_name for records that have school_id but school_name is null.
Usage: python manage.py backfill_school_name
"""
from django.core.management.base import BaseCommand
from django.db.models import Q
from main_login.utils import get_school_name_by_id


def backfill_model(Model, label, school_id_attr='school_id', school_name_attr='school_name'):
    """Update records where school_id is set but school_name is null."""
    qs = Model.objects.exclude(Q(**{school_id_attr: None}) | Q(**{school_id_attr: ''}))
    qs = qs.filter(Q(**{school_name_attr: None}) | Q(**{school_name_attr: ''}))
    count = 0
    for obj in qs:
        sid = getattr(obj, school_id_attr)
        if not sid:
            continue
        name = get_school_name_by_id(sid)
        if name:
            setattr(obj, school_name_attr, name)
            obj.save(update_fields=[school_name_attr])
            count += 1
    return count


class Command(BaseCommand):
    help = 'Backfill school_name for records that have school_id but null school_name'

    def handle(self, *args, **options):
        total = 0
        try:
            from teacher.models import (
                Class, ClassStudent, Attendance, Assignment, Exam, Grade,
                Timetable, StudyMaterial, Project, StudentProject, Task, Homework,
            )
            for Model, label in [
                (Class, 'Class'), (ClassStudent, 'ClassStudent'), (Attendance, 'Attendance'),
                (Assignment, 'Assignment'), (Exam, 'Exam'), (Grade, 'Grade'),
                (Timetable, 'Timetable'), (StudyMaterial, 'StudyMaterial'),
                (Project, 'Project'), (StudentProject, 'StudentProject'),
                (Task, 'Task'), (Homework, 'Homework'),
            ]:
                n = backfill_model(Model, label)
                total += n
                if n:
                    self.stdout.write(self.style.SUCCESS(f'{label}: updated {n}'))
        except Exception as e:
            self.stdout.write(self.style.WARNING(f'teacher models: {e}'))
        try:
            from management_admin.models import File
            from student_parent.models import Parent
            n = backfill_model(File, 'File')
            total += n
            if n:
                self.stdout.write(self.style.SUCCESS(f'File: updated {n}'))
            n = backfill_model(Parent, 'Parent')
            total += n
            if n:
                self.stdout.write(self.style.SUCCESS(f'Parent: updated {n}'))
        except Exception as e:
            self.stdout.write(self.style.WARNING(f'other: {e}'))
        try:
            from management_admin.models import Fee
            qs = Fee.objects.filter(
                Q(school_name__isnull=True) | Q(school_name='')
            ).exclude(Q(school_id__isnull=True) | Q(school_id=''))
            n = 0
            for obj in qs:
                name = get_school_name_by_id(obj.school_id)
                if name:
                    obj.school_name = name
                    obj.save(update_fields=['school_name'])
                    n += 1
            total += n
            if n:
                self.stdout.write(self.style.SUCCESS(f'Fee (management): updated {n}'))
        except Exception as e:
            self.stdout.write(self.style.WARNING(f'Fee: {e}'))
        self.stdout.write(self.style.SUCCESS(f'\nTotal backfilled: {total}'))
