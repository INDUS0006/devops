"""
Views for super_admin app - API layer for App 1
"""
import random
import string
from rest_framework import viewsets, status, filters
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.permissions import IsAuthenticated
from django_filters.rest_framework import DjangoFilterBackend
from .models import School, SchoolStats, Activity, SupportTicket
from .serializers import SchoolSerializer, ActivitySerializer, SupportTicketSerializer
from main_login.permissions import IsSuperAdmin
from main_login.models import User, Role


class SchoolViewSet(viewsets.ModelViewSet):
    """ViewSet for School management"""
    queryset = School.objects.all()
    serializer_class = SchoolSerializer
    permission_classes = [IsAuthenticated, IsSuperAdmin]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['status', 'location']
    search_fields = ['school_name', 'location', 'email', 'phone']
    ordering_fields = ['school_name', 'created_at', 'updated_at']
    ordering = ['-created_at']
    
    def create(self, request, *args, **kwargs):
        """Override create to create user account for school"""
        serializer = self.get_serializer(data=request.data)
        
        if not serializer.is_valid():
            return Response(
                {
                    'success': False,
                    'message': 'Validation error',
                    'errors': serializer.errors,
                },
                status=status.HTTP_400_BAD_REQUEST
            )
        
        try:
            # Get email from validated data
            email = serializer.validated_data.get('email')
            school_name = serializer.validated_data.get('school_name', '')
            
            if not email:
                return Response(
                    {
                        'success': False,
                        'message': 'Email is required for school creation',
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )
            
            # Check if user with this email already exists
            if User.objects.filter(email=email).exists():
                return Response(
                    {
                        'success': False,
                        'message': f'User with email {email} already exists',
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )
            
            # Generate 8-character random password (alphanumeric)
            characters = string.ascii_letters + string.digits
            generated_password = ''.join(random.choice(characters) for _ in range(8))
            
            # Get or create management_admin role
            role, _ = Role.objects.get_or_create(
                name='management_admin',
                defaults={'description': 'Management Admin role'}
            )
            
            # Create username from email (part before @)
            username = email.split('@')[0] if email else f'school_{random.randint(1000, 9999)}'
            # Ensure username is unique
            base_username = username
            counter = 1
            while User.objects.filter(username=username).exists():
                username = f'{base_username}{counter}'
                counter += 1
            
            # Split school name into first_name and last_name
            name_parts = school_name.strip().split(maxsplit=1)
            first_name = name_parts[0] if name_parts else school_name
            last_name = name_parts[1] if len(name_parts) > 1 else ''
            
            # Create User account
            user = User.objects.create(
                email=email,
                username=username,
                first_name=first_name,
                last_name=last_name,
                role=role,
                is_active=True,
                has_custom_password=False,  # User needs to create their own password
            )
            
            # Set password_hash to the generated 8-character password
            user.password_hash = generated_password
            user.set_unusable_password()  # This sets password field to unusable (effectively null)
            user.has_custom_password = False
            user.save()
            
            # Store generated password in serializer context to return in response
            serializer.context['generated_password'] = generated_password
            
            # Create school with user link
            school = serializer.save(user=user)
            
            # Prepare response data
            response_data = serializer.data.copy()
            response_data['generated_password'] = generated_password
            response_data['login_credentials'] = {
                'email': email,
                'password': generated_password,
                'username': username,
                'message': 'Please save these credentials. You can use them to login.'
            }
            
            return Response(
                {
                    'success': True,
                    'message': 'School created successfully. User account created with generated password.',
                    'data': response_data,
                },
                status=status.HTTP_201_CREATED
            )
        except Exception as e:
            return Response(
                {
                    'success': False,
                    'message': str(e),
                    'error': 'Failed to create school',
                },
                status=status.HTTP_400_BAD_REQUEST
            )
    
    @action(detail=True, methods=['get'])
    def stats(self, request, pk=None):
        """Get detailed statistics for a school"""
        school = self.get_object()
        stats, created = SchoolStats.objects.get_or_create(school=school)
        serializer = SchoolSerializer(school)
        return Response(serializer.data)
    
    
    @action(detail=False, methods=['get'])
    def dashboard(self, request):
        """Get dashboard data"""
        total_schools = School.objects.count()
        active_schools = School.objects.filter(status='active').count()
        total_students = sum(
            stats.total_students for stats in SchoolStats.objects.all()
        )
        total_teachers = sum(
            stats.total_teachers for stats in SchoolStats.objects.all()
        )
        total_revenue = sum(
            float(stats.total_revenue) for stats in SchoolStats.objects.all()
        )
        
        return Response({
            'total_schools': total_schools,
            'active_schools': active_schools,
            'total_students': total_students,
            'total_teachers': total_teachers,
            'total_revenue': total_revenue,
        })
    
    @action(detail=False, methods=['get'])
    def revenue(self, request):
        """Get revenue data for dashboard charts"""
        from datetime import datetime
        from django.db.models import Sum
        
        # For now, return current total revenue
        # Can be enhanced later with historical tracking
        total_revenue = SchoolStats.objects.aggregate(
            total=Sum('total_revenue')
        )['total'] or 0
        
        # Get revenue per school for breakdown
        schools_revenue = []
        for stats in SchoolStats.objects.select_related('school').all():
            if stats.total_revenue > 0:
                schools_revenue.append({
                    'school_name': stats.school.school_name,
                    'revenue': float(stats.total_revenue)
                })
        
        return Response({
            'period': 'current',
            'total_revenue': float(total_revenue),
            'schools_revenue': schools_revenue,
            'message': 'Current revenue data. Historical tracking can be added later.'
        })
    
    @action(detail=False, methods=['get'])
    def license_status(self, request):
        """Get license status breakdown for dashboard"""
        from datetime import date
        from django.db.models import Q
        
        today = date.today()
        
        # Count active licenses (active status and not expired)
        active_count = School.objects.filter(
            Q(status='active') & 
            (Q(license_expiry__isnull=True) | Q(license_expiry__gte=today))
        ).count()
        
        # Count pending (inactive or suspended)
        pending_count = School.objects.filter(
            Q(status='inactive') | Q(status='suspended')
        ).count()
        
        # Count expired (past license_expiry date)
        expired_count = School.objects.filter(
            license_expiry__lt=today
        ).count()
        
        total_schools = School.objects.count()
        
        return Response({
            'license_status': [
                {'status': 'Active', 'count': active_count},
                {'status': 'Pending', 'count': pending_count},
                {'status': 'Expired', 'count': expired_count}
            ],
            'total_schools': total_schools
        })
    
    @action(detail=True, methods=['get'])
    def students(self, request, pk=None):
        """Get list of students for a specific school"""
        from management_admin.models import Student
        
        school = self.get_object()
        students = Student.objects.filter(school=school).select_related('school')
        
        # Serialize student data
        student_data = []
        for student in students:
            student_data.append({
                'email': student.email,
                'student_id': student.student_id or '',
                'student_name': student.student_name,
                'applying_class': student.applying_class,
                'section': student.section or '',
                'gender': student.gender,
                'admission_number': student.admission_number or '',
                'parent_name': student.parent_name or student.father_name or student.mother_name or '',
                'parent_phone': student.parent_phone or student.father_phone or student.mother_phone or '',
            })
        
        return Response({
            'school_id': school.school_id,
            'school_name': school.school_name,
            'total_students': len(student_data),
            'students': student_data
        })
    
    @action(detail=True, methods=['get'])
    def teachers(self, request, pk=None):
        """Get list of teachers for a specific school"""
        from management_admin.models import Teacher
        
        school = self.get_object()
        teachers = Teacher.objects.filter(school_id=school.school_id).select_related('department')
        
        # Serialize teacher data
        teacher_data = []
        for teacher in teachers:
            teacher_data.append({
                'employee_no': teacher.employee_no,
                'first_name': teacher.first_name,
                'last_name': teacher.last_name or '',
                'full_name': f"{teacher.first_name} {teacher.last_name}".strip(),
                'qualification': teacher.qualification or '',
                'department': teacher.department.name if teacher.department else '',
                'subject_specialization': teacher.subject_specialization or '',
                'class_teacher_class': teacher.class_teacher_class or '',
                'class_teacher_section': teacher.class_teacher_section or '',
                'is_class_teacher': teacher.is_class_teacher,
                'mobile_no': teacher.mobile_no or '',
                'email': teacher.email or '',
                'is_active': teacher.is_active,
            })
        
        return Response({
            'school_id': school.school_id,
            'school_name': school.school_name,
            'total_teachers': len(teacher_data),
            'teachers': teacher_data
        })
    
    @action(detail=True, methods=['get'])
    def buses(self, request, pk=None):
        """Get list of buses for a specific school"""
        from management_admin.models import Bus
        
        school = self.get_object()
        buses = Bus.objects.filter(school_id=school.school_id)
        
        # Serialize bus data
        bus_data = []
        for bus in buses:
            bus_data.append({
                'bus_id': str(bus.bus_number),
                'bus_number': bus.bus_number,
                'driver_name': bus.driver_name or '',
                'driver_phone': bus.driver_phone or '',
                'capacity': bus.capacity or 0,
                'route': bus.route_name or '',
                'status': 'active' if bus.is_active else 'inactive',
            })
        
        return Response({
            'school_id': school.school_id,
            'school_name': school.school_name,
            'total_buses': len(bus_data),
            'buses': bus_data
        })


class ActivityViewSet(viewsets.ReadOnlyModelViewSet):
    """ViewSet for Activity logs"""
    queryset = Activity.objects.all()
    serializer_class = ActivitySerializer
    permission_classes = [IsAuthenticated, IsSuperAdmin]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['activity_type', 'school']
    search_fields = ['description', 'activity_type']
    ordering_fields = ['created_at']
    ordering = ['-created_at']


class SupportTicketViewSet(viewsets.ModelViewSet):
    """ViewSet for Support Tickets"""
    queryset = SupportTicket.objects.all()
    serializer_class = SupportTicketSerializer
    permission_classes = [IsAuthenticated]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['status', 'priority', 'school', 'category']
    search_fields = ['description', 'category', 'school__school_name']
    ordering_fields = ['created_at', 'priority']
    ordering = ['-created_at']

    def get_queryset(self):
        """
        Filter tickets based on user role.
        SuperAdmins see all, Management Admins see only their school's tickets.
        """
        user = self.request.user
        if not user.is_authenticated:
            return SupportTicket.objects.none()
        
        # SuperAdmin (Role 1 or check by name)
        if user.role and user.role.name == 'super_admin':
            return SupportTicket.objects.all()
        
        # Get school_id robustly using utility
        from main_login.utils import get_user_school_id
        school_id = get_user_school_id(user)
        
        if school_id:
            return SupportTicket.objects.filter(school_id=school_id)
            
        return SupportTicket.objects.none()

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        
        # Automatically assign user and school from request
        user = self.request.user
        from main_login.utils import get_user_school
        school = get_user_school(user)
        
        ticket = serializer.save(user=user, school=school)
        
        # Handle multiple attachments
        from .models import TicketAttachment
        attachments = request.FILES.getlist('attachments')
        for attachment in attachments:
            TicketAttachment.objects.create(ticket=ticket, file=attachment)
            
        # Also handle legacy "attachment" field if it was passed as single file
        legacy_attachment = request.FILES.get('attachment')
        if legacy_attachment and not attachments:
             TicketAttachment.objects.create(ticket=ticket, file=legacy_attachment)
             
        return Response(self.get_serializer(ticket).data, status=status.HTTP_201_CREATED)

    def perform_create(self, serializer):
        # This is now handled by create()
        pass

    @action(detail=True, methods=['post'])
    def update_status(self, request, pk=None):
        ticket = self.get_object()
        status_value = request.data.get('status')
        if status_value:
            ticket.status = status_value
            ticket.save()
            return Response({'status': 'status updated', 'new_status': ticket.status})
        return Response({'error': 'status not provided'}, status=status.HTTP_400_BAD_REQUEST)

    @action(detail=True, methods=['post'])
    def reply(self, request, pk=None):
        """
        Create a new reply for this ticket.
        Supports both text and image attachments.
        """
        ticket = self.get_object()
        message = request.data.get('reply') or request.data.get('message')
        attachment = request.FILES.get('attachment')
        
        if not message and not attachment:
            return Response({'error': 'Message or attachment is required'}, status=status.HTTP_400_BAD_REQUEST)
        
        # Determine sender_role based on user role
        sender_role = 'Management'
        if self.request.user.role and self.request.user.role.name == 'super_admin':
            sender_role = 'SuperAdmin'
        
        from .models import TicketReply
        reply = TicketReply.objects.create(
            ticket=ticket,
            sender=self.request.user,
            sender_role=sender_role,
            message=message or '',
            attachment=attachment
        )
        
        from .serializers import TicketReplySerializer
        return Response({
            'status': 'reply saved',
            'data': TicketReplySerializer(reply).data
        }, status=status.HTTP_201_CREATED)

