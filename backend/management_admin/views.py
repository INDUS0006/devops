"""
Views for management_admin app - API layer for App 2
"""
import random
import string
from rest_framework import viewsets, status, filters
from rest_framework.parsers import MultiPartParser, FormParser
from rest_framework.decorators import action, api_view, permission_classes
from rest_framework.response import Response
from rest_framework.permissions import IsAuthenticated, AllowAny
from django_filters.rest_framework import DjangoFilterBackend
import openpyxl
from io import BytesIO
from django.http import HttpResponse
from django.core.files.base import ContentFile
from .models import (
    File, Department, Teacher, Student, DashboardStats, NewAdmission,
    Examination_management, Fee, PaymentHistory, Bus, BusStop, BusStopStudent,
    Driver,
    Event, Award, AwardCertificate, CampusFeature, Activity, Gallery, GalleryImage,
    PushNotificationLog, Curriculum, RTIDocument,
)
from super_admin.models import School
from main_login.models import User, Role, FinancialDetails
from .serializers import (
    FileSerializer,
    DepartmentSerializer,
    TeacherSerializer,
    StudentSerializer,
    DashboardStatsSerializer,
    NewAdmissionSerializer,
    ExaminationManagementSerializer,
    FeeSerializer,
    BusSerializer,
    BusStopSerializer,
    BusStopStudentSerializer,
    EventSerializer,
    AwardSerializer,
    CampusFeatureSerializer,
    ActivitySerializer,
    GallerySerializer,
    GalleryImageSerializer,
    PushNotificationLogSerializer,
    CurriculumSerializer,
    RTIDocumentSerializer,
    StudyMaterialSerializer,
)

# Import Timetable model and serializer from teacher app
from teacher.models import Timetable, TimetableException, StudyMaterial, Class, Exam, Attendance, Grade
from django.utils.dateparse import parse_datetime
from django.utils import timezone
from datetime import timedelta
from teacher.serializers import TimetableSerializer
# Import Notification from student_parent app
from student_parent.models import Notification
from student_parent.serializers import NotificationSerializer
from main_login.permissions import IsManagementAdmin, IsFinancial, IsReadOnly, IsTeacher
from main_login.mixins import SchoolFilterMixin
from main_login.utils import get_user_school_id
from django.conf import settings
from django.db import transaction
from django.db.models import Q, Count, Avg, F, ExpressionWrapper, FloatField



class FileViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for File uploads (profile photos)"""
    queryset = File.objects.all()
    serializer_class = FileSerializer
    permission_classes = [IsAuthenticated]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['file_type', 'school_id']
    search_fields = ['file_name']
    ordering_fields = ['created_at']
    ordering = ['-created_at']
    
    def perform_create(self, serializer):
        """Set uploaded_by and school_id when creating file"""
        school_id = get_user_school_id(self.request.user)
        serializer.save(
            uploaded_by=self.request.user,
            school_id=school_id
        )



# Teacher ViewSet


class TeacherViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Teacher management"""
    queryset = Teacher.objects.all()
    serializer_class = TeacherSerializer
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['department', 'is_active']
    search_fields = ['user__first_name', 'user__last_name', 'employee_no', 'email', 'first_name', 'last_name']
    ordering_fields = ['joining_date', 'created_at']
    ordering = ['-created_at']

    def get_permissions(self):
        """Require authentication for list/retrieve to ensure school filtering works"""
        # Changed: Require authentication for list/retrieve to enable school filtering
        if self.action in ['list', 'retrieve']:
            return [IsAuthenticated()]  # Changed from AllowAny() to ensure school filtering
        if self.action in ['create', 'destroy']:
            return [AllowAny()]  # Keep AllowAny for create/destroy if needed
        
        # Default: IsAuthenticated and (IsManagementAdmin or IsFinancial+ReadOnly)
        return [IsAuthenticated(), (IsManagementAdmin | (IsFinancial & IsReadOnly))()]
    
    def perform_create(self, serializer):
        """Override to ensure school_id is set correctly when creating teachers"""
        school_id = self.get_school_id()
        
        # Check if user is super admin
        if hasattr(self.request.user, 'role') and self.request.user.role:
            if self.request.user.role.name == 'super_admin':
                # Super admin can set school_id manually or leave it
                # If school_id is provided in data, use it; otherwise let it be set from department
                super().perform_create(serializer)
                # After save, ensure school_id and school_name are set from department if not already set
                teacher = serializer.instance
                if teacher and teacher.department_id:
                    from management_admin.models import Department
                    try:
                        department = Department.objects.select_related('school').get(pk=teacher.department_id)
                        if department.school:
                            department_school_id = department.school.school_id
                            department_school_name = department.school.school_name
                            needs_save = False
                            # Always update school_id if it's different
                            if not teacher.school_id or teacher.school_id != department_school_id:
                                teacher.school_id = department_school_id
                                needs_save = True
                            # Always update school_name if it's missing or different (even if school_id is already set)
                            if not teacher.school_name or teacher.school_name != department_school_name:
                                teacher.school_name = department_school_name
                                needs_save = True
                            if needs_save:
                                teacher.save(update_fields=['school_id', 'school_name'])
                    except Department.DoesNotExist:
                        pass
                return
        
        # For non-super-admin users, automatically set school_id
        serializer.save()
        
        # After save, ensure school_id and school_name are set
        teacher = serializer.instance
        if teacher:
            # First, try to get school_id and school_name from department's school
            if teacher.department:
                # Refresh department to ensure school relationship is loaded
                from management_admin.models import Department
                try:
                    department = Department.objects.select_related('school').get(pk=teacher.department_id)
                    if department.school:
                        department_school_id = department.school.school_id
                        department_school_name = department.school.school_name
                        needs_save = False
                        # Always update school_id if it's different
                        if not teacher.school_id or teacher.school_id != department_school_id:
                            teacher.school_id = department_school_id
                            needs_save = True
                        # Always update school_name if it's missing or different (even if school_id is already set)
                        if not teacher.school_name or teacher.school_name != department_school_name:
                            teacher.school_name = department_school_name
                            needs_save = True
                        if needs_save:
                            teacher.save(update_fields=['school_id', 'school_name'])
                except Department.DoesNotExist:
                    pass
            # If no department or department has no school, use school_id from user context
            elif school_id and not teacher.school_id:
                from super_admin.models import School
                try:
                    school = School.objects.get(school_id=school_id)
                    teacher.school_id = school_id
                    teacher.school_name = school.school_name
                    teacher.save(update_fields=['school_id', 'school_name'])
                except School.DoesNotExist:
                    pass
    
    def create(self, request, *args, **kwargs):
        """
        Override create to allow creation even if school_id is not found initially.
        school_id will be auto-populated from department when teacher is saved.
        This completely bypasses the SchoolFilterMixin.create() check.
        Also handles profile photo upload.
        """
        # Handle profile photo upload if present
        profile_photo_file = request.FILES.get('profile_photo')
        profile_photo_url = None
        
        if profile_photo_file:
            # Save file and get the URL/path
            from django.core.files.storage import default_storage
            from django.utils import timezone
            import os
            
            # Generate filename with timestamp to avoid conflicts
            file_ext = os.path.splitext(profile_photo_file.name)[1]
            timestamp = timezone.now().strftime('%Y%m%d_%H%M%S')
            filename = f'profile_photos/{timestamp}_{profile_photo_file.name}'
            
            # Save file using default storage
            saved_path = default_storage.save(filename, profile_photo_file)
            # Get the URL for the saved file
            profile_photo_url = default_storage.url(saved_path)
        
        # Prepare data for serializer
        data = request.data.dict() if hasattr(request.data, 'dict') else dict(request.data)
        if 'profile_photo' in data:
            if profile_photo_file:
                # Remove the file from data, we'll add the URL instead
                del data['profile_photo']
            elif isinstance(data['profile_photo'], str):
                # If profile_photo is already a string (URL), use it
                profile_photo_url = data['profile_photo']
        
        if profile_photo_url:
            data['profile_photo'] = profile_photo_url
        
        # Get serializer
        serializer = self.get_serializer(data=data)
        
        # Validate and log errors if validation fails
        if not serializer.is_valid():
            import logging
            logger = logging.getLogger(__name__)
            logger.error(f"Teacher creation validation failed: {serializer.errors}")
            logger.error(f"Request data: {data}")
            return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)
        
        # Call perform_create which will handle school_id assignment
        # This allows creation even if school_id is not found (will be set from department)
        self.perform_create(serializer)
        headers = self.get_success_headers(serializer.data)
        return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)
    
    def get_queryset(self):
        """
        Override to filter by school_id using SchoolFilterMixin logic.
        Now all list/retrieve requests are authenticated, so filtering will always work.
        """
        # Call SchoolFilterMixin's get_queryset to get proper filtering
        queryset = super(SchoolFilterMixin, self).get_queryset()
        
        # All requests should be authenticated now (due to permission change above)
        # But keep the check for safety
        if not self.request.user.is_authenticated:
            return queryset.none()  # Changed: Return empty instead of all teachers
        
        # Check if user is super admin
        if hasattr(self.request.user, 'role') and self.request.user.role:
            if self.request.user.role.name == 'super_admin':
                # Super admin can see all teachers
                return queryset
        
        # Get school_id for filtering
        school_id = self.get_school_id()
        
        # Debug logging
        import logging
        logger = logging.getLogger(__name__)
        logger.debug(f"TeacherViewSet - User: {self.request.user.username}, School ID: {school_id}")
        
        # For non-super-admin users, filter by school_id
        if school_id:
            # Filter by school_id
            queryset = queryset.filter(school_id=school_id)
            logger.debug(f"Filtered teachers by school_id={school_id}, count: {queryset.count()}")
        else:
            logger.warning(f"No school_id found for user {self.request.user.username}")
            # If no school_id found for authenticated user, return empty queryset
            return queryset.none()
        
        return queryset


class StudentViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Student management"""
    queryset = Student.objects.all()
    serializer_class = StudentSerializer
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['school', 'applying_class', 'category', 'gender', 'student_id']
    search_fields = ['student_name', 'parent_name', 'admission_number', 'email']
    ordering_fields = ['created_at', 'student_name']
    ordering = ['-created_at']

    def get_permissions(self):
        """Require authentication for list/retrieve to ensure school filtering works"""
        # Changed: Require authentication for list/retrieve to enable school filtering
        if self.action in ['list', 'retrieve']:
            return [IsAuthenticated()]  # Changed from AllowAny() to ensure school filtering
        if self.action in ['create', 'destroy']:
            return [AllowAny()]  # Keep AllowAny for create/destroy if needed
        
        # Default: IsAuthenticated and (IsManagementAdmin or IsFinancial+ReadOnly)
        return [IsAuthenticated(), (IsManagementAdmin | (IsFinancial & IsReadOnly))()]
    
    def get_queryset(self):
        """
        Override to ensure school_id filtering is applied when user is authenticated.
        Now all list/retrieve requests are authenticated, so filtering will always work.
        """
        # Get base queryset
        queryset = super(SchoolFilterMixin, self).get_queryset()
        
        # All requests should be authenticated now (due to permission change above)
        # But keep the check for safety
        if not self.request.user.is_authenticated:
            return queryset.none()  # Changed: Return empty instead of all students
        
        # For authenticated users, apply school filtering via SchoolFilterMixin
        # Check if user is super admin (should see all data)
        if hasattr(self.request.user, 'role') and self.request.user.role:
            if self.request.user.role.name == 'super_admin':
                return queryset
        
        # Get school_id for current user
        school_id = self.get_school_id()
        
        # Debug logging
        import logging
        logger = logging.getLogger(__name__)
        logger.debug(f"StudentViewSet - User: {self.request.user.username}, School ID: {school_id}")
        
        if not school_id:
            logger.warning(f"No school_id found for user {self.request.user.username}")
            # If no school_id found for authenticated user, return empty queryset
            return queryset.none()
        
        # Filter by school_id (Student model has 'school' ForeignKey)
        queryset = queryset.filter(school__school_id=school_id)
        logger.debug(f"Filtered students by school__school_id={school_id}, count: {queryset.count()}")
        
        return queryset
    
    @action(detail=False, methods=['get'])
    def sections(self, request):
        """Get distinct sections for a specific class or all sections if class_name is not provided"""
        class_name = request.query_params.get('class_name')
        
        # Use get_queryset() to ensure we filter by the user's school
        queryset = self.get_queryset()
        
        if class_name:
            queryset = queryset.filter(applying_class=class_name)
        
        # Get distinct sections
        sections = queryset.values_list('section', flat=True).distinct().order_by('section')
        
        # Filter out empty sections if any
        sections = [s for s in sections if s]
        
        return Response(sections) # Returning list directly as expected by frontend map() call

    def perform_create(self, serializer):
        """Override to ensure school is set correctly when creating students"""
        school_id = self.get_school_id()
        
        # Check if user is super admin
        if hasattr(self.request.user, 'role') and self.request.user.role:
            if self.request.user.role.name == 'super_admin':
                # Super admin can set school manually or leave it
                # If school is provided in data, use it; otherwise let it be set manually
                if 'school' not in serializer.validated_data:
                    # Try to get school from request data
                    school_id_from_request = self.request.data.get('school')
                    if school_id_from_request:
                        from super_admin.models import School
                        try:
                            school = School.objects.get(school_id=school_id_from_request)
                            serializer.save(school=school)
                            return
                        except School.DoesNotExist:
                            pass
                super().perform_create(serializer)
                return
        
        # For non-super-admin users, automatically set school
        if school_id:
            from super_admin.models import School
            try:
                school = School.objects.get(school_id=school_id)
                # Always set school, even if provided in data (to prevent cross-school data)
                serializer.save(school=school)
                return
            except School.DoesNotExist:
                pass
        
        # If no school_id found and user is authenticated, this is an error
        if self.request.user.is_authenticated:
            from rest_framework.exceptions import ValidationError
            raise ValidationError({
                'school': 'No school associated with your account. Please contact administrator.'
            })
        
        # If user is not authenticated, try to use school from serializer if provided
        # Otherwise, let parent handle it (might fail validation)
        student = serializer.save()
        
        # Auto-link user if email matches and user exists
        if student.email:
            from main_login.models import User
            try:
                user = User.objects.get(email=student.email)
                if not student.user:
                    student.user = user
                    student.save()
            except User.DoesNotExist:
                pass
        
        return student


class NewAdmissionViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for New Admission management"""
    queryset = NewAdmission.objects.all()
    serializer_class = NewAdmissionSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['status', 'applying_class', 'category', 'gender', 'student_id']
    search_fields = ['student_name', 'parent_name', 'parent_phone', 'email', 'admission_number', 'student_id']
    ordering_fields = ['created_at', 'status', 'student_name']
    ordering = ['-created_at']

    def get_queryset(self):
        """Include admissions for this school, or with null school_id (so they can be approved and assigned)."""
        queryset = NewAdmission.objects.all()
        if hasattr(self.request.user, 'role') and self.request.user.role and self.request.user.role.name == 'super_admin':
            return queryset
        school_id = self.get_school_id()
        if not school_id:
            return queryset.none()
        return queryset.filter(Q(school_id=school_id) | Q(school_id__isnull=True) | Q(school_id=''))

    def create(self, request, *args, **kwargs):
        """Override create to provide better error messages"""
        import logging
        import traceback
        logger = logging.getLogger(__name__)
        
        # Log incoming request data for debugging
        logger.info(f"Admission creation request from user: {request.user.username}")
        logger.debug(f"Request data: {request.data}")
        
        # Handle profile photo upload
        profile_photo_file = request.FILES.get('profile_photo')
        profile_photo_url = None
        
        if profile_photo_file:
            print(f"File upload detected: {profile_photo_file.name}")
            # Save file and get the URL/path
            from django.core.files.storage import default_storage
            from django.utils import timezone
            import os
            
            # Generate filename with timestamp
            file_ext = os.path.splitext(profile_photo_file.name)[1]
            timestamp = timezone.now().strftime('%Y%m%d_%H%M%S')
            filename = f'profile_photos/{timestamp}_{profile_photo_file.name}'
            
            # Save file using default storage
            saved_path = default_storage.save(filename, profile_photo_file)
            profile_photo_url = default_storage.url(saved_path)
            print(f"File saved to: {profile_photo_url}")

        # Prepare data for serializer
        data = request.data.copy()
        if 'profile_photo' in data:
            if profile_photo_file:
                del data['profile_photo']
            elif isinstance(data['profile_photo'], str):
                profile_photo_url = data['profile_photo']
        
        if profile_photo_url:
            data['profile_photo'] = profile_photo_url

        serializer = self.get_serializer(data=data)
        
        if not serializer.is_valid():
            # Log validation errors
            logger.error(f"Validation failed for admission creation")
            logger.error(f"Validation errors: {serializer.errors}")
            logger.error(f"Request data received: {request.data}")
            
            # Filter out binary files from received_data to avoid serialization errors
            received_data = {}
            for k, v in request.data.items():
                if hasattr(v, 'read'): # Check if it's a file-like object
                    received_data[k] = f"File: {getattr(v, 'name', 'Uploaded File')}"
                else:
                    received_data[k] = v

            return Response(
                {
                    'success': False,
                    'message': 'Validation error',
                    'errors': serializer.errors,
                    'received_data': {k: v for k, v in request.data.items()},  # Include received data for debugging
                },
                status=status.HTTP_400_BAD_REQUEST
            )
        
        try:
            self.perform_create(serializer)
            headers = self.get_success_headers(serializer.data)
            
            # Get generated password from context
            generated_password = serializer.context.get('generated_password', None)
            
            # Prepare response data
            response_data = serializer.data.copy()
            if generated_password:
                response_data['generated_password'] = generated_password
                response_data['login_credentials'] = {
                    'email': serializer.data.get('email'),
                    'password': generated_password,
                    'message': 'Please save these credentials. You can use them to login once admission is approved.'
                }
            
            logger.info(f"Admission created successfully: {serializer.data.get('student_id')}")
            return Response(
                {
                    'success': True,
                    'message': 'Admission created successfully. User account created with generated password.',
                    'data': response_data,
                },
                status=status.HTTP_201_CREATED,
                headers=headers
            )
        except Exception as e:
            # Log exception details
            logger.error(f"Exception during admission creation: {str(e)}")
            logger.error(traceback.format_exc())
            
            return Response(
                {
                    'success': False,
                    'message': str(e),
                    'error': 'Failed to create admission',
                    'error_type': type(e).__name__,
                },
                status=status.HTTP_400_BAD_REQUEST
            )
    
    def perform_create(self, serializer):
        """Override to handle admission creation - user creation is done in serializer"""
        # The serializer's create method already handles user creation
        # Just save the admission (which will call serializer.create())
        admission = serializer.save()
        
        # Get generated password from serializer if set (the serializer's create method sets this)
        generated_password = getattr(serializer, 'generated_password', None)
        if generated_password:
            serializer.context['generated_password'] = generated_password
        
        return admission
    
    def update(self, request, *args, **kwargs):
        """Override update to provide better error messages and handle partial updates"""
        partial = kwargs.pop('partial', False) or request.method == 'PATCH'
        instance = self.get_object()
        old_status = instance.status
        
        # Handle profile photo upload
        profile_photo_file = request.FILES.get('profile_photo')
        profile_photo_url = None
        
        if profile_photo_file:
            from django.core.files.storage import default_storage
            from django.utils import timezone
            import os
            
            file_ext = os.path.splitext(profile_photo_file.name)[1]
            timestamp = timezone.now().strftime('%Y%m%d_%H%M%S')
            filename = f'profile_photos/{timestamp}_{profile_photo_file.name}'
            saved_path = default_storage.save(filename, profile_photo_file)
            profile_photo_url = default_storage.url(saved_path)

        data = request.data.copy()
        if 'profile_photo' in data:
            if profile_photo_file:
                del data['profile_photo'] # Remove file object
        
        if profile_photo_url:
            data['profile_photo'] = profile_photo_url  # Set URL string

        serializer = self.get_serializer(instance, data=data, partial=partial)
        
        if not serializer.is_valid():
            return Response(
                {
                    'success': False,
                    'message': 'Validation error',
                    'errors': serializer.errors,
                },
                status=status.HTTP_400_BAD_REQUEST
            )
        
        new_status = serializer.validated_data.get('status', old_status)
        created_student = None

        try:
            with transaction.atomic():
                # Perform the update (status, etc.)
                self.perform_update(serializer)
                instance.refresh_from_db()

                # If status changed to 'Approved', create Student record in same transaction
                if old_status != 'Approved' and new_status == 'Approved':
                    school_id = get_user_school_id(request.user)
                    if school_id and not instance.school_id:
                        instance.school_id = school_id
                        instance.save(update_fields=['school_id'])
                    created_student = instance.create_student_from_admission()
                else:
                    created_student = None

                # If admission is approved, keep linked Student record in sync with admission data
                if new_status == 'Approved' and created_student is None:
                    synced_student = instance.sync_student_from_admission()
                    if synced_student is not None:
                        created_student = synced_student  # Include in response so UI knows student was updated

        except Exception as e:
            return Response(
                {
                    'success': False,
                    'message': f'Admission approved but failed to create student record: {str(e)}',
                    'error': 'Failed to create student' if (old_status != 'Approved' and new_status == 'Approved') else str(e),
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        if getattr(instance, '_prefetched_objects_cache', None):
            instance._prefetched_objects_cache = {}

        response_data = serializer.data.copy()
        if created_student:
            student_serializer = StudentSerializer(created_student)
            response_data['created_student'] = student_serializer.data
            # Distinguish new approval vs edit of approved admission (sync)
            if old_status != 'Approved' and new_status == 'Approved':
                message = 'Admission approved and student record created successfully'
            else:
                message = 'Admission and student record updated successfully'
        else:
            message = 'Admission updated successfully'

        return Response(
            {
                'success': True,
                'message': message,
                'data': response_data,
            },
            status=status.HTTP_200_OK
        )
    
    @action(detail=True, methods=['post'], url_path='approve')
    def approve(self, request, pk=None):
        """
        Custom action to approve an admission and create Student record.
        POST /api/management-admin/admissions/{id}/approve/
        """
        admission = self.get_object()
        
        if admission.status == 'Approved':
            return Response(
                {
                    'success': False,
                    'message': 'Admission is already approved',
                },
                status=status.HTTP_400_BAD_REQUEST
            )
        
        # Update status to Approved
        old_status = admission.status
        admission.status = 'Approved'
        
        # Generate admission number if not provided
        if not admission.admission_number:
            import datetime
            counter = 0
            max_attempts = 1000  # Prevent infinite loops
            while counter < max_attempts:
                # Use current timestamp with microseconds and add random component for uniqueness
                now = datetime.datetime.now()
                timestamp = now.strftime('%Y%m%d%H%M%S%f')
                random_suffix = ''.join(random.choices(string.digits, k=3))  # Add 3 random digits
                admission_number = f'ADM-{now.year}-{timestamp[-9:]}{random_suffix}'  # Use last 9 chars + 3 random
                
                # Check uniqueness
                if not Student.objects.filter(admission_number=admission_number).exists() and \
                   not NewAdmission.objects.filter(admission_number=admission_number).exists():
                    break
                counter += 1
            
            if counter >= max_attempts:
                # Fallback: use timestamp with milliseconds and random string
                now = datetime.datetime.now()
                random_str = ''.join(random.choices(string.ascii_uppercase + string.digits, k=6))
                admission_number = f'ADM-{now.year}-{now.strftime("%m%d%H%M%S")}{random_str}'
            
            admission.admission_number = admission_number
        
        admission.save()
        
        # Create Student record
        created_student = None
        try:
            created_student = admission.create_student_from_admission()
        except Exception as e:
            # Rollback status if student creation fails
            admission.status = old_status
            admission.save()
            return Response(
                {
                    'success': False,
                    'message': f'Failed to create student record: {str(e)}',
                    'error': 'Student creation failed',
                },
                status=status.HTTP_400_BAD_REQUEST
            )
        
        # Serialize response
        serializer = self.get_serializer(admission)
        response_data = serializer.data.copy()
        
        if created_student:
            student_serializer = StudentSerializer(created_student)
            response_data['created_student'] = student_serializer.data
        
        return Response(
            {
                'success': True,
                'message': 'Admission approved and student record created successfully',
                'data': response_data,
            },
            status=status.HTTP_200_OK
        )
    


class DashboardViewSet(viewsets.ViewSet):
    """ViewSet for Dashboard data"""
    permission_classes = [IsAuthenticated, IsManagementAdmin | IsFinancial]
    
    @action(detail=False, methods=['get'])
    def stats(self, request):
        """Get dashboard statistics"""
        school_id = get_user_school_id(request.user)
        if school_id:
            stats = DashboardStats.objects.filter(school__school_id=school_id).first()
            if stats:
                serializer = DashboardStatsSerializer(stats)
                return Response(serializer.data)
        return Response({
            'total_teachers': 0,
            'total_students': 0,
            'total_departments': 0,
        })

    @action(detail=False, methods=['get'])
    def analytics(self, request):
        """Get analytics for dashboard: attendance overview (last 7 days) and academic performance (subject-wise avg)."""
        school_id = get_user_school_id(request.user)
        if not school_id:
            return Response({
                'attendance_overview': [],
                'academic_performance': [],
            })
        # Attendance: last 7 days, by day
        today = timezone.localdate()
        days_order = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
        attendance_overview = []
        for i in range(6, -1, -1):
            d = today - timedelta(days=i)
            qs = Attendance.objects.filter(school_id=school_id, date=d)
            total = qs.count()
            present = qs.filter(Q(status='present') | Q(status='late')).count()
            pct = round((present / total * 100.0) if total else 0.0, 1)
            day_label = days_order[d.weekday()]
            attendance_overview.append({'day': day_label, 'date': d.isoformat(), 'percentage': pct})
        # Academic performance: subject-wise average from Grade + Exam
        perf_qs = (
            Grade.objects.filter(school_id=school_id, exam__total_marks__gt=0)
            .annotate(pct=ExpressionWrapper(100.0 * F('marks_obtained') / F('exam__total_marks'), output_field=FloatField()))
            .values('exam__subject')
            .annotate(score=Avg('pct'))
            .order_by('-score')
        )
        academic_performance = [
            {'subject': (item['exam__subject'] or 'General'), 'score': round(float(item['score']), 1)}
            for item in perf_qs
        ]
        return Response({
            'attendance_overview': attendance_overview,
            'academic_performance': academic_performance,
        })


from main_login.models import User
from main_login.serializers import UserSerializer

class FinancialUserViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet to list financial users from financial_details table"""
    queryset = FinancialDetails.objects.filter(is_active=True)
    permission_classes = [IsAuthenticated]
    pagination_class = None
    
    def get_serializer_class(self):
        """Use FinancialDetailsSerializer for all actions"""
        from main_login.serializers import FinancialDetailsSerializer
        return FinancialDetailsSerializer

    def create(self, request, *args, **kwargs):
        """Override to log validation errors when create returns 400 and enforce school_id check."""
        # Same school_id check as SchoolFilterMixin.create()
        school_id = self.get_school_id()
        if hasattr(request.user, 'role') and request.user.role and request.user.role.name == 'super_admin':
            pass  # super admin can create
        elif not school_id:
            return Response(
                {
                    'success': False,
                    'message': 'No school associated with your account. Please contact administrator.',
                    'error': 'School not found'
                },
                status=status.HTTP_403_FORBIDDEN
            )
        # Normalize request data to dict (JSON body is already dict; form is QueryDict)
        try:
            raw = request.data.dict() if hasattr(request.data, 'dict') else dict(request.data)
        except Exception:
            raw = request.data if isinstance(request.data, dict) else {}
        if not isinstance(raw, dict):
            raw = {}
        # Flatten single-element lists (e.g. from form data)
        for k in list(raw.keys()):
            v = raw[k]
            if isinstance(v, list) and len(v) == 1:
                raw[k] = v[0]
        # Build payload with case-insensitive key lookup so we don't drop fields
        def get_val(aliases, default=None):
            for rk, rv in raw.items():
                rk_n = (rk or '').lower().replace('-', '_')
                for a in aliases:
                    if rk_n == (a or '').lower().replace('-', '_'):
                        return rv
            return default
        allowed = [
            ('email', ['email']),
            ('password', ['password']),
            ('password2', ['password2']),
            ('full_name', ['full_name', 'fullname']),
            ('phone', ['phone', 'mobile']),
            ('address', ['address']),
            ('date_of_birth', ['date_of_birth', 'dateofbirth']),
            ('gender', ['gender']),
        ]
        data = {}
        for field_name, aliases in allowed:
            val = get_val(aliases)
            if field_name in ('date_of_birth', 'gender'):
                data[field_name] = None if (val is None or val == '') else val
            else:
                data[field_name] = val if val is not None else ''
        # Normalize optional empty strings
        if data.get('date_of_birth') == '':
            data['date_of_birth'] = None
        if data.get('gender') == '':
            data['gender'] = None
        serializer = self.get_serializer(data=data)
        if not serializer.is_valid():
            import logging
            logging.getLogger(__name__).warning(
                "FinancialUserViewSet CREATE validation failed: %s", serializer.errors
            )
            from rest_framework.exceptions import ValidationError
            raise ValidationError(serializer.errors)
        self.perform_create(serializer)
        headers = self.get_success_headers(serializer.data)
        return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)

    def perform_create(self, serializer):
        """Set school_id when creating financial user (passed to serializer.save so both User and FinancialDetails get it)."""
        school_id = self.get_school_id()
        serializer.save(school_id=school_id)

    def perform_destroy(self, instance):
        """When deleting a financial staff record, also delete the corresponding User."""
        email = getattr(instance, 'email', None)
        if email:
            user = User.objects.filter(email=email, role__name='financial').first()
            if user:
                user.delete()
        instance.delete()

    def get_queryset(self):
        """Return FinancialDetails so list/retrieve use FinancialDetailsSerializer; filter by school."""
        queryset = FinancialDetails.objects.filter(is_active=True)
        
        if not self.request.user.is_authenticated:
            return queryset.none()
            
        if hasattr(self.request.user, 'role') and self.request.user.role and self.request.user.role.name == 'super_admin':
            return queryset
        
        school_id = self.get_school_id()
        if school_id:
            return queryset.filter(school_id=school_id)
            
        return queryset.none()



class ExaminationManagementViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Examination Management"""
    queryset = Examination_management.objects.all()
    serializer_class = ExaminationManagementSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['Exam_Type', 'Exam_Status']
    search_fields = ['Exam_Title', 'Exam_Description', 'Exam_Location']
    ordering_fields = ['Exam_Date', 'Exam_Created_At', 'Exam_Title']
    ordering = ['-Exam_Created_At']

    def _is_slot_filled(self, school_id, exam_class, exam_section, exam_date_dt, exclude_id=None):
        """Check if the same class/section/date-time slot is already used (management or teacher exam)."""
        if not exam_date_dt:
            return False
        dt = exam_date_dt.replace(second=0, microsecond=0) if hasattr(exam_date_dt, 'replace') else exam_date_dt
        dt_end = dt + timedelta(minutes=1)
        section_val = (exam_section or '').strip() or 'ALL'
        # Management exams: same school, class, section, datetime
        qs = Examination_management.objects.filter(
            Exam_Class__iexact=exam_class or '',
            Exam_Section__iexact=section_val,
            Exam_Date__gte=dt,
            Exam_Date__lt=dt_end,
        )
        if school_id:
            qs = qs.filter(school_id=school_id)
        if exclude_id is not None:
            qs = qs.exclude(pk=exclude_id)
        if qs.exists():
            return True
        # Teacher exams: same school, class name, same datetime; section matches or management uses "ALL"
        teacher_qs = Exam.objects.filter(
            class_obj__name__iexact=exam_class or '',
            exam_date__gte=dt,
            exam_date__lt=dt_end,
        )
        if section_val != 'ALL':
            teacher_qs = teacher_qs.filter(class_obj__section__iexact=section_val)
        if school_id:
            teacher_qs = teacher_qs.filter(class_obj__school_id=school_id)
        if teacher_qs.exists():
            return True
        return False

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        valid = serializer.validated_data
        exam_class = valid.get('Exam_Class') or (request.data.get('Exam_Class') or '')
        exam_section = valid.get('Exam_Section') or (request.data.get('Exam_Section') or '')
        exam_date_raw = valid.get('Exam_Date') or request.data.get('Exam_Date')
        school_id = self.get_school_id()
        if hasattr(request.user, 'role') and request.user.role and request.user.role.name == 'super_admin':
            school_id = school_id or (valid.get('school_id') or request.data.get('school_id'))
        if exam_date_raw:
            try:
                exam_date_dt = exam_date_raw if hasattr(exam_date_raw, 'replace') else parse_datetime(str(exam_date_raw))
                if exam_date_dt and self._is_slot_filled(school_id, exam_class, exam_section, exam_date_dt, exclude_id=None):
                    return Response(
                        {"detail": "The slot is filled.", "code": "slot_filled"},
                        status=status.HTTP_400_BAD_REQUEST,
                    )
            except (ValueError, TypeError):
                pass
        self.perform_create(serializer)
        headers = self.get_success_headers(serializer.data)
        return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)

    def update(self, request, *args, **kwargs):
        partial = kwargs.get('partial', False)
        instance = self.get_object()
        serializer = self.get_serializer(instance, data=request.data, partial=partial)
        serializer.is_valid(raise_exception=True)
        valid = serializer.validated_data
        exam_class = valid.get('Exam_Class', instance.Exam_Class) or ''
        exam_section = valid.get('Exam_Section', instance.Exam_Section) or ''
        exam_date_raw = valid.get('Exam_Date', instance.Exam_Date)
        school_id = self.get_school_id() or instance.school_id
        if exam_date_raw:
            try:
                exam_date_dt = exam_date_raw if hasattr(exam_date_raw, 'replace') else parse_datetime(str(exam_date_raw))
                if exam_date_dt and self._is_slot_filled(school_id, exam_class, exam_section, exam_date_dt, exclude_id=instance.pk):
                    return Response(
                        {"detail": "The slot is filled.", "code": "slot_filled"},
                        status=status.HTTP_400_BAD_REQUEST,
                    )
            except (ValueError, TypeError):
                pass
        self.perform_update(serializer)
        return Response(serializer.data)
    
    def get_permissions(self):
        # Development Mode: Uncomment the lines below to bypass auth for testing
        # if self.action in ['list', 'retrieve', 'create', 'update', 'partial_update', 'destroy']:
        #     return [AllowAny()]

        # Production Mode: IsAuthenticated + (ManagementAdmin OR Financial+ReadOnly)
        # This ensures Financial users cannot modify data (Create/Update/Delete).
        return [IsAuthenticated(), (IsManagementAdmin | (IsFinancial & IsReadOnly))()]


class FeeViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Fee Management"""
    queryset = Fee.objects.select_related('student').prefetch_related('payment_history').all()
    serializer_class = FeeSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | IsFinancial]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['fee_type', 'status', 'frequency', 'section', 'student']
    search_fields = ['student__student_name', 'description', 'fee_type']
    ordering_fields = ['due_date', 'created_at', 'total_amount']
    ordering = ['-due_date']
    
    # permission_classes defined above is sufficient: [IsAuthenticated, IsManagementAdmin | IsFinancial]

    def get_permissions(self):
        # Development Mode: Uncomment below to bypass auth for testing
        # if self.action in ['list', 'retrieve', 'create', 'update', 'partial_update', 'destroy']:
        #     return [AllowAny()]

        return [IsAuthenticated(), (IsManagementAdmin | IsFinancial)()]
    
    def get_queryset(self):
        """Override to ensure school_id filtering is applied"""
        queryset = super().get_queryset()
        
        # Check if user is super admin
        if hasattr(self.request.user, 'role') and self.request.user.role:
            if self.request.user.role.name == 'super_admin':
                return queryset
        
        # Get school_id for filtering
        school_id = self.get_school_id()
        if school_id:
            # Filter by school_id
            queryset = queryset.filter(school_id=school_id)
        else:
            # If no school_id and user is authenticated (not super admin), return empty
            if self.request.user.is_authenticated:
                return queryset.none()
        
        return queryset
    
    def filter_queryset(self, queryset):
        """Override filter_queryset to handle student filter by student_id_string"""
        # Handle student filter by student_id_string if provided
        student_param = self.request.query_params.get('student')
        if student_param:
            # Try to filter by student_id_string first (e.g., STUD-003)
            queryset = queryset.filter(student_id_string=student_param)
            # If no results, try filtering by student__student_id
            if not queryset.exists():
                queryset = self.get_queryset().filter(student__student_id=student_param)
            # Remove 'student' from query params to prevent ForeignKey filter error
            # Create a mutable copy of query params
            from django.http import QueryDict
            mutable_params = self.request.query_params.copy()
            mutable_params._mutable = True
            mutable_params.pop('student', None)
            mutable_params._mutable = False
            # Temporarily replace query_params
            original_get = self.request._request.GET
            self.request._request.GET = mutable_params
            try:
                # Call parent filter_queryset without student param
                queryset = super().filter_queryset(queryset)
            finally:
                self.request._request.GET = original_get
        else:
            queryset = super().filter_queryset(queryset)
        
        return queryset
    
    def list(self, request, *args, **kwargs):
        """Override list to ensure proper response format and handle errors gracefully"""
        try:
            # Get queryset (already filtered by school_id via get_queryset)
            queryset = self.get_queryset()
            
            # Apply filters (student filter is handled in filter_queryset override)
            queryset = self.filter_queryset(queryset)
            
            # Serialize the data
            serializer = self.get_serializer(queryset, many=True)
            data = serializer.data
            
            return Response(data)
        except Exception as e:
            import traceback
            import logging
            logger = logging.getLogger(__name__)
            logger.error(f"Error in FeeViewSet.list: {e}")
            logger.error(traceback.format_exc())
            
            return Response(
                {'error': str(e), 'detail': 'An error occurred while fetching fees'},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR
            )
    
    @action(detail=True, methods=['post'], url_path='record-payment')
    def record_payment(self, request, pk=None):
        """Record a payment for a fee and create payment history"""
        try:
            fee = self.get_object()
            payment_amount = request.data.get('payment_amount')
            payment_date = request.data.get('payment_date')
            receipt_number = request.data.get('receipt_number', '')
            notes = request.data.get('notes', '')
            
            if not payment_amount:
                return Response(
                    {'error': 'payment_amount is required'},
                    status=status.HTTP_400_BAD_REQUEST
                )
            
            try:
                payment_amount = float(payment_amount)
            except (ValueError, TypeError):
                return Response(
                    {'error': 'payment_amount must be a valid number'},
                    status=status.HTTP_400_BAD_REQUEST
                )
            
            # Parse payment date or use today
            from datetime import date
            if payment_date:
                try:
                    from datetime import datetime
                    payment_date_obj = datetime.strptime(payment_date, '%Y-%m-%d').date()
                except ValueError:
                    payment_date_obj = date.today()
            else:
                payment_date_obj = date.today()
            
            # Create payment history record
            from django.utils import timezone
            payment_history = PaymentHistory.objects.create(
                fee=fee,
                payment_amount=payment_amount,
                payment_date=payment_date_obj,
                receipt_number=receipt_number,
                notes=notes
            )
            print(f"Created payment history: ID={payment_history.id}, Amount={payment_history.payment_amount}, Date={payment_history.payment_date}, Created={payment_history.created_at}")
            
            # Handle receipt file upload directly in this request
            receipt_file = request.FILES.get('receipt_file')
            if receipt_file:
                payment_history.upload_receipt = receipt_file
                payment_history.save()
                
                # Also update the main Fee record with this receipt so it shows in the parent portal list
                # (Parent portal shows the latest receipt on the main card)
                fee.upload_receipt = receipt_file
                fee.save()
            
            # If receipt was uploaded first (before payment) via upload-receipt endpoint
            # Check if fee has an uploaded receipt with matching receipt number
            elif receipt_number and fee.upload_receipt:
                # Link the existing receipt to this payment history entry
                # We copy the file/url from fee to payment_history
                payment_history.upload_receipt = fee.upload_receipt
                payment_history.save()
                # We DO NOT clear fee.upload_receipt anymore, as the Parent Portal needs it
                # fee.upload_receipt = '' 
                # fee.save()
            
            # Update fee with new payment (cumulative)
            # Set last_paid_date (will be set even for first payment)
            fee.last_paid_date = payment_date_obj
            
            # Update paid_amount cumulatively
            from decimal import Decimal
            fee.paid_amount = Decimal(str(fee.paid_amount)) + Decimal(str(payment_amount))
            
            # Recalculate due amount (will be recalculated in save() method too)
            fee.due_amount = Decimal(str(fee.total_amount)) - Decimal(str(fee.paid_amount))
            
            # Update status (using Decimal comparison)
            if fee.paid_amount >= fee.total_amount:
                fee.status = 'paid'
            elif fee.paid_amount > Decimal('0'):
                fee.status = 'pending'
            
            # Save the fee (this will trigger the save() method which recalculates due_amount)
            fee.save()
            print(f"Fee saved: ID={fee.id}, paid_amount={fee.paid_amount}, due_amount={fee.due_amount}, last_paid_date={fee.last_paid_date}, status={fee.status}")
            
            # Reload from database to ensure we have the latest data including payment history
            fee = Fee.objects.prefetch_related('payment_history').select_related('student').get(pk=fee.pk)
            
            # Verify the calculations
            print(f"Fee after refresh from database:")
            print(f"  - total_amount: {fee.total_amount}")
            print(f"  - paid_amount: {fee.paid_amount}")
            print(f"  - due_amount: {fee.due_amount}")
            print(f"  - last_paid_date: {fee.last_paid_date}")
            print(f"  - calculated due: {float(fee.total_amount) - float(fee.paid_amount)}")
            print(f"  - payment_history count: {fee.payment_history.count()}")
            
            # Return updated fee with payment history
            serializer = self.get_serializer(fee)
            serialized_data = serializer.data
            print(f"Serialized data:")
            print(f"  - paid_amount: {serialized_data.get('paid_amount')}")
            print(f"  - due_amount: {serialized_data.get('due_amount')}")
            print(f"  - last_paid_date: {serialized_data.get('last_paid_date')}")
            print(f"  - payment_history items: {len(serialized_data.get('payment_history', []))}")
            return Response(serialized_data, status=status.HTTP_200_OK)
            
        except Fee.DoesNotExist:
            return Response(
                {'error': 'Fee not found'},
                status=status.HTTP_404_NOT_FOUND
            )
        except Exception as e:
            import traceback
            print(f"Error recording payment: {e}")
            print(traceback.format_exc())
            return Response(
                {'error': str(e), 'detail': 'An error occurred while recording payment'},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR
            )
    
    @action(detail=True, methods=['post'], url_path='upload-receipt')
    def upload_receipt(self, request, pk=None):
        """Upload receipt for a fee with receipt number (same as teacher profile photo)"""
        try:
            fee = self.get_object()
            receipt_number = request.data.get('receipt_number', '')
            
            if not receipt_number:
                return Response(
                    {'error': 'receipt_number is required'},
                    status=status.HTTP_400_BAD_REQUEST
                )
            
            # Handle receipt file upload (same as teacher profile photo)
            receipt_file = request.FILES.get('receipt_file')
            receipt_url = None
            
            if receipt_file:
                # Save file and get the URL/path (same as teacher profile photo)
                from django.core.files.storage import default_storage
                from django.utils import timezone
                import os
                
                # Generate filename with timestamp to avoid conflicts
                file_ext = os.path.splitext(receipt_file.name)[1]
                timestamp = timezone.now().strftime('%Y%m%d_%H%M%S')
                filename = f'receipts/{timestamp}_{receipt_number}_{receipt_file.name}'
                
                # Save file using default storage
                saved_path = default_storage.save(filename, receipt_file)
                # Get the URL for the saved file
                receipt_url = default_storage.url(saved_path)
            
            if not receipt_url:
                return Response(
                    {'error': 'receipt_file is required'},
                    status=status.HTTP_400_BAD_REQUEST
                )
            
            # Check if payment history with this receipt number already exists
            # (user marked as paid first, then uploading receipt)
            if receipt_number:
                payment_history = PaymentHistory.objects.filter(
                    fee=fee,
                    receipt_number=receipt_number
                ).first()
                
                if payment_history:
                    # Payment history exists - link receipt directly
                    # PaymentHistory.upload_receipt is a CharField, so full URL is fine/expected there
                    payment_history.upload_receipt = receipt_url
                    payment_history.save()
                else:
                    # Payment history doesn't exist yet - store in fee temporarily
                    # It will be linked when payment is recorded with matching receipt_number
                    # Fee.upload_receipt is a FileField, it expects RELATIVE path (saved_path)
                    fee.upload_receipt = saved_path
                    fee.save()
            
            
            if not fee.upload_receipt or fee.upload_receipt.name != saved_path:
                fee.upload_receipt = saved_path
                fee.save()
            
            # Return updated fee
            serializer = self.get_serializer(fee)
            return Response(serializer.data, status=status.HTTP_200_OK)
            
        except Fee.DoesNotExist:
            return Response(
                {'error': 'Fee not found'},
                status=status.HTTP_404_NOT_FOUND
            )
        except Exception as e:
            import traceback
            print(f"Error uploading receipt: {e}")
            print(traceback.format_exc())
            return Response(
                {'error': str(e), 'detail': 'An error occurred while uploading receipt'},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR
            )
    
    @action(detail=True, methods=['put', 'patch'], url_path='payment-history/(?P<payment_id>[^/.]+)')
    def update_payment_history(self, request, pk=None, payment_id=None):
        """Update a payment history record and recalculate fee totals"""
        try:
            fee = self.get_object()
            
            # Get the payment history record
            try:
                payment_history = PaymentHistory.objects.get(id=payment_id, fee=fee)
            except PaymentHistory.DoesNotExist:
                return Response(
                    {'error': 'Payment history record not found'},
                    status=status.HTTP_404_NOT_FOUND
                )
            
            # Get old payment amount before update
            old_amount = float(payment_history.payment_amount)
            
            # Update payment history fields
            if 'payment_amount' in request.data:
                try:
                    new_amount = float(request.data.get('payment_amount'))
                    payment_history.payment_amount = new_amount
                except (ValueError, TypeError):
                    return Response(
                        {'error': 'payment_amount must be a valid number'},
                        status=status.HTTP_400_BAD_REQUEST
                    )
            
            if 'payment_date' in request.data:
                from datetime import date, datetime
                payment_date = request.data.get('payment_date')
                if payment_date:
                    try:
                        payment_date_obj = datetime.strptime(payment_date, '%Y-%m-%d').date()
                        payment_history.payment_date = payment_date_obj
                    except ValueError:
                        pass  # Keep existing date if invalid
            
            if 'receipt_number' in request.data:
                payment_history.receipt_number = request.data.get('receipt_number', '')
            
            if 'notes' in request.data:
                payment_history.notes = request.data.get('notes', '')
            
            payment_history.save()
            print(f"Updated payment history: ID={payment_history.id}, Amount={payment_history.payment_amount}, Date={payment_history.payment_date}")
            
            # Refresh fee from database to get updated payment_history
            fee.refresh_from_db()
            fee = Fee.objects.prefetch_related('payment_history').select_related('student').get(pk=fee.pk)
            
            # Recalculate fee's paid_amount by summing all payment history
            from decimal import Decimal
            total_paid = Decimal('0')
            payment_count = 0
            for payment in fee.payment_history.all():
                total_paid += Decimal(str(payment.payment_amount))
                payment_count += 1
                print(f"Payment {payment_count}: ID={payment.id}, Amount={payment.payment_amount}")
            
            print(f"Total paid calculated: {total_paid}, from {payment_count} payments")
            fee.paid_amount = total_paid
            
            # Recalculate due amount
            fee.due_amount = Decimal(str(fee.total_amount)) - fee.paid_amount
            print(f"Fee amounts - Total: {fee.total_amount}, Paid: {fee.paid_amount}, Due: {fee.due_amount}")
            
            # Update last_paid_date to the most recent payment date
            latest_payment = fee.payment_history.order_by('-payment_date').first()
            if latest_payment:
                fee.last_paid_date = latest_payment.payment_date
                print(f"Last paid date updated to: {fee.last_paid_date}")
            
            # Update status
            if fee.paid_amount >= fee.total_amount:
                fee.status = 'paid'
            elif fee.paid_amount > Decimal('0'):
                fee.status = 'pending'
            else:
                fee.status = 'pending'
            
            fee.save()
            print(f"Fee saved: ID={fee.id}, paid_amount={fee.paid_amount}, due_amount={fee.due_amount}, status={fee.status}")
            
            # Reload from database one more time to ensure we have the latest data
            fee = Fee.objects.prefetch_related('payment_history').select_related('student').get(pk=fee.pk)
            
            # Return updated fee with payment history
            serializer = self.get_serializer(fee)
            return Response(serializer.data, status=status.HTTP_200_OK)
            
        except Fee.DoesNotExist:
            return Response(
                {'error': 'Fee not found'},
                status=status.HTTP_404_NOT_FOUND
            )
        except Exception as e:
            import traceback
            print(f"Error updating payment history: {e}")
            print(traceback.format_exc())
            return Response(
                {'error': str(e), 'detail': 'An error occurred while updating payment history'},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR
            )
    
    @action(detail=False, methods=['get'], url_path='student-summary')
    def student_summary(self, request):
        """Get fee summary grouped by student (aggregating from both models)"""
        try:
            student_id = request.query_params.get('student_id')
            if not student_id:
                return Response(
                    {'error': 'student_id parameter is required'},
                    status=status.HTTP_400_BAD_REQUEST
                )
            
            # Get managed fees for this student
            queryset = self.get_queryset()
            managed_fees = queryset.filter(
                student_id_string=student_id
            ) | queryset.filter(
                student__student_id=student_id
            )
            
            # Get student portal fees (from student_parent app)
            portal_fees = []
            try:
                from student_parent.models import Fee as StudentPortalFee
                portal_fees = StudentPortalFee.objects.filter(student__student_id=student_id)
            except Exception as e:
                print(f"Error fetching student portal fees: {e}")
            
            if not managed_fees.exists() and not (hasattr(portal_fees, 'exists') and portal_fees.exists()):
                return Response(
                    {'error': 'No fees found for this student'},
                    status=status.HTTP_404_NOT_FOUND
                )
            
            # Get student info from first available fee or from Student model
            student = None
            if managed_fees.exists():
                student = managed_fees.first().student
            elif hasattr(portal_fees, 'exists') and portal_fees.exists():
                student = portal_fees.first().student
            else:
                student = Student.objects.filter(student_id=student_id).first()
            
            if not student:
                return Response(
                    {'error': 'Student not found'},
                    status=status.HTTP_404_NOT_FOUND
                )
            
            # Calculate totals across both
            managed_total_payable = sum(float(fee.total_amount) for fee in managed_fees)
            managed_total_paid = sum(float(fee.paid_amount) for fee in managed_fees)
            managed_total_due = sum(float(fee.due_amount) for fee in managed_fees)
            
            portal_total_payable = sum(float(fee.amount) for fee in portal_fees) if portal_fees else 0.0
            portal_fees_paid = [f for f in portal_fees if f.status == 'paid'] if portal_fees else []
            portal_total_paid = sum(float(f.amount) for f in portal_fees_paid)
            portal_total_due = portal_total_payable - portal_total_paid
            
            total_payable = managed_total_payable + portal_total_payable
            total_paid = managed_total_paid + portal_total_paid
            total_due = managed_total_due + portal_total_due
            
            # Get next due date (earliest unpaid fee)
            unpaid_managed = managed_fees.filter(status__in=['pending', 'overdue']).order_by('due_date')
            unpaid_portal = [f for f in portal_fees if f.status in ['pending', 'overdue']] if portal_fees else []
            if unpaid_portal:
                unpaid_portal.sort(key=lambda x: x.due_date if x.due_date else date.today().replace(year=2099))
            
            due_dates = []
            if unpaid_managed.exists():
                due_dates.append(unpaid_managed.first().due_date)
            if unpaid_portal:
                due_dates.append(unpaid_portal[0].due_date)
            
            next_due_date = min(due_dates) if due_dates else None
            
            # Determine overall payment status
            if total_due == 0:
                payment_status = 'FULLY PAID'
            elif total_paid > 0:
                payment_status = 'PARTIALLY PAID'
            else:
                payment_status = 'NOT PAID'
            
            # Group fees by fee_type
            fees_by_type = {}
            
            # Managed fees
            for fee in managed_fees:
                fee_type = fee.fee_type
                if fee_type not in fees_by_type:
                    fees_by_type[fee_type] = []
                fee_data = self.get_serializer(fee).data
                fee_data['source'] = 'management'
                fees_by_type[fee_type].append(fee_data)
            
            # Portal fees
            for fee in portal_fees:
                portal_type = 'student-portal'
                if portal_type not in fees_by_type:
                    fees_by_type[portal_type] = []
                
                # Map StudentPortalFee to management Fee structure
                fee_data = {
                    'id': fee.id,
                    'fee_type': 'Student Portal Fee',
                    'total_amount': float(fee.amount),
                    'paid_amount': float(fee.amount) if fee.status == 'paid' else 0.0,
                    'due_amount': 0.0 if fee.status == 'paid' else float(fee.amount),
                    'due_date': fee.due_date.isoformat() if fee.due_date else None,
                    'status': fee.status,
                    'description': fee.description,
                    'source': 'portal'
                }
                fees_by_type[portal_type].append(fee_data)
            
            # Payment History
            all_payment_history = []
            
            # From managed payments
            for fee in managed_fees:
                for payment in fee.payment_history.all():
                    all_payment_history.append({
                        'id': payment.id,
                        'fee_type': fee.get_fee_type_display(),
                        'payment_amount': float(payment.payment_amount),
                        'payment_date': payment.payment_date.isoformat() if payment.payment_date else None,
                        'receipt_number': payment.receipt_number,
                        'upload_receipt': payment.upload_receipt if payment.upload_receipt else None,
                        'notes': payment.notes,
                        'created_at': payment.created_at.isoformat() if payment.created_at else None,
                        'source': 'management'
                    })
            
            # From portal payments
            for fee in portal_fees:
                if fee.status == 'paid' and fee.payment_date:
                    all_payment_history.append({
                        'id': f"portal_{fee.id}",
                        'fee_type': 'Student Portal Fee',
                        'payment_amount': float(fee.amount),
                        'payment_date': fee.payment_date.isoformat(),
                        'receipt_number': 'N/A',
                        'source': 'portal',
                        'created_at': fee.created_at.isoformat() if fee.created_at else None,
                    })
            
            all_payment_history.sort(key=lambda x: x['payment_date'] or '', reverse=True)
            
            student_section = ''
            if hasattr(student, 'section'):
                student_section = student.section
            elif hasattr(student, 'student_section'):
                student_section = student.student_section
            
            return Response({
                'student': {
                    'student_id': str(student.student_id) if hasattr(student, 'student_id') else student_id,
                    'student_name': student.student_name,
                    'applying_class': student.applying_class,
                    'section': student_section,
                    'email': student.email,
                },
                'summary': {
                    'total_payable': total_payable,
                    'total_paid': total_paid,
                    'total_due': total_due,
                    'next_due_date': next_due_date.isoformat() if next_due_date else None,
                    'payment_status': payment_status,
                },
                'fees_by_type': fees_by_type,
                'payment_history': all_payment_history,
            })
        except Exception as e:
            import traceback
            import logging
            logger = logging.getLogger(__name__)
            logger.error(f"Error in student_summary: {e}")
            logger.error(traceback.format_exc())
            return Response(
                {'error': str(e), 'detail': 'An error occurred while fetching student fee summary'},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR
            )


def sync_driver_credentials_for_bus(bus):
    """
    When a bus has driver_email set: create or get User with driver role (role_id 6) and a temporary
    6-digit PIN (password_hash). Driver logs in with email + PIN, then can create a new password via
    create-password endpoint. When driver_email is blank: unlink any driver assigned to this bus.

    Returns the generated temporary password (6-digit PIN) when a new driver user was created,
    else None. Caller can include it in the API response so management can share it with the driver.
    """
    try:
        # Driver must be role_id 6 (6th role). Only use the role with pk=6; never use 7 or other ids.
        driver_role = Role.objects.filter(pk=6).first()
        if not driver_role:
            # Fallback: get by name but only use if it is actually id 6 (avoid saving role_id 7)
            by_name = Role.objects.filter(name='driver').first()
            if by_name and by_name.pk == 6:
                driver_role = by_name
        if not driver_role:
            return None
    except Exception:
        return None

    if bus.driver_email:
        email = bus.driver_email.strip().lower()
        if not email:
            return None
        # Get school_id from bus so driver user is scoped to this school (each school has its own buses)
        school_id = getattr(bus, 'school_id', None) or (bus.school.school_id if getattr(bus, 'school', None) else None)
        user = User.objects.filter(email=email).first()
        initial_password = None
        if user is None:
            # New driver: create user in users table with role_id 6, school_id from bus, and temporary 6-digit PIN
            pin = str(random.randint(100000, 999999))
            user = User.objects.create_user(
                email=email,
                username=email,
                password=pin,
                first_name=bus.driver_name or 'Driver',
                last_name='',
                role=driver_role,
                is_active=True,
                school_id=school_id,
            )
            # create_user sets password_hash and set_password(pin); has_custom_password=False so
            # driver can create new password after first login via create-password endpoint
            initial_password = pin
        else:
            user.role = driver_role
            if school_id is not None:
                user.school_id = school_id
            update_fields = ['role', 'updated_at']
            if school_id is not None:
                update_fields.append('school_id')
            user.save(update_fields=update_fields)
        driver_profile, _ = Driver.objects.get_or_create(
            user=user,
            defaults={'bus': bus}
        )
        driver_profile.bus = bus
        driver_profile.save(update_fields=['bus', 'updated_at'])
        return initial_password
    else:
        Driver.objects.filter(bus=bus).update(bus=None)
        return None


class BusViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Bus management"""
    queryset = Bus.objects.all()
    serializer_class = BusSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    lookup_field = 'bus_number'  # Use bus_number as primary key for lookups
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['school', 'bus_type', 'is_active']
    search_fields = ['bus_number', 'driver_name', 'driver_email', 'route_name', 'registration_number']
    ordering_fields = ['bus_number', 'created_at']
    ordering = ['-created_at']
    
    def get_queryset(self):
        """Optimize queryset with prefetch_related for stops and students"""
        queryset = super().get_queryset()
        # Prefetch stops and their students to avoid N+1 queries
        queryset = queryset.prefetch_related(
            'stops__stop_students__student',
            'stops__bus'
        ).select_related('school')
        return queryset
    
    def create(self, request, *args, **kwargs):
        """Override create to automatically get school from logged-in user if not provided"""
        # Get school from request data if provided
        school_id = request.data.get('school')
        
        # If school_id not provided, try to get it from the logged-in user
        if not school_id:
            try:
                # Use helper function from remote for consistency
                from main_login.utils import get_user_school_id
                
                school_id = get_user_school_id(request.user)
                
                if not school_id:
                    return Response(
                        {
                            'success': False,
                            'message': 'No school found for your account. Please contact administrator.',
                            'error': 'School not found'
                        },
                        status=status.HTTP_404_NOT_FOUND
                    )
                
                # Use robust dict conversion from local (HEAD) to avoid issues with file streams
                mutable_data = request.data.dict() if hasattr(request.data, 'dict') else dict(request.data)
                mutable_data['school'] = school_id
                
                # Update request data
                request._full_data = mutable_data
                
            except Exception as e:
                return Response(
                    {
                        'success': False,
                        'message': f'Error getting school: {str(e)}',
                        'error': 'Failed to get school'
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )
        
        # Call parent create method
        response = super().create(request, *args, **kwargs)
        # Include temporary driver password when a new driver user was created (share with driver to login)
        if getattr(self, '_driver_initial_password', None) is not None:
            response.data['driver_initial_password'] = self._driver_initial_password
            self._driver_initial_password = None
        return response

    def perform_create(self, serializer):
        super().perform_create(serializer)
        self._driver_initial_password = sync_driver_credentials_for_bus(serializer.instance)

    def perform_update(self, serializer):
        super().perform_update(serializer)
        self._driver_initial_password = sync_driver_credentials_for_bus(serializer.instance)

    def update(self, request, *args, **kwargs):
        response = super().update(request, *args, **kwargs)
        if getattr(self, '_driver_initial_password', None) is not None:
            response.data['driver_initial_password'] = self._driver_initial_password
            self._driver_initial_password = None
        return response


class BusStopViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for BusStop management"""
    queryset = BusStop.objects.all()
    serializer_class = BusStopSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    lookup_field = 'stop_id'  # Explicitly set lookup field to stop_id (CharField: busnumber_stopnumber)
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['route_type']  # Removed 'bus' from here, will handle manually
    search_fields = ['stop_name']
    ordering_fields = ['stop_order', 'stop_time']
    ordering = ['bus', 'route_type', 'stop_order']
    
    def get_queryset(self):
        """Override to handle bus filter by bus_number instead of bus_id"""
        queryset = super().get_queryset()
        
        # Handle bus filter - if bus parameter is provided, filter by bus__bus_number
        bus_param = self.request.query_params.get('bus')
        if bus_param:
            queryset = queryset.filter(bus__bus_number=bus_param)
        
        return queryset
    
    @action(detail=True, methods=['get'])
    def students(self, request, *args, **kwargs):
        """Get all students for a specific stop.
        For afternoon stops, returns students from the corresponding morning stop (matched by stop_name).
        """
        # get_object() automatically uses the lookup_field (stop_id) to find the object
        # Using *args, **kwargs to avoid parameter name conflicts with custom lookup_field
        stop = self.get_object()
        
        # If this is an afternoon stop, get students from corresponding morning stop
        if stop.route_type == 'afternoon':
            # Find corresponding morning stop with same stop_name
            try:
                corresponding_morning_stop = BusStop.objects.filter(
                    bus=stop.bus,
                    route_type='morning',
                    stop_name=stop.stop_name
                ).first()
                
                if corresponding_morning_stop:
                    # Return students from corresponding morning stop
                    students = corresponding_morning_stop.stop_students.all()
                else:
                    # Fallback to afternoon stop's own students if no corresponding morning stop
                    students = stop.stop_students.all()
            except Exception:
                # Fallback to afternoon stop's own students on error
                students = stop.stop_students.all()
        else:
            # For morning stops, return students directly assigned to this stop
            students = stop.stop_students.all()
        
        serializer = BusStopStudentSerializer(students, many=True)
        return Response(serializer.data)
    
    @action(detail=True, methods=['get'], url_path='drop-off-view')
    def drop_off_view(self, request, pk=None):
        """
        Get drop-off view for the first morning stop.
        Returns the last drop-off stop information if this is the first morning stop.
        """
        stop = self.get_object()
        
        # Check if this is the first morning stop
        if stop.route_type == 'morning' and stop.stop_order == 1:
            drop_off_stop = stop.corresponding_drop_off_stop
            if drop_off_stop:
                serializer = BusStopSerializer(drop_off_stop)
                return Response({
                    'success': True,
                    'message': 'Drop-off stop information for first morning stop',
                    'first_morning_stop': BusStopSerializer(stop).data,
                    'last_drop_off_stop': serializer.data
                })
            else:
                return Response({
                    'success': False,
                    'message': 'No drop-off stop found. The last drop-off stop will be created automatically when saved.',
                    'first_morning_stop': BusStopSerializer(stop).data
                })
        else:
            return Response({
                'success': False,
                'message': 'This endpoint is only available for the first morning stop (stop_order=1, route_type=morning)'
            }, status=status.HTTP_400_BAD_REQUEST)


class BusStopStudentViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for BusStopStudent management"""
    queryset = BusStopStudent.objects.all()
    serializer_class = BusStopStudentSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['bus_stop', 'student']
    search_fields = ['student_name', 'student_id_string', 'student__student_id', 'student__student_name']
    ordering_fields = ['created_at']
    ordering = ['bus_stop', 'student_name']
    
    def create(self, request, *args, **kwargs):
        """Override create to fetch student by student_id and validate school match"""
        student_id = request.data.get('student_id')
        stop_id = request.data.get('stop')
        
        if not student_id:
            return Response(
                {'error': 'student_id is required'},
                status=status.HTTP_400_BAD_REQUEST
            )
        
        if not stop_id:
            return Response(
                {'error': 'stop is required'},
                status=status.HTTP_400_BAD_REQUEST
            )
        
        try:
            stop = BusStop.objects.select_related('bus', 'bus__school').get(pk=stop_id)
        except BusStop.DoesNotExist:
            return Response(
                {'error': 'Stop not found'},
                status=status.HTTP_404_NOT_FOUND
            )
        
        # Get the bus and its school
        bus = stop.bus
        bus_school = bus.school
        
        if not bus_school:
            return Response(
                {'error': 'Bus does not have an associated school'},
                status=status.HTTP_400_BAD_REQUEST
            )
        
        try:
            # Find student by student_id and filter by school_id to ensure it belongs to the same school
            student = Student.objects.select_related('school').get(
                student_id=student_id,
                school=bus_school
            )
        except Student.DoesNotExist:
            return Response(
                {
                    'error': f'Student with ID {student_id} not found in school {bus_school.school_name}. Please ensure the student belongs to the same school as the bus.',
                    'school_id': str(bus_school.school_id)
                },
                status=status.HTTP_404_NOT_FOUND
            )
        
        # Additional validation: ensure student's school matches bus's school
        if student.school != bus_school:
            return Response(
                {
                    'error': f'Student belongs to a different school. Bus belongs to {bus_school.school_name}, but student belongs to {student.school.school_name}',
                    'bus_school_id': str(bus_school.school_id),
                    'student_school_id': str(student.school.school_id)
                },
                status=status.HTTP_400_BAD_REQUEST
            )
        
        # Check if student is already assigned to this stop
        if BusStopStudent.objects.filter(bus_stop=stop, student=student).exists():
            return Response(
                {'error': 'Student is already assigned to this stop'},
                status=status.HTTP_400_BAD_REQUEST
            )
        
        # Check if student is already assigned to any other stop of the same bus
        existing_assignment = BusStopStudent.objects.filter(
            bus_stop__bus=bus,
            student=student
        ).select_related('bus_stop').first()
        
        if existing_assignment:
            return Response(
                {
                    'error': f'Student is already assigned to another stop: {existing_assignment.bus_stop.stop_name} (Stop {existing_assignment.bus_stop.stop_order}, {existing_assignment.bus_stop.get_route_type_display()})',
                    'existing_stop_name': existing_assignment.bus_stop.stop_name,
                    'existing_stop_order': existing_assignment.bus_stop.stop_order,
                    'existing_route_type': existing_assignment.bus_stop.route_type,
                },
                status=status.HTTP_400_BAD_REQUEST
            )
        
        # Check if student is already assigned to a DIFFERENT bus
        different_bus_assignment = BusStopStudent.objects.filter(
            student=student
        ).exclude(
            bus_stop__bus=bus
        ).select_related('bus_stop', 'bus_stop__bus').first()
        
        if different_bus_assignment:
            assigned_bus = different_bus_assignment.bus_stop.bus
            return Response(
                {
                    'error': f'Student is already assigned to Bus Number: {assigned_bus.bus_number}. Please remove the student from that bus first before assigning to this bus.',
                    'assigned_bus_number': assigned_bus.bus_number,
                    'assigned_stop_name': different_bus_assignment.bus_stop.stop_name,
                },
                status=status.HTTP_400_BAD_REQUEST
            )
        
        # Create the BusStopStudent
        bus_stop_student = BusStopStudent.objects.create(
            bus_stop=stop,
            student=student
        )
        
        serializer = self.get_serializer(bus_stop_student)
        return Response(serializer.data, status=status.HTTP_201_CREATED)


class SchoolViewSet(viewsets.ViewSet):
    """ViewSet for getting current user's school"""
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    
    @action(detail=False, methods=['get'], url_path='current')
    def current(self, request):
        """Get the school associated with the current logged-in user"""
        from super_admin.serializers import SchoolSerializer
        from main_login.utils import get_user_school
        
        try:
            school = get_user_school(request.user)
            
            if not school:
                return Response(
                    {
                        'success': False,
                        'message': 'No school found for this user. Please contact administrator.',
                        'error': 'School not found'
                    },
                    status=status.HTTP_404_NOT_FOUND
                )
            
            serializer = SchoolSerializer(school, context={'request': request})
            return Response(
                {
                    'success': True,
                    'data': serializer.data
                },
                status=status.HTTP_200_OK
            )
        except Exception as e:
            return Response(
                {
                    'success': False,
                    'message': str(e),
                    'error': 'Failed to fetch school'
                },
                status=status.HTTP_500_INTERNAL_SERVER_ERROR
            )

    @action(detail=False, methods=['post'], url_path='upload-logo')
    def upload_logo(self, request):
        """Upload school logo"""
        from super_admin.serializers import SchoolSerializer
        from main_login.utils import get_user_school
        
        try:
            school = get_user_school(request.user)
            
            if not school:
                return Response(
                    {
                        'success': False,
                        'message': 'No school found for this user. Please contact administrator.',
                        'error': 'School not found'
                    },
                    status=status.HTTP_404_NOT_FOUND
                )
            
            logo = request.FILES.get('logo')
            if not logo:
                return Response(
                    {
                        'success': False,
                        'message': 'No logo file provided.',
                        'error': 'Missing file'
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )
                
            school.logo = logo
            school.save()
            
            serializer = SchoolSerializer(school, context={'request': request})
            return Response(
                {
                    'success': True,
                    'message': 'Logo uploaded successfully',
                    'data': serializer.data
                },
                status=status.HTTP_200_OK
            )
        except Exception as e:
            return Response(
                {
                    'success': False,
                    'message': str(e),
                    'error': 'Failed to upload logo'
                },
                status=status.HTTP_500_INTERNAL_SERVER_ERROR
            )


class EventViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Event management"""
    queryset = Event.objects.all()
    serializer_class = EventSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['category', 'status', 'start_datetime']
    search_fields = ['name', 'location', 'organizer', 'description']
    ordering_fields = ['start_datetime', 'created_at', 'name']
    ordering = ['-start_datetime', '-created_at']
    
    def get_permissions(self):
        """Allow read/create/update/delete without auth for development - can be adjusted"""
        if self.action in ['list', 'retrieve', 'create', 'update', 'partial_update', 'destroy']:
            return [AllowAny()]
        return [IsAuthenticated(), IsManagementAdmin | (IsFinancial & IsReadOnly)]
    
    def create(self, request, *args, **kwargs):
        """Override create to automatically get school from logged-in user if not provided"""
        # Get school from request data if provided
        school_id = request.data.get('school')
        
        # If school_id not provided, try to get it from the logged-in user
        if not school_id:
            if request.user.is_authenticated:
                try:
                    school = School.objects.filter(user=request.user).first()
                    if not school:
                        # Try to get school_id from user's school relationship
                        school_id_from_user = get_user_school_id(request.user)
                        if school_id_from_user:
                            try:
                                school = School.objects.get(school_id=school_id_from_user)
                            except School.DoesNotExist:
                                school = None
                    
                    if school:
                        # Create mutable copy of request data and add school_id
                        mutable_data = request.data.copy()
                        if hasattr(mutable_data, '_mutable'):
                            mutable_data._mutable = True
                        mutable_data['school'] = school.school_id
                        # Update request data - use QueryDict for proper handling
                        from django.http import QueryDict
                        if isinstance(request.data, QueryDict):
                            request._full_data = QueryDict('', mutable=True)
                            request._full_data.update(mutable_data)
                        else:
                            request._full_data = mutable_data
                    else:
                        return Response(
                            {
                                'success': False,
                                'message': 'No school found. Please contact administrator to assign a school to your account.',
                                'error': 'School not found'
                            },
                            status=status.HTTP_400_BAD_REQUEST
                        )
                except Exception as e:
                    return Response(
                        {
                            'success': False,
                            'message': f'Error getting school: {str(e)}',
                            'error': 'Failed to get school'
                        },
                        status=status.HTTP_400_BAD_REQUEST
                    )
            else:
                # For unauthenticated requests (development), try to get school from first available school
                # This is for development/testing only
                try:
                    school = School.objects.first()
                    if school:
                       # Using .dict() or dict() instead of .copy() to avoid deepcopy issues with file streams
                        # This prevents crashes when handling file uploads in DRF
                        mutable_data = request.data.dict() if hasattr(request.data, 'dict') else dict(request.data)
                        
                        # Use 'school_id' variable from the previous block (not 'school.school_id')
                        mutable_data['school'] = school_id
                        
                        # Update request data
                        request._full_data = mutable_data
                    else:
                        return Response(
                            {
                                'success': False,
                                'message': 'No school found in database. Please create a school first.',
                                'error': 'School required'
                            },
                            status=status.HTTP_400_BAD_REQUEST
                        )
                except Exception as e:
                    return Response(
                        {
                            'success': False,
                            'message': f'Error getting school: {str(e)}',
                            'error': 'Failed to get school'
                        },
                        status=status.HTTP_400_BAD_REQUEST
                    )
        
        # Call parent create method
        try:
            # Use request._full_data if it was modified, otherwise use request.data
            data_to_use = getattr(request, '_full_data', None)
            if data_to_use is None:
                data_to_use = request.data
            
            # Convert QueryDict to dict if needed for better handling
            if hasattr(data_to_use, 'dict'):
                data_to_use = data_to_use.dict()
            
            serializer = self.get_serializer(data=data_to_use)
            if not serializer.is_valid():
                # Return validation errors
                import logging
                logger = logging.getLogger(__name__)
                logger.error(f'Activity validation errors: {serializer.errors}')
                logger.error(f'Received data: {data_to_use}')
                return Response(
                    {
                        'success': False,
                        'message': 'Validation error',
                        'errors': serializer.errors,
                        'received_data': {k: v for k, v in data_to_use.items()},
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )
            
            self.perform_create(serializer)
            headers = self.get_success_headers(serializer.data)
            return Response(
                {
                    'success': True,
                    'data': serializer.data
                },
                status=status.HTTP_201_CREATED,
                headers=headers
            )
        except Exception as e:
            # Return detailed error information
            import traceback
            import logging
            logger = logging.getLogger(__name__)
            logger.error(f'Error creating activity: {str(e)}')
            logger.error(traceback.format_exc())
            return Response(
                {
                    'success': False,
                    'message': f'Error creating activity: {str(e)}',
                    'error': str(e),
                    'traceback': traceback.format_exc() if settings.DEBUG else None
                },
                status=status.HTTP_400_BAD_REQUEST
            )
    
    
    def perform_create(self, serializer):
        """Set school_id when creating event"""
        event = serializer.save()
        
        # Set school_id after save (since it's read-only in serializer)
        school_id = self.get_school_id()
        if school_id:
            from super_admin.models import School
            Event.objects.filter(pk=event.pk).update(school_id=school_id)
            try:
                school = School.objects.get(school_id=school_id)
                Event.objects.filter(pk=event.pk).update(school_name=school.school_name)
            except School.DoesNotExist:
                pass
    
    def perform_update(self, serializer):
        """Update event - school_id should already be set"""
        serializer.save()


class DepartmentViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Department management"""
    queryset = Department.objects.all()
    serializer_class = DepartmentSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['name', 'code']
    search_fields = ['name', 'code', 'head_name', 'email']
    ordering_fields = ['name', 'faculty_count', 'student_count']
    ordering = ['name']

    def get_permissions(self):
        if self.action in ['list', 'retrieve', 'create', 'update', 'partial_update', 'destroy']:
            return [AllowAny()]
        return [IsAuthenticated(), IsManagementAdmin | (IsFinancial & IsReadOnly)]

    def perform_create(self, serializer):
        """Set school reference when creating department"""
        department = serializer.save()
        
        school_id = self.get_school_id()
        if school_id:
            from super_admin.models import School
            try:
                school = School.objects.get(school_id=school_id)
                Department.objects.filter(pk=department.pk).update(
                    school=school,
                    school_name=school.school_name
                )
            except School.DoesNotExist:
                pass


class CampusFeatureViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for CampusFeature management"""
    queryset = CampusFeature.objects.all()
    serializer_class = CampusFeatureSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['category', 'status']
    search_fields = ['name', 'description', 'location']
    ordering_fields = ['name', 'category', 'date_added']
    ordering = ['-date_added']

    def get_permissions(self):
        if self.action in ['list', 'retrieve', 'create', 'update', 'partial_update', 'destroy']:
            return [AllowAny()]
        return [IsAuthenticated(), IsManagementAdmin | (IsFinancial & IsReadOnly)]

    def perform_create(self, serializer):
        """Set school reference when creating campus feature"""
        feature = serializer.save()
        
        school_id = self.get_school_id()
        if school_id:
            from super_admin.models import School
            try:
                school = School.objects.get(school_id=school_id)
                CampusFeature.objects.filter(pk=feature.pk).update(
                    school=school,
                    school_name=school.school_name
                )
            except School.DoesNotExist:
                pass


class AwardViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Award management"""
    queryset = Award.objects.all()
    serializer_class = AwardSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['category', 'level', 'date']
    search_fields = ['title', 'recipient', 'description']
    ordering_fields = ['date', 'created_at', 'title']
    ordering = ['-date', '-created_at']
    
    def get_permissions(self):
        """Allow read/create/update/delete without auth for development - can be adjusted"""
        # Allow public access for downloading templates if needed, otherwise strict
        if self.action in ['download_template']:
            return [AllowAny()]
        # Strict permissions from Remote
        return [IsAuthenticated(), (IsManagementAdmin | (IsFinancial & IsReadOnly))()]
    
    def get_queryset(self):
        """Filter awards by school_id"""
        queryset = super().get_queryset()
        
        # Get school_id from user or use first school for development
        from main_login.utils import get_user_school_id
        school_id = get_user_school_id(self.request.user)
        
        if not school_id and self.request.user.is_staff:
             # Development fallback
             from super_admin.models import School
             school = School.objects.first()
             if school:
                 school_id = school.school_id
        
        if school_id:
            queryset = queryset.filter(school_id=school_id)
        
        return queryset

    def create(self, request, *args, **kwargs):
        """Override create to handle school assignment and validation (Fixes File Upload Crash)"""
        # Get school from request data if provided
        school_id = request.data.get('school_id') or request.data.get('school')
        
        # If school_id not provided, try to get it from the logged-in user
        if not school_id:
            from main_login.utils import get_user_school_id
            school_id = get_user_school_id(request.user)
            
        # FIX for TypeError: cannot pickle 'BufferedRandom' instances
        # We avoid request.data.copy() which calls deepcopy
        data = request.data.dict() if hasattr(request.data, 'dict') else dict(request.data)
        
        if school_id:
            data['school_id'] = school_id
            data['team_id'] = "" # Consistency with Excel import
            from super_admin.models import School
            try:
                school = School.objects.get(school_id=school_id)
                data['school_name'] = school.school_name
            except School.DoesNotExist:
                pass
        
        # Handle recipient logic (manual team data)
        # If student_ids provided but recipient is empty, auto-populate from student names
        s_ids = data.get('student_ids', '')
        if s_ids and not data.get('recipient'):
            ids = [i.strip() for i in str(s_ids).split(',') if i.strip()]
            from .models import Student
            students = Student.objects.filter(student_id__in=ids, school_id=school_id)
            if students.exists():
                name_map = {s.student_id: s.student_name for s in students}
                names = [name_map.get(sid) for sid in ids if name_map.get(sid)]
                data['recipient'] = ", ".join(names)

        # Merge files back into data if they were lost (dict() handles this usually)
        if request.FILES:
            for key, file in request.FILES.items():
                data[key] = file

        serializer = self.get_serializer(data=data)
        if serializer.is_valid():
            # Pass school info explicitly to save() via perform_create
            self.perform_create(
                serializer, 
                school_id=school_id, 
                school_name=data.get('school_name')
            )
            return Response(
                {
                    'success': True,
                    'data': serializer.data
                },
                status=status.HTTP_201_CREATED
            )
        
        return Response(
            {
                'success': False,
                'message': 'Validation error',
                'errors': serializer.errors
            },
            status=status.HTTP_400_BAD_REQUEST
        )

    def perform_create(self, serializer, **kwargs):
        """Set school reference for the award"""
        serializer.save(**kwargs)

    def perform_update(self, serializer):
        """Update award"""
        serializer.save()

    @action(detail=False, methods=['get'])
    def download_template(self, request):
        """Generate Excel template for bulk award import"""
        import openpyxl
        from io import BytesIO
        
        wb = openpyxl.Workbook()
        
        # Template Sheet
        ws = wb.active
        ws.title = "Template"
        headers = [
            'Team Number', 'Award Title', 'Category', 'Student ID', 
            'Date (YYYY-MM-DD)', 'Description', 'Level', 'Presented By', 
            'Award Document'
        ]
        ws.append(headers)
        
        # Instructions Sheet
        ws_inst = wb.create_sheet("Instructions")
        ws_inst.append(['Column', 'Description', 'Mandatory'])
        ws_inst.append(['Team Number', 'Group rows with the same number to create a single Award card for a team (use 1, 2, 3...)', 'No'])
        ws_inst.append(['Award Title', 'Official title of the award (First row of team is used)', 'Yes'])
        ws_inst.append(['Category', 'Academic, Sports, Arts, etc. (First row of team is used)', 'Yes'])
        ws_inst.append(['Student ID', 'Valid Student ID from school records', 'Yes'])
        ws_inst.append(['Date', 'Date of award in YYYY-MM-DD format (First row of team is used)', 'Yes'])
        ws_inst.append(['Description', 'Brief details about the achievement', 'No'])
        ws_inst.append(['Level', 'School, District, State, etc. (First row of team is used)', 'Yes'])
        ws_inst.append(['Presented By', 'Name of the person or organization', 'No'])
        ws_inst.append(['Award Document', 'Place/Paste the certificate image for THIS student in this row', 'No'])
        
        ws_inst.append([])
        ws_inst.append(['Note on Documents:', 'Place/Paste the award photo or certificate directly into the "Award Document" column. Each image will be automatically linked to the student in that row.'])
        
        # Set column widths
        for ws_iterator in [ws, ws_inst]:
            for column_cells in ws_iterator.columns:
                try:
                    length = max(len(str(cell.value)) for cell in column_cells if cell.value)
                    ws_iterator.column_dimensions[column_cells[0].column_letter].width = length + 2
                except:
                    pass

        output = BytesIO()
        wb.save(output)
        output.seek(0)
        
        response = HttpResponse(
            output.read(),
            content_type='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        )
        response['Content-Disposition'] = 'attachment; filename=awards_import_template.xlsx'
        return response

    @action(detail=False, methods=['post'])
    def import_excel(self, request):
        """Import awards from Excel with optional images"""
        # [Huge import logic from HEAD preserved below]
        excel_file = request.FILES.get('excel_file')
        if not excel_file:
            return Response({'success': False, 'message': 'No Excel file uploaded'}, status=status.HTTP_400_BAD_REQUEST)

        # Get school_id
        from main_login.utils import get_user_school_id
        school_id = get_user_school_id(request.user)
        if not school_id:
             # Development fallback
             from super_admin.models import School
             school = School.objects.first()
             if school: school_id = school.school_id
        
        if not school_id:
            return Response({'success': False, 'message': 'Could not determine school ID'}, status=status.HTTP_400_BAD_REQUEST)
            
        school_name = ""
        try:
            from super_admin.models import School
            school_obj = School.objects.get(school_id=school_id)
            school_name = school_obj.school_name
        except:
            pass

        from datetime import datetime
        print(f"\n--- IMPORT_EXCEL: [{datetime.now().strftime('%H:%M:%S')}] Starting Import Process ---", flush=True)
        try:
            import openpyxl
            wb = openpyxl.load_workbook(excel_file)
            if "Template" not in wb.sheetnames:
                return Response({'success': False, 'message': 'Invalid Excel format. Could not find "Template" sheet.'}, status=status.HTTP_400_BAD_REQUEST)
            
            ws = wb["Template"]
            
            # Map images to rows
            image_map = {}
            
            # Helper to extract bytes from openpyxl image
            def get_img_bytes(img):
                try:
                    if hasattr(img, 'p_img'):
                        from io import BytesIO
                        out = BytesIO()
                        img.p_img.save(out, format=img.p_img.format or 'PNG')
                        return out.getvalue()
                    if hasattr(img, '_data'):
                        return img._data()
                    img_src = getattr(img, 'ref', None) or getattr(img, 'image', None)
                    if img_src and hasattr(img_src, 'tobytes'):
                        return img_src.tobytes()
                    elif img_src and hasattr(img_src, 'read'):
                        img_src.seek(0)
                        return img_src.read()
                except Exception as ex:
                    print(f"DEBUG: Error extracting bytes: {str(ex)}", flush=True)
                return None

            # 1. Try standard openpyxl images (anchor row is 0-based in openpyxl; Excel row = row + 1)
            if hasattr(ws, '_images') and ws._images:
                for img_idx, img in enumerate(ws._images):
                    row = None
                    try:
                        if hasattr(img.anchor, '_from'):
                            row = img.anchor._from.row
                        elif hasattr(img.anchor, 'row'):
                            row = img.anchor.row
                    except Exception:
                        pass
                    if row is not None:
                        img_bytes = get_img_bytes(img)
                        if img_bytes:
                            # openpyxl anchor row is 0-based; Excel row 2 = index 1 -> key 2
                            excel_row = row + 1
                            image_map[excel_row] = img_bytes
                            # Also store by raw row in case of 1-based in some versions
                            image_map[row] = img_bytes

            # 2. Fallback: extract images from ZIP xl/media/ and assign by order to data rows
            if not image_map:
                try:
                    import zipfile
                    excel_file.seek(0)
                    with zipfile.ZipFile(excel_file, 'r') as z:
                        # Include any file under xl/media/ (image1.png, image2.jpeg, etc.)
                        media_files = [n for n in z.namelist() if n.startswith('xl/media/') and len(n) > len('xl/media/') and not n.endswith('/')]
                        media_files.sort()
                        for idx, name in enumerate(media_files):
                            try:
                                data = z.read(name)
                                if data and len(data) > 100:
                                    image_map[2 + idx] = data
                            except Exception:
                                continue
                except Exception as ze:
                    print(f"DEBUG: [import_excel] ZIP fallback: {ze}", flush=True)

            print(f"DEBUG: [import_excel] image_map size = {len(image_map)}", flush=True)
            from django.utils import timezone
            from django.db import transaction
            from .models import Student, Award, AwardCertificate
            from django.core.files.base import ContentFile
            
            success_count = 0
            errors = []
            
            rows = list(ws.iter_rows(min_row=2, values_only=True))
            groups = []
            import uuid
            
            # Grouping Logic
            for i, row in enumerate(rows):
                if not any(row): continue
                team_val = str(row[0]).strip() if row[0] is not None else ""
                actual_team_id = team_val if team_val else f"single_{uuid.uuid4().hex[:8]}"
                # Excel row number (1-based); first data row is 2
                excel_row = 2 + i
                row_data = {
                    'row_idx': i + 1,
                    'excel_row': excel_row,
                    'team_id': actual_team_id,
                    'title': row[1],
                    'category': row[2],
                    'student_id': str(row[3]).strip() if row[3] else "",
                    'date_val': row[4],
                    'desc': row[5],
                    'level': row[6],
                    'presented_by': row[7],
                }
                
                group = next((g for g in groups if g['team_id'] == actual_team_id and actual_team_id and not actual_team_id.startswith('single_')), None)
                if group:
                    group['rows'].append(row_data)
                else:
                    groups.append({'team_id': actual_team_id, 'rows': [row_data]})

            with transaction.atomic():
                for group in groups:
                    first_row = group['rows'][0]
                    valid_students = []
                    group_errors = []
                    
                    for r_data in group['rows']:
                        sid = r_data['student_id']
                        if not sid:
                            group_errors.append(f"Row {r_data['row_idx'] + 1}: Student ID is mandatory")
                            continue
                        
                        id_strings = [s.strip() for s in sid.split(',') if s.strip()]
                        for s_id in id_strings:
                            student = Student.objects.filter(student_id=s_id, school_id=school_id).first()
                            if not student:
                                student = Student.objects.filter(student_id__iexact=s_id, school_id=school_id).first()
                                if not student:
                                    group_errors.append(f"Row {r_data['row_idx'] + 1}: Student ID {s_id} not found")
                                    continue
                            valid_students.append(student)
                    
                    if group_errors:
                        errors.extend(group_errors)
                        continue
                    
                    if not valid_students: continue
                        
                    # Date parsing
                    date_val = first_row['date_val']
                    try:
                        if hasattr(date_val, 'date'): date_obj = date_val.date()
                        else: date_obj = date_val
                    except: date_obj = timezone.now().date()

                    final_recipient = ", ".join([s.student_name for s in valid_students])
                    final_student_ids = ",".join(list(set([s.student_id for s in valid_students])))

                    save_award = Award(
                        school_id=school_id,
                        school_name=school_name,
                        title=first_row['title'] or "Award",
                        category=first_row['category'] or "Other",
                        recipient=final_recipient,
                        student_ids=final_student_ids,
                        date=date_obj,
                        description=first_row['desc'] or "",
                        level=first_row['level'] or "School",
                        presented_by=first_row['presented_by'] or "",
                        team_id=group['team_id'] if not group['team_id'].startswith('single_') else ""
                    )
                    save_award.save()
                    award = save_award
                    
                    # Handle Images: map row -> image bytes (use excel_row for image_map lookup)
                    group_images = {}
                    for r_data in group['rows']:
                        ridx = r_data['row_idx']
                        excel_row = r_data.get('excel_row', 2 + (ridx - 1))
                        if excel_row in image_map:
                            group_images[ridx] = image_map[excel_row]
                        elif ridx in image_map:
                            group_images[ridx] = image_map[ridx]
                    first_group_image = list(group_images.values())[0] if group_images else None

                    # Certificates: save each row's image only to AwardCertificate (do not set award.document
                    # to avoid duplicate URLs: same image would appear as main doc + first certificate).
                    for r_data in group['rows']:
                        excel_row = r_data.get('excel_row', 2 + (r_data['row_idx'] - 1))
                        image_content = group_images.get(r_data['row_idx']) or image_map.get(excel_row) or first_group_image
                        
                        if image_content:
                            import time
                            ts = int(time.time() * 1000)
                            cert = AwardCertificate(award=award, student_id=r_data['student_id'])
                            file_name = f"{r_data['student_id']}_{ts}_cert.png"
                            cert.document.save(file_name, ContentFile(image_content), save=True)
                    
                    success_count += 1
            
            if errors:
                return Response({'success': False, 'message': 'Import failed due to errors', 'errors': errors}, status=status.HTTP_400_BAD_REQUEST)
            
            if success_count > 0:
                return Response({'success': True, 'message': f'Successfully imported {success_count} awards'})
            
            return Response({'success': False, 'message': 'No valid award data found in Excel'})

        except Exception as e:
            import traceback
            traceback.print_exc()
            return Response({
                'success': False, 
                'message': f'Error processing Excel: {str(e)}', 
                'trace': traceback.format_exc()
            }, status=status.HTTP_500_INTERNAL_SERVER_ERROR)

    @action(detail=False, methods=['get'], url_path='validate-student')
    def validate_student(self, request):
        """
        Validate student ID and return student details if found in the user's school.
        """
        student_id = request.query_params.get('student_id')
        if not student_id:
            return Response({'error': 'Student ID is required'}, status=status.HTTP_400_BAD_REQUEST)
            
        from main_login.utils import get_user_school_id
        school_id = get_user_school_id(request.user)
        
        if not school_id and not request.user.is_staff:
            return Response({'error': 'User is not associated with any school'}, status=status.HTTP_403_FORBIDDEN)

        try:
            from .models import Student
            query = Student.objects.filter(student_id=student_id)
            if school_id:
                query = query.filter(school__school_id=school_id)
                
            student = query.first()
            
            if not student:
                # Check global existence for better error message
                if Student.objects.filter(student_id=student_id).exists():
                     return Response({'error': 'There is no student on this id in your school'}, status=status.HTTP_404_NOT_FOUND)
                return Response({'error': 'There is no student on this id'}, status=status.HTTP_404_NOT_FOUND)
                
            return Response({
                'valid': True,
                'student_id': student.student_id,
                'student_name': student.student_name,
                'class': student.applying_class,
                'section': student.section,
                'school_id': student.school.school_id,
                'school_name': student.school.school_name
            })
            
        except Exception as e:
            return Response({'error': str(e)}, status=status.HTTP_500_INTERNAL_SERVER_ERROR)
        serializer.save()


class ActivityViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Activity management"""
    queryset = Activity.objects.all()
    serializer_class = ActivitySerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['category', 'status', 'start_date', 'end_date']
    search_fields = ['name', 'instructor', 'location', 'description']
    ordering_fields = ['created_at', 'start_date', 'name']
    ordering = ['-created_at']
    
    def get_permissions(self):
        """Allow read/create/update/delete without auth for development - can be adjusted"""
        if self.action in ['list', 'retrieve', 'create', 'update', 'partial_update', 'destroy']:
            return [AllowAny()]
        return [IsAuthenticated(), IsManagementAdmin | (IsFinancial & IsReadOnly)]

    def perform_create(self, serializer):
        """Set school reference when creating activity"""
        activity = serializer.save()
        
        school_id = self.get_school_id()
        if school_id:
            from super_admin.models import School
            # Create a separate update query to set the foreign key directly by ID
            # This avoids needing to fetch the School object if we only have the ID
            Activity.objects.filter(pk=activity.pk).update(school_id=school_id)
            
            # Try to set school_name as well if possible
            try:
                school = School.objects.get(school_id=school_id)
                Activity.objects.filter(pk=activity.pk).update(school_name=school.school_name)
            except School.DoesNotExist:
                pass

    def perform_update(self, serializer):
        """Update activity"""
        serializer.save()


class GalleryViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Gallery management"""
    queryset = Gallery.objects.prefetch_related('images').all()
    serializer_class = GallerySerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['category', 'date', 'school_id']
    search_fields = ['title', 'description', 'photographer', 'location']
    ordering_fields = ['date', 'created_at', 'title']
    ordering = ['-date', '-created_at']
    
    def perform_create(self, serializer):
        """Override to handle image uploads if any"""
        gallery = serializer.save()
        
        # Handle multiple image uploads if present in request.FILES
        # Expecting keys like 'images[0]', 'images[1]' or just 'images' list
        if self.request.FILES:
            for key, file in self.request.FILES.items():
                if key.startswith('image'):
                    # Save each image
                    GalleryImage.objects.create(
                        gallery=gallery,
                        image=file  # Django handles file upload to MEDIA_ROOT
                    )


class PushNotificationLogViewSet(SchoolFilterMixin, viewsets.ReadOnlyModelViewSet):
    """Read-only list of sent push notifications for the current school."""
    queryset = PushNotificationLog.objects.select_related('created_by').all()
    serializer_class = PushNotificationLogSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin]
    filter_backends = [filters.OrderingFilter]
    ordering_fields = ['created_at']
    ordering = ['-created_at']


class BusStopStudentViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Bus Stop Student assignments"""
    queryset = BusStopStudent.objects.select_related('bus_stop', 'student').all()
    serializer_class = BusStopStudentSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['bus_stop', 'student', 'school_id']
    search_fields = ['student_id_string', 'student_name']
    ordering_fields = ['created_at', 'student_name']
    ordering = ['bus_stop', 'student_name']
    
    def get_permissions(self):
        """Allow read/create/update/delete without auth for development - can be adjusted"""
        if self.action in ['list', 'retrieve', 'create', 'update', 'partial_update', 'destroy']:
            return [AllowAny()]
        return [IsAuthenticated(), IsManagementAdmin()]
    
    def get_queryset(self):
        """Filter bus stop students by school_id"""
        queryset = super().get_queryset()
        
        # Get school_id from user or use first school for development
        from main_login.utils import get_user_school_id
        school_id = get_user_school_id(self.request.user)
        
        if not school_id and self.request.user.is_staff:
            # Development fallback
            from super_admin.models import School
            school = School.objects.first()
            if school:
                school_id = school.school_id
        
        if school_id:
            queryset = queryset.filter(school_id=school_id)
        
        return queryset


# -------------------------
# FCM Push: send from management to students/teachers
# -------------------------

@api_view(['POST'])
@permission_classes([IsAuthenticated, IsManagementAdmin])
def send_push_notification(request):
    """
    Send FCM push notification to students and/or teachers in the management user's school.
    Body: { "audience": "all_students" | "all_teachers" | "both", "title": "...", "body": "...", "data": {} }
    Optional: "school_id" to target a specific school (super_admin only).
    """
    from main_login.models import FCMDevice
    from main_login.fcm import send_fcm_to_tokens
    from main_login.utils import get_user_school_id

    raw_audience = (request.data.get('audience') or 'both')
    audience = str(raw_audience).strip().lower()
    if audience not in ('all_students', 'all_teachers', 'both'):
        return Response(
            {'error': 'audience must be one of: all_students, all_teachers, both'},
            status=status.HTTP_400_BAD_REQUEST
        )
    title = (request.data.get('title') or '').strip()
    body = (request.data.get('body') or request.data.get('message') or '').strip()
    data = request.data.get('data') or {}
    school_id = (request.data.get('school_id') or '').strip()

    if not title and not body:
        return Response(
            {'error': 'At least one of title or body is required'},
            status=status.HTTP_400_BAD_REQUEST
        )

    if not school_id:
        school_id = get_user_school_id(request.user)
    if not school_id:
        return Response(
            {'error': 'school_id could not be determined. Specify school_id or use a management user with a school.'},
            status=status.HTTP_400_BAD_REQUEST
        )

    # Resolve user IDs: students (and their parents) and/or teachers who can receive FCM (have or can have tokens)
    # - Students: include Student.user_id (if student has login) AND Parent.user_id for parents with students in this school
    # - Teachers: include Teacher.user_id (teachers with login)
    user_ids = set()
    if audience in ('all_students', 'both'):
        student_user_ids = Student.objects.filter(
            school__school_id=school_id
        ).exclude(user_id__isnull=True).values_list('user_id', flat=True)
        user_ids.update(student_user_ids)
        from student_parent.models import Parent
        parent_user_ids = Parent.objects.filter(
            students__school__school_id=school_id
        ).values_list('user_id', flat=True).distinct()
        user_ids.update(parent_user_ids)
    if audience in ('all_teachers', 'both'):
        teacher_user_ids = Teacher.objects.filter(
            school_id=school_id
        ).exclude(user_id__isnull=True).values_list('user_id', flat=True)
        user_ids.update(teacher_user_ids)
    user_ids = {uid for uid in user_ids if uid is not None}

    if not user_ids:
        PushNotificationLog.objects.create(
            title=title or '(No title)',
            body=body or '',
            audience=audience,
            sent_count=0,
            user_count=0,
            school_id=school_id,
            created_by=request.user,
        )
        return Response(
            {'message': 'No users found for the selected audience and school.', 'sent_count': 0},
            status=status.HTTP_200_OK
        )

    tokens = list(
        FCMDevice.objects.filter(user_id__in=user_ids).values_list('token', flat=True).distinct()
    )
    if not tokens:
        PushNotificationLog.objects.create(
            title=title or '(No title)',
            body=body or '',
            audience=audience,
            sent_count=0,
            user_count=len(user_ids),
            school_id=school_id,
            created_by=request.user,
        )
        return Response(
            {'message': 'No FCM devices registered for the selected audience.', 'sent_count': 0},
            status=status.HTTP_200_OK
        )

    send_fcm_to_tokens(tokens, title, body, data=data)
    PushNotificationLog.objects.create(
        title=title or '(No title)',
        body=body or '',
        audience=audience,
        sent_count=len(tokens),
        user_count=len(user_ids),
        school_id=school_id,
        created_by=request.user,
    )
    return Response(
        {'message': 'Push notification sent.', 'sent_count': len(tokens), 'user_count': len(user_ids)},
        status=status.HTTP_200_OK
    )
class RTIDocumentViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for RTI Document management"""
    queryset = RTIDocument.objects.all()
    serializer_class = RTIDocumentSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['category', 'is_active', 'published_date']
    search_fields = ['title', 'description']
    ordering_fields = ['published_date', 'created_at', 'title']
    ordering = ['-published_date', '-created_at']
    
    def perform_create(self, serializer):
        """Set school_id and school_name when creating RTI document"""
        school_id = self.get_school_id()
        
        if school_id:
            from super_admin.models import School
            try:
                school = School.objects.get(school_id=school_id)
                serializer.save(
                    school_id=school_id,
                    school_name=school.school_name
                )
            except School.DoesNotExist:
                serializer.save()
        else:
            serializer.save()
    
    def perform_update(self, serializer):
        """Update RTI document"""
        serializer.save()


class CurriculumViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Curriculum/Lesson Log management"""
    queryset = Curriculum.objects.all().order_by('-date', '-created_at')
    serializer_class = CurriculumSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['subject', 'class_section']
    search_fields = ['topic_covered', 'remarks', 'subject']
    ordering_fields = ['date', 'created_at']
    ordering = ['-date']
    
    def perform_create(self, serializer):
        """Set school_id and school_name when creating curriculum"""
        school_id = self.get_school_id()
        
        if school_id:
            from super_admin.models import School
            try:
                school = School.objects.get(school_id=school_id)
                serializer.save(
                    school_id=school_id,
                    school_name=school.school_name
                )
            except School.DoesNotExist:
                serializer.save()
        else:
            serializer.save()


class StudyMaterialViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Study Material management"""
    queryset = StudyMaterial.objects.all().order_by('-material_date', '-created_at')
    serializer_class = StudyMaterialSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['subject', 'material_type']
    search_fields = ['title', 'description', 'tags']
    ordering_fields = ['material_date', 'created_at']
    ordering = ['-material_date']

    def perform_create(self, serializer):
        """Set school_id and school_name when creating study material"""
        school_id = self.get_school_id()
        
        if school_id:
            from super_admin.models import School
            try:
                school = School.objects.get(school_id=school_id)
                serializer.save(
                    school_id=school_id,
                    school_name=school.school_name
                )
            except School.DoesNotExist:
                serializer.save()
        else:
            serializer.save()

    def perform_update(self, serializer):
        serializer.save()


class GalleryViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Gallery management"""
    queryset = Gallery.objects.all().order_by('-date', '-created_at')
    serializer_class = GallerySerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin | (IsFinancial & IsReadOnly)]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['category', 'date', 'school_id']
    search_fields = ['title', 'description']

    def create(self, request, *args, **kwargs):
        """Normalize payload: strip unknown fields, default title/date/category so create succeeds."""
        from datetime import date as date_type
        raw = getattr(request, 'data', None)
        if raw is None:
            raw = {}
        # Build data with only allowed fields; normalize list values from form encoding
        allowed = {'photo_id', 'title', 'category', 'description', 'date', 'photographer', 'location', 'emoji'}
        data = {}
        for k, v in raw.items():
            if k not in allowed:
                continue
            if isinstance(v, list):
                v = v[0] if v else ''
            data[k] = v
        # Required/default fields
        if not (data.get('title') or '').strip():
            data['title'] = 'Untitled'
        if not data.get('date'):
            data['date'] = date_type.today().isoformat()
        valid_categories = [c[0] for c in Gallery.CATEGORY_CHOICES]
        if data.get('category') not in valid_categories:
            data['category'] = 'Other'
        serializer = self.get_serializer(data=data)
        if not serializer.is_valid():
            return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)
        self.perform_create(serializer)
        headers = self.get_success_headers(serializer.data)
        return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)

    def perform_create(self, serializer):
        """Set school reference when creating gallery"""
        gallery = serializer.save()
        
        school_id = self.get_school_id()
        if school_id:
            from super_admin.models import School
            # Set school_id direct string field
            Gallery.objects.filter(pk=gallery.pk).update(school_id=school_id)
            
            # Try to set school_name as well
            try:
                school = School.objects.get(school_id=school_id)
                Gallery.objects.filter(pk=gallery.pk).update(school_name=school.school_name)
            except School.DoesNotExist:
                pass

    def perform_update(self, serializer):
        """Update gallery"""
        serializer.save()

    @action(detail=True, methods=['post'], url_path='upload-image', parser_classes=[MultiPartParser, FormParser])
    def upload_image(self, request, pk=None):
        """Upload an image for a specific gallery"""
        gallery = self.get_object()
        image_file = request.FILES.get('image')
        
        if not image_file:
            return Response({'error': 'No image file provided'}, status=status.HTTP_400_BAD_REQUEST)
        
        alt_text = request.data.get('caption', '')
        
        gallery_image = GalleryImage.objects.create(
            gallery=gallery,
            image=image_file,
            alt_text=alt_text
        )
        
        return Response(GalleryImageSerializer(gallery_image).data, status=status.HTTP_201_CREATED)





class NotificationViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Notification management (Management Admin access)"""
    queryset = Notification.objects.all()
    serializer_class = NotificationSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['notification_type', 'is_read']
    search_fields = ['title', 'message']
    ordering_fields = ['created_at']
    ordering = ['-created_at']
    
    def get_queryset(self):
        """
        Filter notifications for the current user (recipient).
        This ensures the dashboard shows notifications intended for the logged-in admin.
        """
        return Notification.objects.filter(recipient=self.request.user)

    @action(detail=False, methods=['get'])
    def unread_count(self, request):
        """Get count of unread notifications"""
        count = self.get_queryset().filter(is_read=False).count()
        return Response({'unread_count': count})

    @action(detail=True, methods=['post'])
    def mark_read(self, request, pk=None):
        """Mark notification as read"""
        notification = self.get_object()
        notification.is_read = True
        notification.save()
        return Response({'message': 'Notification marked as read'})


class TimetableViewSet(SchoolFilterMixin, viewsets.ModelViewSet):
    """ViewSet for Timetable management - uses teacher app's Timetable model"""
    # Note: Ensure Timetable model is imported at the top of the file
    queryset = Timetable.objects.all()
    serializer_class = TimetableSerializer
    permission_classes = [IsAuthenticated, IsManagementAdmin]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['teacher', 'class_obj', 'day_of_week', 'subject']
    search_fields = ['teacher__first_name', 'teacher__last_name', 'subject', 'room']
    ordering_fields = ['day_of_week', 'start_time']
    ordering = ['day_of_week', 'start_time']
    pagination_class = None  # Disable pagination to return all entries
    
    def get_permissions(self):
        """Allow read/create/update/delete without auth for development"""
        if self.action in ['list', 'retrieve', 'create', 'update', 'partial_update', 'destroy', 'add_exception']:
            from rest_framework.permissions import AllowAny
            return [AllowAny()]
        return [IsAuthenticated(), IsManagementAdmin()]
    
    def get_queryset(self):
        """Filter timetables by teacher. teacher_id query param is required for list."""
        teacher_id = self.request.query_params.get('teacher_id') or ''
        teacher_id = teacher_id.strip() if isinstance(teacher_id, str) else ''
        if teacher_id:
            # When filtering by teacher_id, bypass school filtering
            # and return all timetables for that teacher
            return Timetable.objects.filter(teacher__employee_no=teacher_id).select_related(
                'teacher', 'teacher__user', 'teacher__department',
                'class_obj', 'class_obj__department',
                'class_obj__teacher', 'class_obj__teacher__user', 'class_obj__teacher__department'
            ).prefetch_related('exceptions')
        
        # Otherwise use normal school-based filtering with optimization
        return super().get_queryset().select_related(
            'teacher', 'teacher__user', 'teacher__department',
            'class_obj', 'class_obj__department',
            'class_obj__teacher', 'class_obj__teacher__user', 'class_obj__teacher__department'
        ).prefetch_related('exceptions')

    def perform_destroy(self, instance):
        """Delete related timetable exceptions first to avoid FK violation."""
        TimetableException.objects.filter(timetable=instance).delete()
        instance.delete()

    def _str_val(self, val):
        """Get a string from request data (may be str or list from form data)."""
        if val is None:
            return ''
        if isinstance(val, list):
            val = val[0] if val else ''
        return str(val).strip()

    def create(self, request, *args, **kwargs):
        """Override create: resolve class_id from class_name+section when missing (for management users)."""
        data = request.data.copy()
        teacher_id_raw = data.get('teacher_id')
        class_id_val = data.get('class_id')
        class_name = self._str_val(data.get('class_name') or data.get('target_class'))
        section = self._str_val(data.get('section') or data.get('target_section'))

        # Normalize teacher_id: frontend may send employee_no (e.g. VVHSEMP-001); serializer expects Teacher PK
        teacher = None
        if teacher_id_raw is not None:
            try:
                raw = teacher_id_raw
                if isinstance(raw, list):
                    raw = raw[0] if raw else None
                if raw is None:
                    pass
                elif isinstance(raw, int) or (isinstance(raw, str) and raw.isdigit()):
                    teacher = Teacher.objects.get(pk=int(raw))
                else:
                    teacher = Teacher.objects.get(employee_no=str(raw).strip())
                data['teacher_id'] = teacher.pk  # Teacher uses employee_no as primary key
            except (Teacher.DoesNotExist, ValueError):
                pass

        entry_type = self._str_val(data.get('entry_type')) or 'class'

        # For break/lunch, class_id must not be required; ensure we don't send empty string
        if entry_type in ('break', 'lunch'):
            data['class_id'] = None

        # For entry_type 'class', we must have class_id (resolve from class_name+section if missing)
        if entry_type == 'class':
            if not class_id_val or class_id_val == 'null' or class_id_val == '':
                if not class_name or not section:
                    return Response(
                        {'detail': 'Please select Class and Section in the form.', 'errors': {'class_id': ['Class and Section are required for a class entry.']}},
                        status=status.HTTP_400_BAD_REQUEST,
                    )
                if not teacher:
                    return Response(
                        {'detail': 'Teacher not found. Please check teacher_id.', 'errors': {'teacher_id': ['Invalid or missing.']}},
                        status=status.HTTP_400_BAD_REQUEST,
                    )
                school_id = teacher.school_id or get_user_school_id(request.user)
                if not school_id:
                    return Response(
                        {'detail': 'Could not determine school. Please try again.', 'errors': {'class_id': ['School not found.']}},
                        status=status.HTTP_400_BAD_REQUEST,
                    )
                try:
                    class_obj = Class.objects.filter(
                        name__iexact=class_name,
                        section__iexact=section,
                        school_id=school_id,
                    ).order_by('-created_at').first()
                    if not class_obj:
                        class_obj = Class.objects.create(
                            name=class_name,
                            section=section,
                            school_id=school_id,
                            school_name=getattr(teacher, 'school_name', None) or '',
                            academic_year='2025-2026',
                            teacher=teacher,
                            priority=0,
                        )
                    data['class_id'] = class_obj.id
                except Exception as e:
                    return Response(
                        {'detail': f'Could not find or create class for "{class_name}" - "{section}": {e}', 'errors': {'class_id': [str(e)]}},
                        status=status.HTTP_400_BAD_REQUEST,
                    )

        # Remove extra keys so serializer only sees allowed fields
        for key in ('class_name', 'target_class', 'section', 'target_section'):
            data.pop(key, None)

        serializer = self.get_serializer(data=data)
        if not serializer.is_valid():
            err_msg = '; '.join(
                f'{k}: {v[0]}' if isinstance(v, list) else f'{k}: {v}'
                for k, v in serializer.errors.items()
            )
            return Response(
                {'detail': err_msg, 'errors': serializer.errors},
                status=status.HTTP_400_BAD_REQUEST,
            )
        
        self.perform_create(serializer)
        headers = self.get_success_headers(serializer.data)
        return Response(serializer.data, status=status.HTTP_201_CREATED, headers=headers)
    
    @action(detail=False, methods=['delete'], url_path='delete-by-teacher')
    def delete_by_teacher(self, request):
        """Delete all timetable entries for a specific teacher"""
        teacher_id = request.query_params.get('teacher_id')
        if not teacher_id:
            return Response({'error': 'teacher_id parameter required'}, status=status.HTTP_400_BAD_REQUEST)
        
        # Find teacher by employee_no
        try:
            teacher = Teacher.objects.get(employee_no=teacher_id)
        except Teacher.DoesNotExist:
            return Response({'error': f'Teacher {teacher_id} not found'}, status=status.HTTP_404_NOT_FOUND)
        
        # Delete timetable exceptions first (they reference timetables), then timetables
        timetables_qs = Timetable.objects.filter(teacher=teacher)
        TimetableException.objects.filter(timetable__in=timetables_qs).delete()
        deleted_info = timetables_qs.delete()
        deleted_count = deleted_info[0] if deleted_info else 0

        return Response({
            'message': f'Deleted {deleted_count} timetable entries for teacher {teacher.first_name} {teacher.last_name}',
            'deleted_count': deleted_count
        }, status=status.HTTP_200_OK)
    
    @action(detail=False, methods=['post'], url_path='delete-selected')
    def delete_selected(self, request):
        """Delete specific timetable entries by their IDs"""
        entry_ids = request.data.get('entry_ids', [])
        
        if not entry_ids:
            return Response({'error': 'entry_ids required'}, status=status.HTTP_400_BAD_REQUEST)
        
        if not isinstance(entry_ids, list):
            return Response({'error': 'entry_ids must be a list'}, status=status.HTTP_400_BAD_REQUEST)
        
        # Delete timetable exceptions for these entries first, then the entries
        TimetableException.objects.filter(timetable_id__in=entry_ids).delete()
        deleted_info = Timetable.objects.filter(id__in=entry_ids).delete()
        deleted_count = deleted_info[0] if deleted_info else 0
        
        return Response({
            'message': f'Deleted {deleted_count} timetable entries',
            'deleted_count': deleted_count
        }, status=status.HTTP_200_OK)

    @action(detail=False, methods=['post'], url_path='add-exception')
    def add_exception(self, request):
        """Cancel a recurring timetable entry on one specific date only (e.g. cancel only this Wednesday)."""
        timetable_id = request.data.get('timetable_id')
        date_str = request.data.get('date')
        if not timetable_id or not date_str:
            return Response(
                {'error': 'timetable_id and date (YYYY-MM-DD) required'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        try:
            timetable = Timetable.objects.get(pk=timetable_id)
        except Timetable.DoesNotExist:
            return Response({'error': 'Timetable entry not found'}, status=status.HTTP_404_NOT_FOUND)
        try:
            from datetime import datetime
            exc_date = datetime.strptime(date_str.strip()[:10], '%Y-%m-%d').date()
        except (ValueError, TypeError):
            return Response({'error': 'Invalid date; use YYYY-MM-DD'}, status=status.HTTP_400_BAD_REQUEST)
        TimetableException.objects.get_or_create(timetable=timetable, date=exc_date)
        return Response(
            {'message': 'This occurrence is cancelled for the selected date.', 'created': True},
            status=status.HTTP_201_CREATED,
        )
