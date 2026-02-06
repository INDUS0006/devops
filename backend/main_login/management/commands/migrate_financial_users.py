"""
Migrate existing financial users from users table to financial_details table
"""
from django.core.management.base import BaseCommand
from main_login.models import User, Role, FinancialDetails
from django.contrib.auth.hashers import make_password

class Command(BaseCommand):
    help = 'Migrate existing financial users to financial_details table'

    def handle(self, *args, **kwargs):
        # Get all users with financial role
        try:
            financial_role = Role.objects.get(name='financial')
        except Role.DoesNotExist:
            self.stdout.write(self.style.ERROR('Financial role does not exist'))
            return

        financial_users = User.objects.filter(role=financial_role, is_active=True)
        
        self.stdout.write(f'Found {financial_users.count()} financial user(s) in users table')
        
        migrated_count = 0
        skipped_count = 0
        
        for user in financial_users:
            # Check if already exists in financial_details
            if FinancialDetails.objects.filter(email=user.email).exists():
                self.stdout.write(self.style.WARNING(f'Skipping {user.email} - already exists in financial_details'))
                skipped_count += 1
                continue
            
            # Create entry in financial_details
            full_name = f"{user.first_name} {user.last_name}".strip()
            if not full_name:
                full_name = user.username
            
            financial_detail = FinancialDetails(
                email=user.email,
                full_name=full_name,
                phone=user.mobile or '',
                address=user.address or '',
                date_of_birth=user.date_of_birth,
                gender=user.gender or '',
                school_id=user.school_id or '',
                password=user.password,  # Copy the hashed password
                is_active=user.is_active
            )
            financial_detail.save()
            
            self.stdout.write(self.style.SUCCESS(f'Migrated {user.email} to financial_details'))
            migrated_count += 1
        
        self.stdout.write(self.style.SUCCESS(f'\nMigration complete!'))
        self.stdout.write(f'  Migrated: {migrated_count}')
        self.stdout.write(f'  Skipped: {skipped_count}')
