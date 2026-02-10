"""
Backfill the students table from approved admissions.
Creates a Student row for every NewAdmission with status='Approved' that does not yet have one.
Use this to populate students with "old" approved admission data.
"""
from django.core.management.base import BaseCommand
from django.db import transaction
from management_admin.models import NewAdmission, Student
from super_admin.models import School


class Command(BaseCommand):
    help = (
        'Create Student records for all approved admissions that do not yet have a student. '
        'Use --school-id to set school on admissions that have no school_id (optional).'
    )

    def add_arguments(self, parser):
        parser.add_argument(
            '--school-id',
            type=str,
            default=None,
            help='School ID to set on admissions that have no school_id (optional). If omitted, admissions without school_id use the first school in DB.',
        )
        parser.add_argument(
            '--dry-run',
            action='store_true',
            help='Only print what would be done, do not create students.',
        )

    def handle(self, *args, **options):
        school_id = options['school_id']
        dry_run = options['dry_run']

        if dry_run:
            self.stdout.write(self.style.WARNING('DRY RUN – no changes will be saved.'))

        # Optionally validate school_id
        if school_id:
            try:
                School.objects.get(school_id=school_id)
            except School.DoesNotExist:
                self.stdout.write(self.style.ERROR(f'School with school_id="{school_id}" not found.'))
                return

        approved = NewAdmission.objects.filter(status='Approved').order_by('created_at')
        total = approved.count()
        created_count = 0
        updated_count = 0
        skip_count = 0
        error_count = 0

        for admission in approved:
            # Check if a student already exists for this admission
            existing = None
            if admission.admission_number:
                existing = Student.objects.filter(admission_number=admission.admission_number).first()
            if not existing and admission.email:
                existing = Student.objects.filter(email=admission.email).first()

            if existing:
                skip_count += 1
                if total <= 20:
                    self.stdout.write(f'Skip (student exists): {admission.student_id} / {admission.email}')
                continue

            if dry_run:
                self.stdout.write(f'Would create student: {admission.student_id} / {admission.student_name} / {admission.email}')
                created_count += 1
                continue

            try:
                with transaction.atomic():
                    # Set school_id on admission if missing and we have one
                    if not admission.school_id and school_id:
                        admission.school_id = school_id
                        admission.save(update_fields=['school_id'])
                    elif not admission.school_id and not school_id:
                        first_school = School.objects.first()
                        if first_school:
                            admission.school_id = first_school.school_id
                            admission.save(update_fields=['school_id'])

                    student = admission.create_student_from_admission()
                    if student:
                        created_count += 1
                        self.stdout.write(self.style.SUCCESS(f'Created student: {student.student_id} / {student.student_name}'))
            except Exception as e:
                error_count += 1
                self.stdout.write(self.style.ERROR(f'Error for admission {admission.student_id}: {e}'))

        self.stdout.write('')
        self.stdout.write(
            self.style.SUCCESS(
                f'Done. Created: {created_count}, Skipped (already exist): {skip_count}, Errors: {error_count}'
            )
        )
